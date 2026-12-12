#!/usr/bin/python3
"""The splash's colours from the wallpaper, the same Material You roles as the bar popups.

    palette.py <image>     prints "name #rrggbb" lines: primary tertiary text dim time

primary and tertiary come straight from the bar's extraction
(~/.config/quickshell/shade/scripts/wallcolors.py, "tonal spot" dark). text, dim and time
are its neutrals: the primary hue at low chroma, at the tones the log used before
(on-surface ~92, variant ~74, outline ~62). bootsplash-install-bg writes them into
arch-wall.script. The status colours (OK, FAILED, warnings) are not taken from here.
"""
import os
import sys

sys.path.insert(0, os.path.expanduser("~/.config/quickshell/shade/scripts"))
import wallcolors  # noqa: E402

s = wallcolors.scheme(sys.argv[1])
_, _, hue = wallcolors.oklch(tuple(int(s["primary"][i:i + 2], 16) / 255 for i in (1, 3, 5)))
roles = {
    "primary": s["primary"],
    "tertiary": s["tertiary"],
    "text": wallcolors.hex_oklch(0.92, 0.015, hue),
    "dim": wallcolors.hex_oklch(0.74, 0.04, hue),
    "time": wallcolors.hex_oklch(0.62, 0.05, hue),
}
for name, value in roles.items():
    print(name, value.lower())
