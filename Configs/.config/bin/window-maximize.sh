#!/bin/bash
#
# Развернуть окно на весь рабочий стол, сохранив отступы и панель (аналог maximize
# в Hyprland). Повторное нажатие возвращает окно в тайлинг.
#

tree="$(i3-msg -t get_tree)"
focused="$(jq -r '[.. | objects | select(.focused? == true) | .id] | first // empty' <<<"$tree")"
[[ -n "$focused" ]] && exit 1

if jq -e --argjson id "$focused" '.. | objects | select(.id? == $id) | (.marks // []) | index("zcmax")' <<<"$tree" >/dev/null; then
    i3-msg -q "[con_id=$focused] unmark zcmax, floating disable"
    exit 0
fi

# Рабочая область без панели; отступ вокруг окна — 7 px, как gaps_out
read -r x y w h < <(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | "\(.rect.x) \(.rect.y) \(.rect.width) \(.rect.height)"')
g=7
i3-msg -q "[con_id=$focused] mark zcmax, floating enable, sticky disable"
i3-msg -q "[con_id=$focused] resize set width $((w - 2 * g)) px height $((h - 2 * g)) px"
i3-msg -q "[con_id=$focused] move position $((x + g)) px $((y + g)) px"
