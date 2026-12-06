#!/bin/bash
#
# Запуск приложения с разбиением, как dwindle в Hyprland:
# новое окно делит текущее по его длинной стороне.
#
#   dwindle-exec.sh kitty
#   dwindle-exec.sh firefox --new-window
#
# i3 сам по себе всегда делит в одну сторону, поэтому направление задаётся здесь.
# Работает только в X11; в Wayland просто запускает приложение.
#
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"

if ! is_x11 || ! command -v i3-msg >/dev/null; then
    exec "$@"
fi

# Геометрия и плавающее состояние окна в фокусе (одна строка)
floating="" width="" height=""
read -r floating width height < <(
    i3-msg -t get_tree | jq -r '
        .. | objects
        | select(.type? == "con" and .focused? == true and (.window? // 0) != 0)
        | "\(.floating // "auto_off") \(.rect.width) \(.rect.height)"' | head -1
) || true # на пустом рабочем столе окон нет — это не ошибка

# Из плавающего окна ничего не делим: новое откроется в тайловом контейнере
if [ -n "${width:-}" ] && [[ ${floating:-} != *on ]]; then
    if [ "$width" -ge "$height" ]; then
        i3-msg -q "split horizontal" # окно шире — новое справа
    else
        i3-msg -q "split vertical" # окно выше — новое снизу
    fi
fi

exec "$@"
