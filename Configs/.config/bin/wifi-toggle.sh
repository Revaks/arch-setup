#!/bin/bash
#
# Включить/выключить Wi-Fi. Вызывается правым кликом по модулю wifi
# и пунктом меню wifi-menu.sh.
#
set -uo pipefail

if ! command -v nmcli >/dev/null 2>&1; then
    notify-send -i network-wireless "Wi-Fi" "nmcli не найден"
    exit 1
fi

if [ "$(nmcli -t -f WIFI radio 2>/dev/null)" = "enabled" ]; then
    nmcli radio wifi off >/dev/null 2>&1 || {
        notify-send -i network-wireless "Wi-Fi" "Не удалось выключить"
        exit 1
    }
    notify-send -i network-wireless-offline "Wi-Fi" "Выключен"
else
    nmcli radio wifi on >/dev/null 2>&1 || {
        notify-send -i network-wireless "Wi-Fi" "Не удалось включить"
        exit 1
    }
    notify-send -i network-wireless "Wi-Fi" "Включён"
fi

# Панель обновляется по своему интервалу, но переключение заметно сразу
polybar-msg action "#wifi.hook.0" >/dev/null 2>&1 || true
