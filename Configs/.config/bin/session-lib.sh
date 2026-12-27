#!/bin/bash
#
# Общие помощники для скриптов, которые работают и в Wayland-, и в X11-сессии.
# Подключать: source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"

is_x11() {
    [[ "${XDG_SESSION_TYPE:-}" == "x11" || ( -z "${WAYLAND_DISPLAY:-}" && -n "${DISPLAY:-}" ) ]]
}

# pids_on_display <имя процесса> — PID процессов с этим именем на текущем X-экране.
# На сервере одновременно могут работать несколько X-сессий (локальная, xrdp, «безголовая»
# для агентов), и в каждой свои picom, polybar, xsettingsd, dunst.
# Возвращает ненулевой код, если процессов нет.
pids_on_display() {
    local pid found=""
    for pid in $(pgrep -u "$(id -u)" -x "$1" 2>/dev/null); do
        [ -r "/proc/$pid/environ" ] || continue
        if [ -n "${DISPLAY:-}" ] && grep -zFxq "DISPLAY=$DISPLAY" "/proc/$pid/environ" 2>/dev/null; then
            echo "$pid"
            found=1
        fi
    done
    [ -n "$found" ]
}

# copy_clipboard <текст> — копировать текст в буфер обмена
copy_clipboard() {
    if is_x11; then
        printf '%s' "$1" | xclip -selection clipboard
    else
        printf '%s' "$1" | wl-copy
    fi
}

# capture_to_satty <аргументы satty…> — снять выделенную область и открыть её в satty
capture_to_satty() {
    if is_x11; then
        maim --select --quiet | satty --filename - "$@"
    else
        grim -g "$(slurp -d)" -t ppm - | satty --filename - "$@"
    fi
}

# PID текущей сессии, в том числе при нескольких Wayland-сессиях пользователя.
pids_in_session() {
    if is_x11; then
        pids_on_display "$1"
        return
    fi
    [ -n "${WAYLAND_DISPLAY:-}" ] || return 1
    local pid
    for pid in $(pgrep -u "$(id -u)" -x "$1" 2>/dev/null); do
        if [ -r "/proc/$pid/environ" ] && grep -zFxq "WAYLAND_DISPLAY=$WAYLAND_DISPLAY" "/proc/$pid/environ" 2>/dev/null; then
            if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || grep -zFxq "HYPRLAND_INSTANCE_SIGNATURE=$HYPRLAND_INSTANCE_SIGNATURE" "/proc/$pid/environ" 2>/dev/null; then
                echo "$pid"
            fi
        fi
    done
}

session_state_dir() {
    local key="${XDG_SESSION_TYPE:-x11}-${HYPRLAND_INSTANCE_SIGNATURE:-${WAYLAND_DISPLAY:-${DISPLAY:-unknown}}}"
    local directory="${XDG_RUNTIME_DIR:-$HOME/.cache}/arch-setup-${key//[^a-zA-Z0-9._-]/_}"
    mkdir -p -m 700 "$directory"
    printf '%s\n' "$directory"
}

panel_signal() {
    local pid app
    for app in polybar waybar; do
        for pid in $(pids_in_session "$app"); do kill -RTMIN+"$1" "$pid" 2>/dev/null || true; done
    done
}
