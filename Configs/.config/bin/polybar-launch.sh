#!/bin/bash
#
# Запуск панели polybar на каждом подключённом экране.
# Подсветка, профиль питания и батарея добавляются в панель, только если они есть в машине.
#

config="$HOME/.config/polybar/config.ini"
source "$HOME/.config/bin/session-lib.sh"
# Перезапускается панель только текущего X-экрана (на сервере сессий может быть несколько)
for pid in $(pids_on_display polybar); do kill "$pid" 2>/dev/null; done
while [ -n "$(pids_on_display polybar)" ]; do sleep 0.1; done

# Дождаться оконного менеджера — без него модуль заголовка окна отключается
for _ in $(seq 1 50); do
    xprop -root _NET_SUPPORTING_WM_CHECK >/dev/null 2>&1 && break
    sleep 0.1
done

# Сетевой интерфейс по умолчанию
NET_IFACE="$(ip route show default 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") {print $(i + 1); exit}}')"
export NET_IFACE

right="network bluetooth tray xkb volume mic"
compgen -G "/sys/class/backlight/*" >/dev/null && right="$right backlight"
command -v asusctl >/dev/null && right="$right powerprofile"
compgen -G "/sys/class/power_supply/BAT*" >/dev/null && right="$right battery"
export POLY_RIGHT="$right power"

if command -v xrandr >/dev/null; then
    for monitor in $(xrandr --query 2>/dev/null | awk '/ connected/{print $1}'); do
        MONITOR="$monitor" polybar --reload -c "$config" main &
    done
else
    polybar --reload -c "$config" main &
fi
