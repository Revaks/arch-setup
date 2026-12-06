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
    restic --quiet backup --exclude-caches "${paths[@]}"
    # shellcheck disable=SC2086
    restic --quiet forget --prune $BACKUP_KEEP
    restic --quiet check
    ;;
shell) exec restic "$@" ;;
*) echo "Использование: $0 [init|backup|shell]" >&2 && exit 1 ;;
esac
