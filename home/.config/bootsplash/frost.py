#!/usr/bin/python3
"""Hyprland-style frosted glass of an image, for the boot splash background.

    frost.py <image> <out.png> <width> <height>

Reproduces Hyprland's blur pipeline (blurprepare → blur1 ×passes → blur2 ×passes →
blurfinish) on the CPU, with the values from ~/.config/hypr/hyprland.lua
(decoration.blur): dual-Kawase down/up sampling, contrast before, vibrancy on every
down pass, grain and brightness after. The shader code it follows is in the Hyprland
binary (`strings $(command -v Hyprland) | grep -A20 'vec4 blur1('`). The image is
cover-cropped to the screen first, the way the wallpaper fills it.
"""
import sys

import numpy as np
from PIL import Image, ImageOps

# decoration.blur in hyprland.lua (vibrancy is Hyprland's default; vibrancy_darkness 0 is assumed below)
SIZE, PASSES = 2, 6
CONTRAST, BRIGHTNESS, NOISE = 0.97, 0.72, 0.0117
VIBRANCY = 0.1696


def sample(img, xs, ys):
    """Bilinear, clamp-to-edge lookup at continuous coords (texel i spans [i, i+1))."""
    h, w = img.shape[:2]
    u = np.clip(xs - 0.5, 0, w - 1)
    v = np.clip(ys - 0.5, 0, h - 1)
    x0 = np.floor(u).astype(int); x1 = np.minimum(x0 + 1, w - 1); fx = (u - x0)[None, :, None]
    y0 = np.floor(v).astype(int); y1 = np.minimum(y0 + 1, h - 1); fy = (v - y0)[:, None, None]
    rows0 = img[y0][:, x0] * (1 - fx) + img[y0][:, x1] * fx
    rows1 = img[y1][:, x0] * (1 - fx) + img[y1][:, x1] * fx
    return rows0 * (1 - fy) + rows1 * fy


def down(img, r):
    """blur1: half size; centre ×4 plus four diagonal taps, r input px out."""
    h, w = img.shape[:2]
    cx = np.arange(max(w // 2, 1)) * 2 + 1.0
    cy = np.arange(max(h // 2, 1)) * 2 + 1.0
    s = 4 * sample(img, cx, cy)
    for dx, dy in ((-r, -r), (r, r), (r, -r), (-r, r)):
        s += sample(img, cx + dx, cy + dy)
    return s / 8


def up(img, r, w, h):
    """blur2: back up to (w, h); halfpixel is 0.5/(size*2), so the axis taps sit r/2
    input px out (×1) and the diagonal ones r/4 (×2)."""
    ih, iw = img.shape[:2]
    cx = (np.arange(w) + 0.5) * iw / w
    cy = (np.arange(h) + 0.5) * ih / h
    a, d = r / 2, r / 4
    s = 0
    for dx, dy, k in ((-a, 0, 1), (a, 0, 1), (0, -a, 1), (0, a, 1),
                      (-d, d, 2), (d, d, 2), (d, -d, 2), (-d, -d, 2)):
        s = s + k * sample(img, cx + dx, cy + dy)
    return s / 12


def rgb2hsl(c):
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mx, mn = c.max(axis=-1), c.min(axis=-1)
    delta = mx - mn
    lum = (mx + mn) / 2
    mul = np.where(lum < 0.5, lum, 1 - lum)
    sat = np.where((lum > 0) & (lum < 1), delta / np.maximum(mul * 2, 1e-12), 0)
    dz = np.maximum(delta, 1e-12)
    hue = np.where(mx == r, (g - b) / dz, np.where(mx == g, 2 + (b - r) / dz, 4 + (r - g) / dz))
    hue = np.where(delta > 0, (hue / 6) % 1, 0)
    return hue, sat, lum


def hsl2rgb(hue, sat, lum):
    t1, t2 = 1 / 3, 2 / 3
    xr = np.where(hue < t1, 6 * (t1 - hue), np.where(hue < t2, 0, 6 * (hue - t2)))
    xg = np.where(hue < t1, 6 * hue, np.where(hue < t2, 6 * (t2 - hue), 0))
    xb = np.where(hue < t1, 0, np.where(hue < t2, 6 * (hue - t1), 6 * (1 - hue)))
    xt = np.minimum(np.stack([xr, xg, xb], -1), 1)
    ct = 2 * sat[..., None] * xt + (1 - sat[..., None])
    l = lum[..., None]
    return np.where(l >= 0.5, (1 - l) * ct + (2 * l - 1), l * ct)


def vibrancy(img):
    """blur1's vibrancy (vibrancy_darkness 0): an HSL saturation boost per down pass,
    weighted so dark saturated colours aren't boosted as much as bright ones."""
    hue, sat, lum = rgb2hsl(img)
    x = np.sqrt(img[..., 0] ** 2 * 0.299 + img[..., 1] ** 2 * 0.587 + img[..., 2] ** 2 * 0.114)
    a = 0.8                                                # doubleCircleSigmoid(x, 0.8)
    pb = np.where(x <= a, a - np.sqrt(np.maximum(a * a - x * x, 0)),
                  a + np.sqrt(np.maximum((1 - a) ** 2 - (x - 1) ** 2, 0)))
    b1, c, ang = 0.11, 0.66, 0.93
    t = 1 - ((1 - sat * np.cos(ang)) ** 2 + (1 - pb * np.sin(ang)) ** 2)
    e0, e1 = b1 - c / 2, b1 + c / 2
    u = np.clip((t - e0) / (e1 - e0), 0, 1)
    boost = np.where(sat > 0, u * u * (3 - 2 * u), 0)      # smoothstep
    sat = np.clip(sat + boost * VIBRANCY / PASSES, 0, 1)
    return hsl2rgb(hue, sat, lum)


def gain(x, k):
    """blurprepare's contrast curve."""
    x = np.clip(x, 0, 1)
    t = x >= 0.5
    y = np.where(t, 1 - x, x)
    a = 0.5 * (2 * y) ** k
    return np.where(t, 1 - a, a)


def frost(path, out, w, h, size=SIZE, brightness=BRIGHTNESS):
    im = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    im = ImageOps.fit(im, (w, h), Image.LANCZOS)
    img = np.asarray(im, dtype=np.float32) / 255

    img = gain(img, CONTRAST)                             # blurprepare
    sizes = []
    for _ in range(PASSES):                               # blur1
        sizes.append(img.shape[:2])
        img = vibrancy(down(img, size))
    for hh, ww in reversed(sizes):                        # blur2
        img = up(img, size, ww, hh)
    rng = np.random.default_rng(0)                        # blurfinish; fixed seed: same input → same file
    img = (img + (rng.random((h, w, 1)) - 0.5) * NOISE) * min(1.0, brightness)

    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(out, "PNG", compress_level=1)   # fast: the wall shell waits on it


if __name__ == "__main__":
    # optional: decoration.blur size and brightness (make-bg passes the ones shade-settings set)
    extra = [int(sys.argv[5]), float(sys.argv[6])] if len(sys.argv) > 6 else []
    frost(sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), *extra)
