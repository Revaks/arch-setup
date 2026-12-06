#!/bin/bash
#
# Меню Wi-Fi в панели (левый клик по модулю wifi): включить/выключить радио
# и открыть выбор сети. Список сетей и ввод пароля — в nm-connection-editor.
#
set -uo pipefail

if ! command -v nmcli >/dev/null 2>&1; then
    notify-send -i network-wireless "Wi-Fi" "nmcli не найден"
    exit 1
fi

radio="$(nmcli -t -f WIFI radio 2>/dev/null)"
if [ "$radio" = "enabled" ]; then
    toggle="Выключить Wi-Fi"
    state_text="включён"
else
    toggle="Включить Wi-Fi"
    state_text="выключен"
fi

choice="$(printf '%s\n' "$toggle" "Выбрать сеть…" |
    rofi -dmenu -i -p "Wi-Fi" -mesg "Сейчас: $state_text")" || exit 0

case "$choice" in
    "Выключить Wi-Fi" | "Включить Wi-Fi") "$(dirname "${BASH_SOURCE[0]}")/wifi-toggle.sh" ;;
    "Выбрать сеть…") nm-connection-editor >/dev/null 2>&1 & ;;
esac

exit 0
