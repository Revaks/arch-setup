#!/bin/bash
#
# Резервная копия restic. Запускается таймером arch-setup-backup.timer.
# Настройка — ~/.config/arch-setup/backup.env (образец рядом: backup.env.example).
#
#   backup.sh init     # первый запуск на новом репозитории
#   backup.sh backup   # создать копию и удалить старые (это делает таймер)
#   backup.sh shell    # открыть restic с настройками из backup.env (snapshots, mount, restore)
#
set -euo pipefail

env_file="$HOME/.config/arch-setup/backup.env"
[ -r "$env_file" ] || {
    echo "Нет $env_file. Скопируйте backup.env.example из репозитория и заполните." >&2
    exit 1
}
# shellcheck source=/dev/null
. "$env_file"
[ -n "${BACKUP_REPOSITORY:-}" ] && [ -r "${BACKUP_PASSWORD_FILE:-}" ] || {
    echo "Проверьте BACKUP_REPOSITORY и BACKUP_PASSWORD_FILE в $env_file" >&2
    exit 1
}

restic() { command restic --repo "$BACKUP_REPOSITORY" --password-file "$BACKUP_PASSWORD_FILE" "$@"; }

case "${1:-backup}" in
init) restic init ;;
backup)
    paths=()
    for p in ${BACKUP_PATHS:-}; do
        [[ $p == /* ]] || p="$HOME/$p"
        paths+=("$p")
    done
    [ ${#paths[@]} -gt 0 ] || { echo "BACKUP_PATHS пуст в $env_file" >&2; exit 1; }
    restic --quiet backup --exclude-caches "${paths[@]}"
    # forget без --keep-* удалил бы все снапшоты: пустой BACKUP_KEEP пропускаем
    if [ -n "${BACKUP_KEEP:-}" ]; then
        # shellcheck disable=SC2086
        restic --quiet forget --prune $BACKUP_KEEP
    fi
    restic --quiet check
    ;;
# restic() — функция, а не внешняя команда: exec её не запустит, поэтому
# передаём --repo/--password-file явно и только аргументы после «shell»
shell) exec restic --repo "$BACKUP_REPOSITORY" --password-file "$BACKUP_PASSWORD_FILE" "${@:2}" ;;
*) echo "Использование: $0 [init|backup|shell]" >&2 && exit 1 ;;
esac
