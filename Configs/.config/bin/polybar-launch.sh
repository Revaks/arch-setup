#!/bin/bash
#
# Запуск панели polybar на каждом подключённом экране.
# Подсветка, профиль питания и батарея добавляются в панель, только если они есть в машине.
#

config="$HOME/.config/polybar/config.ini"
source "$HOME/.config/bin/session-lib.sh"
# Перезапускается панель только текущего X-экрана (на сервере сессий может быть несколько)
for pid in $(pids_on_display polybar); do kill "$pid" 2>/dev/null; done
for _ in {1..30}; do
    [ -z "$(pids_on_display polybar)" ] && break
    sleep 0.1
done
if [ -n "$(pids_on_display polybar)" ]; then
    echo "Предыдущая панель не завершилась" >&2
    exit 1
fi
rm -f "$(session_state_dir)/panel-hidden"

# Дождаться оконного менеджера — без него модуль заголовка окна отключается
for _ in $(seq 1 50); do
    xprop -root _NET_SUPPORTING_WM_CHECK >/dev/null 2>&1 && break
    sleep 0.1
done

mode="$("$HOME/.config/bin/panel-mode.sh" --get)"
right="idle tray privacy record xkb connection volume"
compgen -G "/sys/class/power_supply/BAT*" >/dev/null && right="$right battery"
right="$right notifications settings"
if [ "$mode" = monitoring ]; then
    center="cpu cpuinfo memory network"
    right="time $right"
else
    center="date time"
fi
# Per-monitor compact layout, without a long title or traffic on narrow outputs.
launch() {
    local monitor="$1" width="$2" left="launcher xworkspaces xwindow" middle="$center" compact=0
    if [ "$width" -lt 1600 ]; then
        left="launcher xworkspaces"
        compact=1
        if [ "$mode" = monitoring ]; then middle="cpu cpuinfo memory"; else middle="time"; fi
    fi
    MONITOR="$monitor" POLY_COMPACT="$compact" POLY_LEFT="$left" POLY_CENTER="$middle" POLY_RIGHT="$right" polybar --reload -c "$config" main &
}
monitors="$(xrandr --query 2>/dev/null | awk '/ connected/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9]+x[0-9]+[+-]/) {split($i,a,"x");print $1,a[1];break}}')"
if [ -n "$monitors" ]; then
    while read -r monitor width; do launch "$monitor" "$width"; done <<< "$monitors"
else
    launch "" 1920
fi
