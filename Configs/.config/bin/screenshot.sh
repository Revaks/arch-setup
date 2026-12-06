#!/bin/bash
#
# Скриншоты для обеих сессий:
#   output — весь экран в ~/Pictures/Screen (Print)
#   region — выделенная область в ~/Pictures/Screen (Shift+Print)
#   satty  — выделенная область в редакторе satty (Super+Shift+S)
#

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"

mode="${1:-output}"
dir="$HOME/Pictures/Screen"
stamp="$(date +%F_%H-%M-%S)"

case "$mode" in
output)
    if is_x11; then
        mkdir -p "$dir" && maim --quiet "$dir/${stamp}_maim.png"
        file="$dir/${stamp}_maim.png"
    else
        hyprshot -m output -t 1500 -o "$dir" -f "${stamp}_hyprshot.png"
        file="$dir/${stamp}_hyprshot.png"
    fi
    notify-send "Скриншот сохранён" "$file" -i camera-photo -t 3000 2>/dev/null || true
    ;;
region)
    if is_x11; then
        mkdir -p "$dir" && maim --select --quiet "$dir/${stamp}_maim.png"
        file="$dir/${stamp}_maim.png"
    else
        hyprshot -m region -t 1500 -o "$dir" -f "${stamp}_hyprshot.png"
        file="$dir/${stamp}_hyprshot.png"
    fi
    notify-send "Скриншот сохранён" "$file" -i camera-photo -t 3000 2>/dev/null || true
    ;;
satty)
    capture_to_satty --actions-on-enter save-to-clipboard,save-to-file,exit
    ;;
*)
    echo "Usage: $0 {output|region|satty}" >&2
    exit 1
    ;;
esac
