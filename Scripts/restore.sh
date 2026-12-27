#!/bin/bash
#
# Восстановление конфигов из копии, которую сделал Scripts/install.sh.
#
#   Scripts/restore.sh            # выбрать копию из списка
#   Scripts/restore.sh <каталог>  # восстановить конкретную
#
set -euo pipefail

BACKUP_ROOT="${BACKUP_DIR:-$HOME/.config-backups}"
RED=$'\033[1;31m'; GREEN=$'\033[1;32m'; CYAN=$'\033[1;36m'; YELLOW=$'\033[1;33m'; RESET=$'\033[0m'

restore_backup() {
    local src="$1"

    [ -d "$src" ] || { echo "${RED}Нет каталога $src${RESET}" >&2; exit 1; }

    echo
    echo "${CYAN}Восстановить из:${RESET} $src"
    echo "Восстановить управляемые файлы? Конфликты будут сохранены. ${YELLOW}Продолжить? [y/N]${RESET} "
    read -r answer
    [[ ${answer:-} =~ ^[YyДд]$ ]] || { echo "Отменено."; exit 0; }

    python3 "$(dirname "${BASH_SOURCE[0]}")/manage-configs.py" restore --backup "$src"
    echo "${GREEN}Готово. Перелогиньтесь, чтобы приложения прочитали старые конфиги.${RESET}"
}

if [ $# -gt 0 ]; then
    restore_backup "$1"
    exit 0
fi

[ -d "$BACKUP_ROOT" ] && [ -n "$(ls -A "$BACKUP_ROOT")" ] || {
    echo "${RED}Копий в $BACKUP_ROOT нет.${RESET}" >&2
    exit 1
}
mapfile -t backups < <(ls -1t "$BACKUP_ROOT")
echo "${CYAN}Доступные копии:${RESET}"
for i in "${!backups[@]}"; do
    echo "  $((i + 1))) ${backups[$i]}"
done
read -rp "${CYAN}Номер копии для восстановления: ${RESET}" choice
[[ $choice =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#backups[@]}" ] || {
    echo "${RED}Неверный номер.${RESET}" >&2
    exit 1
}
restore_backup "$BACKUP_ROOT/${backups[$((choice - 1))]}"
