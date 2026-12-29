#!/bin/bash
# Report actual device state after an adjustment; no hardware state is changed here.
set -u
bin="$(dirname "${BASH_SOURCE[0]}")"
case "${1:-}" in
    volume) device=@DEFAULT_SINK@; type=sink ;;
    mic) device=@DEFAULT_SOURCE@; type=source ;;
    brightness)
        level="$(brightnessctl -c backlight -m 2>/dev/null | cut -d, -f4 | tr -d '%')"
        [[ $level =~ ^[0-9]+$ ]] || exit 0
        "$bin/desktop-osd.py" brightness "$level" >/dev/null 2>&1 &
        exit 0 ;;
    *) exit 1 ;;
esac
level="$(pactl get-"$type"-volume "$device" 2>/dev/null | awk 'NR==1 {gsub(/%/, "", $5); print $5}')"
mute="$(pactl get-"$type"-mute "$device" 2>/dev/null | awk 'NR==1 {print $2}')"
[[ $level =~ ^[0-9]+$ ]] || exit 0
"$bin/desktop-osd.py" "$1" "$level" "$mute" >/dev/null 2>&1 &
