#!/bin/bash
#
# Скриншоты для обеих сессий:
#   region — выделенная область в ~/Pictures/Screen + буфер (Print)
#   output — весь экран в ~/Pictures/Screen + буфер (Shift+Print)
#   satty  — выделенная область в редакторе satty (Super+Shift+S)
#

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"

copy_image() { # copy_image <файл> — положить PNG в буфер обмена
    if is_x11; then
        xclip -selection clipboard -t image/png -i "$1" 2>/dev/null || true
    else
        wl-copy <"$1" 2>/dev/null || true
    fi
}

mode="${1:-region}"
dir="$HOME/Pictures/Screen"
stamp="$(date +%F_%H-%M-%S)"

case "$mode" in
output)
    if is_x11; then
        mkdir -p "$dir" && maim --quiet "$dir/${stamp}_maim.png"
        file="$dir/${stamp}_maim.png"
    else
        mkdir -p "$dir" && grim "$dir/${stamp}_hyprshot.png"
        file="$dir/${stamp}_hyprshot.png"
    fi
    [[ -s "$file" ]] || exit 0
    copy_image "$file"
    notify-send "Скриншот сохранён и скопирован" "$file" -i camera-photo -t 3000 2>/dev/null || true
    ;;
region)
    if is_x11; then
        mkdir -p "$dir" && maim --select --quiet "$dir/${stamp}_maim.png"
        file="$dir/${stamp}_maim.png"
    else
        hyprshot -m region -t 1500 -o "$dir" -f "${stamp}_hyprshot.png"
        file="$dir/${stamp}_hyprshot.png"
    fi
    [[ -s "$file" ]] || exit 0
    copy_image "$file"
    notify-send "Скриншот сохранён и скопирован" "$file" -i camera-photo -t 3000 2>/dev/null || true
    ;;
satty)
    capture_to_satty --actions-on-enter save-to-clipboard,save-to-file,exit
    ;;
*)
    echo "Usage: $0 {output|region|satty}" >&2
    exit 1
    ;;
esac
