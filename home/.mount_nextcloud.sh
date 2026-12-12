#!/bin/bash

# Wait a bit to make sure network is up
sleep 5

# Mount Nextcloud via davfs2
mountpoint=~/Nextcloud
url="https://nextcloud.stimac.eu/remote.php/dav/files/fran"

# Check if already mounted
if ! mountpoint -q "$mountpoint"; then
    mount -t davfs "$url" "$mountpoint" || echo "Failed to mount Nextcloud"
fi

