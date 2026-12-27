#!/bin/bash
# Waybar custom module: shows active ASUS platform profile (asusctl)
profile=$(asusctl profile get 2>/dev/null | sed -n 's/^Active profile: //p')
case "$profile" in
    Quiet)       icon="󰌪" ;;
    Balanced)    icon="󰔛" ;;
    Performance) icon="󰓅" ;;
    *)           echo '{"text":"","tooltip":""}'; exit 0 ;;
esac
jq -nc --arg text "$icon" --arg tooltip "Power profile: ${profile:-unknown}" \
    '{text: $text, tooltip: $tooltip, class: "power-profile"}'
