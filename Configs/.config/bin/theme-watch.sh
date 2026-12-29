#!/bin/bash
# Follow local time in each real graphical session. Shared preferences and
# the theme transaction lock keep simultaneous sessions consistent.
set -u
bin="$(dirname "${BASH_SOURCE[0]}")"
source "$bin/session-lib.sh"
state="$(session_state_dir)"
exec 9>"$state/theme-watch.lock"
flock -n 9 || exit 0
while :; do
    if is_x11; then
        xdpyinfo >/dev/null 2>&1 || exit 0
    else
        hyprctl -j monitors >/dev/null 2>&1 || exit 0
    fi
    "$bin/theme-apply.py" --refresh >/dev/null 2>&1 || true
    sleep 60
done
