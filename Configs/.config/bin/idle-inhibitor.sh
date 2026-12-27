#!/bin/bash

source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
PID_FILE="$(session_state_dir)/idle-inhibit.pid"

toggle() {
    if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
        kill "$(cat "$PID_FILE")"
        rm -f "$PID_FILE"
    else
        systemd-inhibit --what=idle:sleep --why="Manual Idle Inhibit" sleep infinity &
        echo $! >"$PID_FILE"
    fi
}

status_json() {
    if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
        echo '{"tooltip":"Idle Inhibitor: On"}'
    else
        echo '{"tooltip":"Idle Inhibitor: Off"}'
    fi
}

case "$1" in
--toggle) toggle ;;
--icon) if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then echo "󰅶"; fi ;;
--label) if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then echo "󰅶 Вкл."; else echo "󰒲 Выкл."; fi ;;
*) status_json ;;
esac
