#!/bin/bash
# Скрыть или снова показать панель (Super+Escape) — только на текущем X-экране.
source "$HOME/.config/bin/session-lib.sh"

if [ -n "$(pids_on_display polybar)" ]; then
    for pid in $(pids_on_display polybar); do kill "$pid"; done
else
    "$HOME/.config/bin/polybar-launch.sh" main
fi
