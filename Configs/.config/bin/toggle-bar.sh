#!/bin/bash
# Toggle only the panel of the current session.
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
if is_x11; then
    state="$(session_state_dir)"
    if [ -n "$(pids_on_display polybar)" ]; then
        touch "$state/panel-hidden"
        for pid in $(pids_on_display polybar); do kill "$pid"; done
        i3-msg -q "gaps top all set 0"
    else
        rm -f "$state/panel-hidden"
        "$HOME/.config/bin/polybar-launch.sh"
        i3-msg -q "gaps top all set 39"
    fi
else
    pids="$(pids_in_session waybar)"
    if [ -n "$pids" ]; then
        for pid in $pids; do kill "$pid"; done
    else
        setsid "$HOME/.config/bin/waybar-launch.sh" >/dev/null 2>&1 &
    fi
fi
