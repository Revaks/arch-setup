#!/bin/bash
#
# Проверяет, что все имена пакетов из Scripts/packages/*.txt существуют —
# в официальных репозиториях или (для файлов *-aur.txt) в AUR.
# Ничего не устанавливает. Код возврата 0 — всё найдено.
#
#   Scripts/check-packages.sh            # по локальным спискам репозиториев + AUR
#   Scripts/check-packages.sh --sync     # сначала обновить списки репозиториев (sudo)
#
set -uo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/packages"

names() { sed -E 's/[[:space:]]+#.*$//' "$1" | grep -v '^[[:space:]]*#' | awk 'NF'; }

if [ "${1:-}" = "--sync" ]; then
    sudo pacman -Sy --noconfirm || exit 1
fi

repo=$(pacman -Sl 2>/dev/null | awk 'NF >= 2 {print $2}' | sort -u)
missing=0
for f in "$dir"/*.txt; do
    base="$(basename "$f")"
    case "$base" in
        *-aur.txt)
            args=()
            while read -r p; do args+=(--data-urlencode "arg[]=$p"); done < <(names "$f")
            found=$(curl -sfL -m 30 -G "https://aur.archlinux.org/rpc/v5/info" "${args[@]}" | jq -r '.results[].Name')
            ;;
        *) found="$repo" ;;
    esac
    while read -r p; do
        if ! grep -qxF "$p" <<<"$found"; then echo "  НЕ НАЙДЕН  $base  $p"; missing=$((missing + 1)); fi
    done < <(names "$f")
    printf '  %-22s %3d пакет(ов)\n' "$base" "$(names "$f" | wc -l)"
done

if [ "$missing" -eq 0 ]; then
    echo "OK: все имена пакетов существуют"
    exit 0
fi
echo "НЕ НАЙДЕНО: $missing"
exit 1 # не exit "$missing": при >255 код оборачивается в 0
