#!/bin/bash
# Лупа вокруг курсора (аналог zoom курсора Super+Z в Hyprland). Повторное нажатие закрывает.
if pgrep -f '/usr/bin/magnus' >/dev/null; then
    pkill -f '/usr/bin/magnus'
else
    setsid /usr/bin/magnus >/dev/null 2>&1 &
fi
