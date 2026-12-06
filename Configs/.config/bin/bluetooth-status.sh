#!/bin/bash
# Значок Bluetooth для панели: 󰂲 выключен, 󰂯 включён, 󰂱 есть подключённые устройства (как в waybar).

if ! command -v bluetoothctl >/dev/null || ! systemctl is-active --quiet bluetooth; then
    echo "󰂲"
    exit 0
fi

if [[ "$(bluetoothctl show 2>/dev/null | awk '/^Powered:/{print $2}')" != "yes" ]]; then
    echo "󰂲"
elif [[ -n "$(bluetoothctl devices Connected 2>/dev/null | grep '^Device')" ]]; then
    echo "󰂱"
else
    echo "󰂯"
fi
