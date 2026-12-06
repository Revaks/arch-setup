#!/bin/bash
# Значок микрофона для панели: 󰍬 включён, 󰍭 выключен (как pulseaudio#microphone в waybar).

if [[ "$(pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null | awk '{print $2}')" == "yes" ]]; then
    echo "󰍭"
else
    echo "󰍬"
fi
