#!/bin/bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/wallpaper-lib.sh"

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <wallpapers-directory>"
    exit 1
fi

DIR="$1"
if [[ ! -d "$DIR" ]]; then
    echo "Directory not found: $DIR"
    exit 1
fi

# Select a wallpaper: vicinae, а если его нет — rofi
if command -v vicinae >/dev/null; then
    SELECTED=$(
        find "$DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) |
            sort |
            vicinae dmenu --no-metadata -p " Pick a wallpaper..."
    )
else
    SELECTED=$(
        find "$DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) |
            sort |
            rofi -dmenu -i -p " Wallpaper" -theme "$HOME/.config/rofi/wallpapers.rasi"
    )
fi
[[ -z "$SELECTED" ]] && exit 0

# Get a random transition position
rand() { printf "0.%02d\n" $((RANDOM % 100)); }

px=$(rand)
py=$(rand)
transition_pos="$px,$py"

wallpaper_set "$SELECTED" "$transition_pos"

echo "Lock background saved to: $HOME/.cache/lock_background"
