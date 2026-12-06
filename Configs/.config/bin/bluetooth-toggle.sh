#!/bin/bash

# Toggle the Bluetooth adapter power state.
# Called by the Waybar "bluetooth" module on right click.

adapter="$(bluetoothctl list | awk '/\[default\]/ {print $2; exit}')"

if [[ -z "$adapter" ]]; then
    notify-send -i bluetooth "Bluetooth" "No adapter found"
    exit 1
fi

if bluetoothctl show "$adapter" | grep -q 'Powered: yes'; then
    bluetoothctl power off >/dev/null
    notify-send -i bluetooth-disabled "Bluetooth" "Adapter powered off"
else
    bluetoothctl power on >/dev/null
    notify-send -i bluetooth-active "Bluetooth" "Adapter powered on"
fi
