#!/bin/bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/wallpaper-lib.sh"
image="$(wallpaper_current)"
if [[ -z "$image" || ! -r "$image" ]]; then
    image="${1:-$HOME/Pictures/Wallpapers/arch-setup-dark.png}"
fi
[[ -r "$image" ]] || exit 0
# awww-daemon can still be starting at login.
if [[ "${XDG_SESSION_TYPE:-}" == wayland ]]; then
    for _ in {1..20}; do
        awww query >/dev/null 2>&1 && break
        sleep 0.2
    done
fi
wallpaper_set "$image"
