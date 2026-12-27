#!/bin/bash
set -euo pipefail
bin="$(dirname "${BASH_SOURCE[0]}")"
source "$bin/session-lib.sh"
file="$HOME/.config/arch-setup/panel-mode"
read_mode() {
    local mode=work
    if [ -r "$file" ]; then read -r mode <"$file" || true; fi
    if [ "$mode" = monitoring ]; then echo monitoring; else echo work; fi
}
case "${1:-}" in
    --get) read_mode; exit ;;
    toggle) if [ "$(read_mode)" = work ]; then mode=monitoring; else mode=work; fi ;;
    work|monitoring) mode="$1" ;;
    *) echo "Usage: $0 {--get|work|monitoring|toggle}" >&2; exit 1 ;;
esac
mkdir -p "$(dirname "$file")"
temp="$(mktemp "$(dirname "$file")/.panel-mode.XXXXXX")"
printf '%s\n' "$mode" >"$temp"
mv -f "$temp" "$file"
if is_x11; then
    if [ -n "$(pids_on_display polybar)" ]; then "$bin/polybar-launch.sh"; fi
else
    pids="$(pids_in_session waybar)"
    if [ -n "$pids" ]; then
        for pid in $pids; do kill "$pid" 2>/dev/null || true; done
        setsid "$bin/waybar-launch.sh" >/dev/null 2>&1 &
    fi
fi
