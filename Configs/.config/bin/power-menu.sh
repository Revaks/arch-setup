#!/bin/bash
#
# Меню выхода X11-сессии — замена wlogout: rofi с теми же шестью действиями,
# подписями и порядком кнопок. В списке видны только подписи: команды хранятся
# в таблице ниже и не показываются (в dmenu строка отображается целиком).
#
confDir="${XDG_CONFIG_HOME:-$HOME/.config}"

items=(
    "󰌾  Блокировка|loginctl lock-session"
    "󰶖  Гибернация|systemctl hibernate"
    "󰗽  Выход|i3-msg exit"
    "󰐥  Выключить|systemctl poweroff"
    "󰤄  Сон|systemctl suspend"
    "󰜉  Перезагрузка|systemctl reboot"
)
labels=$(printf '%s\n' "${items[@]%|*}")

choice=$(printf '%s\n' "$labels" | rofi -dmenu -i -theme "$confDir/rofi/power.rasi")
[[ -z "$choice" ]] && exit 0

for item in "${items[@]}"; do
    if [[ ${item%|*} == "$choice" ]]; then
        exec sh -c "${item#*|}"
    fi
done
