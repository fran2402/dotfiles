#!/usr/bin/env python3
"""Make a "glass" copy of an XCursor theme: the dark fill becomes translucent,
light parts (the outline) stay solid.

    make-glass-cursor.py [--src DIR] [--dst DIR] [--name NAME] [--fill 0.45] [--tint 1b1e24]

Defaults turn /usr/share/icons/Bibata-Modern-Classic into
~/.local/share/icons/Bibata-Modern-Glass. Re-run with another --fill (0 = invisible
fill, 1 = solid) to change how see-through the arrow is. The source is never modified.

Per pixel, with L = lightness of the original colour (0 black … 1 white):
    alpha  = alpha * (fill + (1 - fill) * L)       black → `fill`, white unchanged
    colour = tint * (1 - L) + original * L         black fill tinted, white unchanged
"""
import argparse
import os
import shutil
import struct
import sys

IMAGE, COMMENT = 0xFFFD0002, 0xFFFE0001

try:
    import numpy as np
except ImportError:
    np = None


def read_xcursor(data):
    if data[:4] != b"Xcur":
        raise ValueError("not an XCursor file")
    hsize, version, ntoc = struct.unpack_from("<III", data, 4)
    chunks = []
    for i in range(ntoc):
        typ, sub, pos = struct.unpack_from("<III", data, hsize + 12 * i)
        if typ == IMAGE:
            csize, ctyp, csub, cver, w, h, xh, yh, delay = struct.unpack_from("<9I", data, pos)
            px = data[pos + csize: pos + csize + 4 * w * h]
            chunks.append(("img", sub, (cver, w, h, xh, yh, delay), px))
        else:
            csize = struct.unpack_from("<I", data, pos)[0]
            if typ == COMMENT:
                length = struct.unpack_from("<I", data, pos + 16)[0]
                raw = data[pos: pos + csize + length]
            else:
                raw = data[pos: pos + csize]
            chunks.append(("raw", (typ, sub), None, raw))
    return version, chunks


def write_xcursor(version, chunks):
    ntoc = len(chunks)
    pos = 16 + 12 * ntoc
    toc, body = [], []
    for kind, sub, meta, payload in chunks:
        if kind == "img":
            cver, w, h, xh, yh, delay = meta
            blob = struct.pack("<9I", 36, IMAGE, sub, cver, w, h, xh, yh, delay) + payload
            toc.append(struct.pack("<III", IMAGE, sub, pos))
        else:
            typ, s = sub
            blob = payload
            toc.append(struct.pack("<III", typ, s, pos))
        body.append(blob)
        pos += len(blob)
    return b"Xcur" + struct.pack("<III", 16, version, ntoc) + b"".join(toc) + b"".join(body)


def glassify(px, fill, tint):
    """px: little-endian ARGB, premultiplied."""
    if np is not None:
        a = np.frombuffer(px, dtype="<u4").astype(np.uint32)
        A = ((a >> 24) & 255).astype(np.float64)
        R = ((a >> 16) & 255).astype(np.float64)
        G = ((a >> 8) & 255).astype(np.float64)
        B = (a & 255).astype(np.float64)
        with np.errstate(divide="ignore", invalid="ignore"):
            k = np.where(A > 0, 255.0 / A, 0.0)
        r, g, b = np.clip(R * k, 0, 255), np.clip(G * k, 0, 255), np.clip(B * k, 0, 255)
        L = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
        na = A * (fill + (1 - fill) * L)
        nr = tint[0] * (1 - L) + r * L
        ng = tint[1] * (1 - L) + g * L
        nb = tint[2] * (1 - L) + b * L
        m = na / 255.0
        out = (np.round(na).astype(np.uint32) << 24) | (np.round(nr * m).astype(np.uint32) << 16) \
            | (np.round(ng * m).astype(np.uint32) << 8) | np.round(nb * m).astype(np.uint32)
        return out.astype("<u4").tobytes()
    out = bytearray(len(px))
    for i in range(0, len(px), 4):
        B, G, R, A = px[i], px[i + 1], px[i + 2], px[i + 3]
        if A == 0:
            continue
        r, g, b = min(255, R * 255 / A), min(255, G * 255 / A), min(255, B * 255 / A)
        L = (0.299 * r + 0.587 * g + 0.114 * b) / 255
        na = A * (fill + (1 - fill) * L)
        m = na / 255
        out[i] = round((tint[2] * (1 - L) + b * L) * m)
        out[i + 1] = round((tint[1] * (1 - L) + g * L) * m)
        out[i + 2] = round((tint[0] * (1 - L) + r * L) * m)
        out[i + 3] = round(na)
    return bytes(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="/usr/share/icons/Bibata-Modern-Classic")
    ap.add_argument("--dst", default=os.path.expanduser("~/.local/share/icons/Bibata-Modern-Glass"))
    ap.add_argument("--name", default="Bibata-Modern-Glass")
    ap.add_argument("--fill", type=float, default=0.45)
    ap.add_argument("--tint", default="1b1e24")
    a = ap.parse_args()
    tint = tuple(int(a.tint[i:i + 2], 16) for i in (0, 2, 4))
    src_c, dst_c = os.path.join(a.src, "cursors"), os.path.join(a.dst, "cursors")
    os.makedirs(dst_c, exist_ok=True)

    n_files = n_links = 0
    for name in sorted(os.listdir(src_c)):
        s, d = os.path.join(src_c, name), os.path.join(dst_c, name)
        if os.path.lexists(d):
            os.remove(d)
        if os.path.islink(s):                       # keep the alias structure
            os.symlink(os.readlink(s), d)
            n_links += 1
            continue
        with open(s, "rb") as f:
            version, chunks = read_xcursor(f.read())
        chunks = [(k, sub, meta, glassify(p, a.fill, tint) if k == "img" else p) for k, sub, meta, p in chunks]
        with open(d, "wb") as f:
            f.write(write_xcursor(version, chunks))
        n_files += 1

    with open(os.path.join(a.dst, "index.theme"), "w") as f:
        f.write(f"[Icon Theme]\nName={a.name}\nComment=Bibata Modern Classic with a translucent "
                f"fill ({round(a.fill * 100)}%), made by make-glass-cursor.py\nInherits=\"hicolor\"\n")
    with open(os.path.join(a.dst, "cursor.theme"), "w") as f:
        f.write(f"[Icon Theme]\nInherits={a.name}\n")
    print(f"{a.dst}: {n_files} cursors, {n_links} aliases, fill {a.fill}, tint #{a.tint}"
          + ("" if np is not None else " (no numpy: slow path)"))


if __name__ == "__main__":
    sys.exit(main())
