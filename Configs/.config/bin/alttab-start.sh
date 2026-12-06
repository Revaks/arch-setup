#!/bin/bash
#
# Переключатель окон по Alt+Tab (аналог hl.dsp.window.cycle_next в Hyprland).
# Цвета берутся из палитры панели, если она уже сгенерирована.
#

pgrep -x alttab >/dev/null && exit 0

colors="$HOME/.config/polybar/colors.ini"
get() { sed -n "s/^$1 = //p" "$colors" 2>/dev/null | head -1; }
bg="$(get background)"; fg="$(get foreground)"; frame="$(get active)"; inact="$(get selected)"
bg=${bg:-#211f21}; fg=${fg:-#cac5c7}; frame=${frame:-#484648}; inact=${inact:-#3a393a}

exec alttab -w 1 -d 0 -sc 0 \
    -kk Tab -mk Alt -bk Shift -pk Prior -nk Next -ck Escape \
    -theme Papirus-Dark -s 2 \
    -bg "$bg" -fg "$fg" -frame "$frame" -inact "$inact" -bc "$frame" -bw 2 \
    -font 'xft:JetBrainsMono Nerd Font:bold:size=10' \
    -vp focus -p center
