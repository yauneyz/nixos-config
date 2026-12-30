# Daily wallpapers

Desktop and laptop each keep seven pairs including today's under
`~/.local/state/wallpaper-queue`. The first available pair is applied on
login or after the first download. The daily timer checks every 15 minutes
and advances once per local date. The hourly timer fills vacant slots.
Sleep and missed days consume only one pair on return.

Each pair comes from a single SFW Wallhaven original at least 3840 pixels
on both axes. The downloader saves the source metadata, chooses crops using
edge detail, and makes a 3840×2160 landscape and a 2160×3840 portrait.
The shell palette uses both crops. Quickshell watches the JSON palette on
desktop and Waybar reloads the CSS palette on laptop. Other applications
keep their Stylix theme.

After activating the NixOS configuration on both machines, use these commands.

| Command | Effect |
| --- | --- |
| `wallpaper-queue status` | Show the current source and upcoming sources |
| `wallpaper-queue next` | Skip to the next pair immediately |
| `wallpaper-queue restore` | Reapply today's pair after connecting a display |
| `favorite_wallpaper` | Save the current pair to `wallpapers/favorites`, skipping duplicates |
| `wallpaper-queue fill` | Top up the queue |
| `journalctl --user -u wallpaper-fill -u wallpaper-daily` | Inspect downloads and rotation |

The laptop runs `ssh desktop wallpaper-queue suggest` over the existing
Tailscale SSH connection. Only search terms cross SSH. Both machines
download their own images. Desktop caches Qwen4 suggestions for 24 hours.
A new model process requires three readings with at least 18,000 MiB free
and GPU utilization at or below 10%. The helper uses a private loopback
port and stops its own process after inference. If the GPU, SSH or model
is unavailable, the downloader uses built-in landscape searches. Existing
pairs remain available offline.

Tune the depth, built-in themes and GPU thresholds in
`modules/home/scripts/wallpaper-queue.py`. Run the tests with Python and
Pillow using `python3 modules/home/scripts/tests/test_wallpaper_queue.py`.

## Static Stylix defaults

See `modules/core/stylix.nix` for the fallback wallpaper and system-wide
theme used at build time. Daily changes leave these defaults intact.
