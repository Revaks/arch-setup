#!/bin/bash
#
# Доступ к X-экрану по VNC (клиенты: Remmina, любой VNC-просмотрщик).
#
#   x11vnc-start.sh                 # поделиться текущим экраном ($DISPLAY)
#   DISPLAY=:98 x11vnc-start.sh     # «безголовый» экран
#   x11vnc-start.sh --stop          # прекратить доступ
#
# Пароль задаётся при первом запуске и хранится в ~/.vnc/passwd. Порт 5900.
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"

vnc_pids() { pids_on_display x11vnc; }

if [ "${1:-}" = "--stop" ]; then
    for pid in $(vnc_pids); do kill "$pid"; done
    echo "VNC-доступ к ${DISPLAY:-экрану} закрыт"
    exit 0
fi

[ -n "${DISPLAY:-}" ] || { echo "DISPLAY не задан" >&2; exit 1; }
command -v x11vnc >/dev/null || { echo "x11vnc не установлен: sudo pacman -S x11vnc" >&2; exit 1; }
if [ -n "$(vnc_pids)" ]; then
    echo "VNC уже работает: $DISPLAY, порт 5900"
    exit 0
fi

mkdir -p "$HOME/.vnc" "$HOME/.cache"
nohup x11vnc -display "$DISPLAY" -auth guess -localhost -usepw -shared -forever -noxdamage -quiet \
    >"$HOME/.cache/x11vnc.log" 2>&1 &
disown
sleep 1

if [ -n "$(vnc_pids)" ]; then
    echo "VNC запущен: $DISPLAY, порт 5900 (пароль: ~/.vnc/passwd; остановка: $0 --stop)"
else
    echo "Не удалось запустить x11vnc:" >&2
    tail -5 "$HOME/.cache/x11vnc.log" >&2
    exit 1
fi
