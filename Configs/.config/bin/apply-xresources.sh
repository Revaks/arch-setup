#!/bin/bash
# Перечитать цвета из ~/.Xresources: для новых приложений (xrdb) и для i3 (reload).
xrdb -merge "$HOME/.Xresources"
i3-msg -q reload 2>/dev/null
exit 0
