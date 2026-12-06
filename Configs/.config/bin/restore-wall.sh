#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/wallpaper-lib.sh"

wallpaper_show || true

image_path="$(wallpaper_current)"
if [[ -z "$image_path" ]]; then
    echo "No wallpaper set yet. Choose one with: $HOME/.config/bin/change-wall.sh ~/Pictures/Wallpapers"
    exit 0
fi

echo "Current wallpaper: $image_path"

wallpaper_palette

echo "Color palette generated for: $image_path"
