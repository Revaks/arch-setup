#!/bin/bash
# Скрыть или снова показать панель (Super+Escape) — только на текущем X-экране.
# Место под панель задаётся отступом сверху (gaps top), поэтому при скрытии
# он уменьшается, а при показе возвращается.
source "$HOME/.config/bin/session-lib.sh"

if [ -n "$(pids_on_display polybar)" ]; then
    for pid in $(pids_on_display polybar); do kill "$pid"; done
    i3-msg -q "gaps top 7" 2>/dev/null || true
else
    "$HOME/.config/bin/polybar-launch.sh" main
    i3-msg -q "gaps top 39" 2>/dev/null || true
fi
