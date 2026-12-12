#!/usr/bin/env python3
"""Render the nerd-font glyphs in elio-icons.tsv to PNGs so rofi can use them
as real row icons (rofi can't draw a font glyph in the icon slot).

Writes ~/.local/share/rofi/elio-icons/<codepoint>-<color>.png and fills the
5th column of elio-icons.tsv with that path. Safe to re-run.
"""
import os
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SIZE = 128
HERE = Path(__file__).resolve().parent
TSV = HERE / "elio-icons.tsv"
OUT = Path.home() / ".local/share/rofi/elio-icons"

font_file = subprocess.run(
    ["fc-match", "-f", "%{file}", "Maple Mono NF CN"],
    capture_output=True, text=True, check=True,
).stdout
font = ImageFont.truetype(font_file, int(SIZE * 0.9))
OUT.mkdir(parents=True, exist_ok=True)

rows = []
for line in TSV.read_text().splitlines():
    kind, key, glyph, color = line.split("\t")[:4]
    name = "-".join(f"{ord(c):x}" for c in glyph) + f"-{color.lstrip('#')}.png"
    path = OUT / name
    if not path.exists():
        img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        draw = ImageDraw.Draw(img)
        l, t, r, b = draw.textbbox((0, 0), glyph, font=font)
        draw.text(((SIZE - (r - l)) / 2 - l, (SIZE - (b - t)) / 2 - t), glyph, font=font, fill=color)
        img.save(path)
    rows.append("\t".join([kind, key, glyph, color, str(path)]))

tmp = TSV.with_suffix(".tmp")
tmp.write_text("\n".join(rows) + "\n")
os.replace(tmp, TSV)
print(f"{len(rows)} rules, {len(list(OUT.glob('*.png')))} icons in {OUT}")
