#!/bin/bash
# Same menu and commands in X11 and Wayland. Rofi provides keyboard navigation.
set -uo pipefail
bin="$(dirname "${BASH_SOURCE[0]}")"
source "$bin/session-lib.sh"
if [ "${1:-}" != --menu ]; then
    python3 "$bin/quick-settings.py"
    status=$?
    [ "$status" -eq 2 ] || exit "$status"
fi
labels=() actions=()
add() { labels+=("$1"); actions+=("$2"); }
mode="$("$bin/panel-mode.sh" --get)"
if [ "$mode" = work ]; then
    add "󰓅  Панель — включить мониторинг" monitoring
else
    add "󰃭  Панель — режим работы" work
fi
if command -v nmcli >/dev/null && nmcli -t -f DEVICE,TYPE device 2>/dev/null | awk -F: '$2=="wifi"{found=1} END{exit !found}'; then
    add "$("$bin/wifi-status.sh")" wifi
fi
command -v nm-connection-editor >/dev/null && add "󰛳  Сетевые подключения" network
if command -v bluetoothctl >/dev/null && bluetoothctl show 2>/dev/null | awk '/Controller /{found=1}END{exit !found}'; then
    add "$("$bin/bluetooth-status.sh")  Bluetooth" bluetooth
fi
if pactl get-sink-volume @DEFAULT_SINK@ >/dev/null 2>&1; then
    volume="$(pactl get-sink-volume @DEFAULT_SINK@ | awk 'NR==1 {print $5}')"
    add "󰕾  Громкость $volume" volume
fi
if pactl get-source-mute @DEFAULT_SOURCE@ >/dev/null 2>&1; then
    add "$("$bin/mic-status.sh")  Переключить микрофон" mic
fi
brightness="$("$bin/brightness-control.sh" 2>/dev/null | jq -r '.text // empty')"
[ -z "$brightness" ] || add "$brightness  Яркость" brightness
profile="$("$bin/asus-profile.sh" 2>/dev/null | jq -r '.text // empty')"
[ -z "$profile" ] || add "$profile  Профиль питания" profile
add "$("$bin/idle-inhibitor.sh" --label)  Не засыпать" idle
add "󰍛  Системный монитор" monitor
add "󰐥  Питание" power
idx="$(printf '%s\n' "${labels[@]}" | rofi -dmenu -i -no-custom -format i -p 'Быстрые настройки' -theme "$HOME/.config/rofi/settings.rasi")" || exit 0
[[ $idx =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#actions[@]}" ] || exit 0
# Explicit selections only; no eval of text from rofi.
case "${actions[idx]}" in
    monitoring|work) "$bin/panel-mode.sh" "${actions[idx]}" ;;
    wifi) "$bin/wifi-menu.sh" ;;
    network) nm-connection-editor ;;
    bluetooth) "$bin/bluetooth-toggle.sh" ;;
    volume) pavucontrol ;;
    mic) "$bin/mic-control.sh" m ;;
    brightness)
        level="$(printf '%s\n' 10 20 30 40 50 60 70 80 90 100 | rofi -dmenu -i -no-custom -p 'Яркость (%)' -theme "$HOME/.config/rofi/settings.rasi")" || exit 0
        [[ $level =~ ^(10|20|30|40|50|60|70|80|90|100)$ ]] && brightnessctl -c backlight set "$level%" ;;
    profile) asusctl profile next ;;
    idle) "$bin/idle-inhibitor.sh" --toggle ;;
    monitor) kitty -e btop ;;
    power) "$bin/logout-launch.sh" ;;
esac
