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
    for pid in $(pgrep -x "$1" 2>/dev/null); do
        [ -r "/proc/$pid/environ" ] || continue
        if [ "$(tr '\0' '\n' 2>/dev/null <"/proc/$pid/environ" | grep -E '^DISPLAY=')" = "DISPLAY=$DISPLAY" ]; then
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

# Сообщить панели о смене состояния (запись экрана и т. п.)
panel_signal() {
    pkill -RTMIN+"$1" polybar 2>/dev/null
    pkill -RTMIN+"$1" waybar 2>/dev/null
    true
}
