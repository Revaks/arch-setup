#!/bin/bash
#
# arch-setup — быстрая установка на Arch Linux (от имени пользователя с sudo).
#
#   curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh | bash -s -- --profile server --yes
#
# Скачивает репозиторий в ~/arch-setup (или обновляет) и запускает Scripts/install.sh,
# передавая ему аргументы после «-s --». Подробности — в README.md репозитория.
#
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/Revaks/arch-setup.git}"
DIR="${ARCH_SETUP_DIR:-$HOME/arch-setup}"

[ "$(id -u)" -ne 0 ] || { echo "Запускайте от обычного пользователя с sudo, не от root." >&2; exit 1; }
command -v pacman >/dev/null || { echo "Это установщик для Arch Linux: pacman не найден." >&2; exit 1; }
if ! command -v git >/dev/null; then
    echo "→ ставим git"
    sudo pacman -S --needed --noconfirm git
fi

if [ -d "$DIR/.git" ]; then
    echo "→ обновляем $DIR"
    git -C "$DIR" pull --ff-only
elif [ -e "$DIR" ]; then
    echo "$DIR существует и не является репозиторием. Уберите его или задайте ARCH_SETUP_DIR." >&2
    exit 1
else
    echo "→ клонируем $REPO_URL в $DIR"
    git clone --depth=1 "$REPO_URL" "$DIR"
fi

exec "$DIR/Scripts/install.sh" "$@"
