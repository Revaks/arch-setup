#!/bin/bash
#
# Скрывает панель polybar, когда активно полноэкранное окно (F11, видео,
# игры), и возвращает её при выходе из полноэкранного режима.
#
# polybar — override-redirect окно, поэтому i3 не убирает его под полноэкранным
# окном сам. Слушаем события i3 и проверяем, полноэкранный ли текущий фокус:
# так панель ведёт себя одинаково при F11, смене рабочего стола и закрытии окна.
#
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"

command -v i3-msg >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

# Один наблюдатель на экран: при ручном запуске и после i3 restart не плодим копии
lock="${XDG_RUNTIME_DIR:-/tmp}/arch-setup-bar-fullscreen-${DISPLAY//[^a-zA-Z0-9]/_}.pid"
if [ -r "$lock" ]; then
    other="$(cat "$lock" 2>/dev/null)"
    if [ -n "$other" ] && [ "$other" != "$$" ] && kill -0 "$other" 2>/dev/null; then
        exit 0
    fi
fi
printf '%s\n' "$$" >"$lock" 2>/dev/null || true
trap 'rm -f "$lock"' EXIT

state="$(session_state_dir)"
hidden=-1

# 1, если окно в фокусе развёрнуто на весь экран (в том числе глобально).
# Проверяем именно окно (.window != 0): у i3 пустой рабочий стол тоже помечен
# focused = true, fullscreen_mode = 1, и без этой проверки панель исчезала
# на пустом рабочем столе.
is_fullscreen() {
    i3-msg -t get_tree 2>/dev/null |
        jq -e 'any(.. | objects;
                   .focused == true and (.window // 0) != 0 and (.fullscreen_mode // 0) > 0)' \
            >/dev/null 2>&1
}

apply() {
    local fs
    if [ -f "$state/panel-hidden" ]; then
        # The global i3 config still reserves space on newly created workspaces.
        i3-msg -q "gaps top current set 0" >/dev/null 2>&1 || true
        hidden=-1
        return
    fi
    if is_fullscreen; then fs=1; else fs=0; fi
    [ "$fs" = "$hidden" ] && return 0
    hidden="$fs"
    if [ "$fs" = 1 ]; then
        for pid in $(pids_on_display polybar); do polybar-msg -p "$pid" cmd hide >/dev/null 2>&1 || true; done
    else
        for pid in $(pids_on_display polybar); do polybar-msg -p "$pid" cmd show >/dev/null 2>&1 || true; done
    fi
}

apply
i3-msg -t subscribe -m '[ "window", "workspace" ]' 2>/dev/null |
    while IFS= read -r _event; do
        apply
    done
