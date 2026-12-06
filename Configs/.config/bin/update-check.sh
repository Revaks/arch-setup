#!/bin/bash
#
# Есть ли обновления пакетов? Запускается таймером arch-setup-update-check.timer.
# Результат: уведомление на рабочем столе и строка в журнале
# (journalctl --user -t arch-setup). Список пакетов: ~/.cache/arch-setup/updates.txt
#
set -uo pipefail
state_dir="$HOME/.cache/arch-setup"
mkdir -p "$state_dir"

repo=$(checkupdates 2>/dev/null | grep -v '^ ' || true)
count=$(printf '%s\n' "$repo" | grep -c . || true)
aur=0
if command -v yay >/dev/null; then
    aur=$(timeout 120 yay -Qua 2>/dev/null | grep -c . || true)
fi
{
    printf '%s\n' "$repo"
    [ "$aur" -gt 0 ] && printf 'AUR: %d пакет(ов)\n' "$aur"
} >"$state_dir/updates.txt" 2>/dev/null

total=$((count + aur))
if [ "$total" -eq 0 ]; then
    echo "Обновлений нет"
    exit 0
fi
msg="Доступны обновления: $total (репозитории: $count, AUR: $aur). Обновить: yay"
echo "$msg"
logger --tag arch-setup --user "$msg" 2>/dev/null || true
notify-send -t 10000 "arch-setup" "$msg" 2>/dev/null || true
