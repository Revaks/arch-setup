#!/bin/bash
#
# Переключение на «специальный» рабочий стол и обратно (аналог workspace toggle_special
# в Hyprland): Super+Tab показывает рабочий стол scratchpad поверх текущего.
#

name="${1:-scratchpad}"
current="$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .name')"

if [[ "$current" == "$name" ]]; then
    i3-msg -q workspace back_and_forth
else
    i3-msg -q workspace "$name"
fi
