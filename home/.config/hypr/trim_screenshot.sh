#!/bin/bash

# Bar popovers (quickshell shade) stay shut while the area is picked, and come back after,
# also when the selection is cancelled
qs -c shade ipc call pop suspend 2>/dev/null
trap 'qs -c shade ipc call pop resume 2>/dev/null' EXIT

# Take a screenshot using grim and save it temporarily
geom=$(slurp -d) || exit 0
grim -g "$geom" /tmp/screenshot.png

# Remove a 1-pixel border from the screenshot using magick
magick /tmp/screenshot.png -crop +1+1 -crop -1-1 /tmp/trimmed_screenshot.png

# Copy the modified screenshot to the clipboard
wl-copy < /tmp/trimmed_screenshot.png

# Cleanup temporary files
rm /tmp/screenshot.png /tmp/trimmed_screenshot.png

