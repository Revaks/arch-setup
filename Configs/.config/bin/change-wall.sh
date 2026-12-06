#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/wallpaper-lib.sh"

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <wallpapers-folder>"
    exit 1
fi

folder=${1/#\~/$HOME}
if [[ ! -d "$folder" ]]; then
    echo "Error: directory '$folder' does not exist."
    exit 1
fi

# Get a random image from the folder
mapfile -t all_images < <(
    find "$folder" -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' \) | sort
)

if ((${#all_images[@]} == 0)); then
    echo "Error: no images found in '$folder'."
    exit 1
fi

mapfile -t shuffled_images < <(shuf -e "${all_images[@]}")

current_image="$(wallpaper_current)"
selected_image=""

for img in "${shuffled_images[@]}"; do
    if [[ "$img" != "$current_image" ]]; then
        selected_image="$img"
        break
    fi
done

if [[ -z "$selected_image" ]]; then
    selected_image="${all_images[RANDOM % ${#all_images[@]}]}"
fi

echo "Selected image: $selected_image"

# Get a random transition position
rand() { printf "0.%02d\n" $((RANDOM % 100)); }

px=$(rand)
py=$(rand)
transition_pos="$px,$py"

# Установить обои, собрать палитру matugen и сохранить фон экрана блокировки
wallpaper_set "$selected_image" "$transition_pos"

echo "Lock background saved to: $HOME/.cache/lock_background"
