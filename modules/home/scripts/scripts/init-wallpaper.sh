#!/usr/bin/env bash

# Wallpaper configuration
WP_DIR="${HOME}/nixos-config/wallpapers"
WP_LEFT="portrait/winter-aurora-road.jpg"
WP_RIGHT="winter-comet-4k.png"

# Query the socket directly: the daemon's process name is not stable across
# awww versions, while a successful query proves the live instance is usable.
if ! awww query > /dev/null 2>&1; then
    awww-daemon --no-cache &

    # Wait until the daemon is ready
    while ! awww query > /dev/null 2>&1; do
        sleep 0.1
    done
fi

# Restore today's pair on login or when the shell's wallpaper button is used.
if command -v wallpaper-queue >/dev/null && wallpaper-queue restore; then
    exit 0
fi

# Detect hostname to determine monitor setup
HOSTNAME=$(hostname)

if [ "$HOSTNAME" = "desktop" ]; then
    # Desktop: Set per-monitor wallpapers
    awww img -t none --outputs DP-1 "${WP_DIR}/${WP_LEFT}" &
    awww img -t none --outputs DP-2 "${WP_DIR}/${WP_RIGHT}" &
else
    # Laptop or other: Set single wallpaper
    awww img -t none "${WP_DIR}/${WP_RIGHT}" &
fi
