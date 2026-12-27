#!/bin/bash
# Keep the current notification pause level across dunst configuration reload.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
is_x11 || exit 0
owner_pid() {
    dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus.GetConnectionUnixProcessID string:org.freedesktop.Notifications 2>/dev/null |
        awk '/uint32/ {print $2}'
}
owner="$(owner_pid)"
[[ $owner =~ ^[0-9]+$ ]] || exit 0
grep -qxF "$owner" <<< "$(pids_on_display dunst)" || exit 0
pause="$(dunstctl get-pause-level)" || exit 1
[[ $pause =~ ^[0-9]+$ ]] || exit 1
if ! dunstctl reload "$HOME/.config/dunst/dunstrc"; then
    # Some builds exit if the display cannot be reopened on reload.
    # Start a replacement only if the previous instance released its bus name.
    [ -z "$(owner_pid)" ] || exit 1
    setsid dunst -conf "$HOME/.config/dunst/dunstrc" >/dev/null 2>&1 &
    for _ in {1..30}; do
        owner="$(owner_pid)"
        [[ $owner =~ ^[0-9]+$ ]] && break
        sleep 0.1
    done
    grep -qxF "$owner" <<< "$(pids_on_display dunst)" || exit 1
fi
# Dunst 1.13 reload resets pause to zero, including custom pause levels.
dunstctl set-pause-level "$pause"
