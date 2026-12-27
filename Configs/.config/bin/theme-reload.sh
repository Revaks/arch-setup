#!/bin/bash
# Reload only applications of the current session.
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
if is_x11; then
    "$HOME/.config/bin/apply-xresources.sh"
    for pid in $(pids_on_display polybar); do polybar-msg -p "$pid" cmd restart 2>/dev/null; done
    "$HOME/.config/bin/reload-dunst.sh" || echo "Не удалось обновить Dunst" >&2
else
    hyprctl reload 2>/dev/null || true
    swaync-client --reload-css 2>/dev/null || true
fi
for pid in $(pids_in_session kitty); do kill -USR1 "$pid" 2>/dev/null; done
for pid in $(pids_in_session cava); do kill -USR1 "$pid" 2>/dev/null; done
command -v vicinae >/dev/null && vicinae theme set matugen 2>/dev/null
exit 0
