#!/bin/bash
if command -v vicinae >/dev/null; then
    vicinae toggle && exit 0
fi
exec rofi -show drun -theme "$HOME/.config/rofi/launcher.rasi"
