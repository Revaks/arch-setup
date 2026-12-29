#!/bin/bash
# Polybar indicator; the native Dunst history remains available by clicking it.
waiting="$(dunstctl count waiting 2>/dev/null)"
shown="$(dunstctl count displayed 2>/dev/null)"
[[ $waiting =~ ^[0-9]+$ && $shown =~ ^[0-9]+$ ]] || exit 0
if [ "$(dunstctl is-paused 2>/dev/null)" = true ]; then
    printf '󰂛 %s\n' "$((waiting + shown))"
else
    printf '󰂚 %s\n' "$((waiting + shown))"
fi
