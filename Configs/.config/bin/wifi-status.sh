#!/bin/bash
#
# Модуль панели: состояние Wi-Fi — SSID и уровень сигнала.
# Левый клик открывает wifi-menu.sh, правый — wifi-toggle.sh.
#
set -uo pipefail

if ! command -v nmcli >/dev/null 2>&1; then
    echo "󰖪"
    exit 0
fi

if [ "$(nmcli -t -f WIFI radio 2>/dev/null)" != "enabled" ]; then
    echo "󰖪 Wi-Fi выкл"
    exit 0
fi

dev="$(nmcli -t -f DEVICE,TYPE device 2>/dev/null | awk -F: '$2 == "wifi" { print $1; exit }')"
if [ -z "$dev" ]; then
    echo "󰖪 нет адаптера"
    exit 0
fi

state="$(nmcli -g GENERAL.STATE device show "$dev" 2>/dev/null | head -1)"
conn="$(nmcli -g GENERAL.CONNECTION device show "$dev" 2>/dev/null | head -1)"

if [[ $state == 100* && -n $conn && $conn != "--" ]]; then
    # nmcli экранирует ':' в SSID как '\:'; сигнал — последнее поле строки
    line="$(nmcli -t -f IN-USE,SSID,SIGNAL device wifi list --rescan no 2>/dev/null |
        awk '/^\*/ { print; exit }')"
    line="${line#\*:}"
    signal="${line##*:}"
    ssid="${line%:*}"
    ssid="${ssid//\\:/:}"
    if [[ $signal =~ ^[0-9]+$ ]]; then
        echo "󰖩 $ssid $signal%"
    else
        echo "󰖩 $ssid"
    fi
    exit 0
fi

echo "󰖪 нет сети"
