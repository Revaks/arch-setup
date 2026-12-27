#!/bin/bash
# Optional Plymouth theme for Arch Linux + GRUB + mkinitcpio.
# Run as the normal user; sudo is used only for the actual boot configuration.
set -euo pipefail

SELF="$(realpath "${BASH_SOURCE[0]}")"
ASSETS="$(dirname "$SELF")/../Configs/boot-splash"
THEME=arch-setup
THEME_PATH="/usr/share/plymouth/themes/$THEME"
HOOK_PATH=/etc/mkinitcpio.conf.d/99-arch-setup-plymouth.conf
GRUB_DROPIN=/etc/default/grub.d/99-arch-setup-plymouth.cfg
GRUB_CONFIG=/boot/grub/grub.cfg
STATE=/var/lib/arch-setup/boot-splash
ACTION="${1:---enable}"

die() { echo "Ошибка: $*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }

case "$ACTION" in
    --enable|--disable|--dry-run) ;;
    --help|-h)
        echo "Использование: $0 [--enable | --disable | --dry-run]"
        exit 0 ;;
    *) die "неизвестный параметр $ACTION" ;;
esac
[ "$#" -le 1 ] || die "укажите один параметр"

preflight() {
    command -v pacman >/dev/null || die "требуется Arch Linux"
    for cmd in mkinitcpio lsinitcpio grub-mkconfig grub-script-check findmnt; do
        command -v "$cmd" >/dev/null || die "не найдена команда $cmd"
    done
    [ -s "$GRUB_CONFIG" ] || die "не найден существующий $GRUB_CONFIG"
    [ -f /etc/mkinitcpio.conf ] || die "не найден /etc/mkinitcpio.conf"
    if findmnt --fstab --mountpoint /boot >/dev/null 2>&1 &&
        ! findmnt --mountpoint /boot >/dev/null 2>&1; then
        die "/boot указан в fstab, но не смонтирован"
    fi
    if [ -e "$HOOK_PATH" ] && ! cmp -s "$ASSETS/mkinitcpio.conf" "$HOOK_PATH"; then
        die "$HOOK_PATH изменён локально, требуется сохранить конфликт"
    fi
    if [ -e "$GRUB_DROPIN" ] && ! cmp -s "$ASSETS/grub.cfg" "$GRUB_DROPIN"; then
        die "$GRUB_DROPIN изменён локально, требуется сохранить конфликт"
    fi
}

# Standard image presets only. Explicit alternate configs and UKIs need a
# separate deployment strategy, since mkinitcpio can ignore config drop-ins.
preset_images() {
    local preset
    shopt -s nullglob
    local presets=(/etc/mkinitcpio.d/*.preset)
    [ "${#presets[@]}" -gt 0 ] || die "нет mkinitcpio preset-файлов"
    for preset in "${presets[@]}"; do
        (
            # shellcheck disable=SC1090
            source "$preset"
            [ -z "${ALL_config:-}${ALL_kerneldest:-}" ] ||
                die "нестандартная конфигурация в $preset"
            local item image cfg uki
            for item in "${PRESETS[@]}"; do
                cfg="${item}_config"; uki="${item}_uki"; image="${item}_image"
                [ -z "${!cfg:-}${!uki:-}" ] || die "нестандартный preset $item в $preset"
                [[ ${!image:-} == /boot/* ]] || die "нет обычного initramfs для $item в $preset"
                printf '%s\n' "${!image}"
            done
        ) || return 1
    done
}

# Inspect the actual hook ordering before making any change. Root-owned
# mkinitcpio configuration is sourced in an unprivileged shell on dry-run.
check_hooks() (
    local file hook index=0 init=-1 splash=-1 encrypt=-1 kms=-1
    # shellcheck disable=SC1091
    source /etc/mkinitcpio.conf
    shopt -s nullglob
    for file in /etc/mkinitcpio.conf.d/*.conf; do
        [ "$file" != "$HOOK_PATH" ] || continue
        # shellcheck disable=SC1090
        source "$file"
    done
    # shellcheck disable=SC1090
    source "$ASSETS/mkinitcpio.conf"
    for hook in "${HOOKS[@]}"; do
        case "$hook" in
            systemd|udev) init=$index ;;
            kms) kms=$index ;;
            plymouth) splash=$index ;;
            encrypt|sd-encrypt) encrypt=$index ;;
        esac
        index=$((index + 1))
    done
    (( init >= 0 && splash > init )) || die "Plymouth должен стоять после systemd/udev"
    (( kms < splash )) || die "перенесите kms перед Plymouth"
    (( encrypt < 0 || splash < encrypt )) || die "Plymouth должен стоять перед encrypt/sd-encrypt"
    printf 'HOOKS=(%s)\n' "${HOOKS[*]}"
)

preflight
images_text="$(preset_images)" || exit 1
mapfile -t images < <(printf '%s\n' "$images_text" | sort -u)
[ "${#images[@]}" -gt 0 ] && [ -n "${images[0]}" ] || die "не найдены образы initramfs"
if [ "$ACTION" != --disable ]; then check_hooks || exit 1; fi
if [ "$ACTION" = --dry-run ]; then
    say "План: установить plymouth, скопировать тему и официальный логотип Arch Linux,"
    say "создать $HOOK_PATH и $GRUB_DROPIN,"
    say "сохранить прежние файлы и пересобрать текущие образы:"
    printf '  %s\n' "${images[@]}"
    say "Новый GRUB будет проверен перед заменой $GRUB_CONFIG."
    exit 0
fi

if (( EUID != 0 )); then
    exec sudo -- /usr/bin/bash "$SELF" "$ACTION"
fi

# Serialise this transaction; a package upgrade must not run concurrently.
mkdir -p /run/lock "$STATE/backups"
chmod 700 "$STATE" "$STATE/backups"
exec 9>/run/lock/arch-setup-plymouth.lock
flock -n 9 || die "уже выполняется настройка заставки"
[ ! -e /var/lib/pacman/db.lck ] || die "дождитесь завершения pacman"

if [ "$ACTION" = --disable ] && [ ! -e "$HOOK_PATH" ] && [ ! -e "$GRUB_DROPIN" ]; then
    say "Заставка arch-setup уже отключена."
    exit 0
fi
if ! pacman -Qq plymouth >/dev/null 2>&1; then
    [ "$ACTION" = --enable ] || die "сначала требуется установленный Plymouth"
    # Keep the existing sync databases; do not perform a partial -Sy upgrade.
    pacman -S --needed --noconfirm plymouth
fi

[ -d /usr/share/plymouth/themes/spinner ] || die "нет штатной темы spinner"
[ -f /usr/share/pixmaps/archlinux-logo.png ] || die "нет официального логотипа Arch Linux"
[ -f /usr/lib/initcpio/install/plymouth ] || die "нет hook Plymouth"
if [ -e "$THEME_PATH" ] && [ ! -f "$THEME_PATH/$THEME.plymouth" ]; then
    die "каталог $THEME_PATH уже занят"
fi

# Keep space for a second copy while mkinitcpio writes its temporary image.
largest=0
for image in "${images[@]}"; do
    if [ -f "$image" ]; then
        size="$(stat -c %s "$image")"
        if (( size > largest )); then largest="$size"; fi
    fi
done
boot_free="$(df -PB1 /boot | awk 'END {print $4}')"
(( boot_free > largest + 64 * 1024 * 1024 )) || die "недостаточно свободного места в /boot"

# Snapshot every affected file before changes. The snapshots remain available
# even after a successful operation; rollback on failure restores this run.
backup="$(mktemp -d "$STATE/backups/$(date +%Y%m%d-%H%M%S)-XXXXXX")"
paths=("$HOOK_PATH" "$GRUB_DROPIN" "$GRUB_CONFIG" /etc/plymouth/plymouthd.conf
       "$STATE/previous-theme" "$THEME_PATH" "${images[@]}")
for path in "${paths[@]}"; do
    if [ -e "$path" ] || [ -L "$path" ]; then
        cp -a --parents -- "$path" "$backup"
    fi
done
say "Резервная копия: $backup"
success=0
staged_grub=""
staged_theme=""
rollback() {
    local result=$?
    trap - EXIT INT TERM
    set +e
    if (( !success )); then
        echo "Операция прервана, восстанавливаю исходные файлы из $backup" >&2
        for path in "${paths[@]}"; do
            if [ -e "$backup$path" ] || [ -L "$backup$path" ]; then
                if [ "$path" = "$THEME_PATH" ]; then rm -rf -- "$THEME_PATH"; fi
                mkdir -p "$(dirname "$path")"
                cp -a --remove-destination -- "$backup$path" "$path" ||
                    echo "Не удалось восстановить $path" >&2
            elif [ "$path" = "$THEME_PATH" ]; then
                rm -rf -- "$THEME_PATH"
            else
                rm -f -- "$path"
            fi
        done
        [ "$result" -ne 0 ] || result=1
    fi
    [ -z "$staged_grub" ] || rm -f -- "$staged_grub" "$staged_grub.new"
    [ -z "$staged_theme" ] || rm -rf -- "$staged_theme"
    exit "$result"
}
trap rollback EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p /etc/mkinitcpio.conf.d /etc/default/grub.d
if [ "$ACTION" = --enable ]; then
    current="$(plymouth-set-default-theme)"
    if [ ! -s "$STATE/previous-theme" ]; then
        [ "$current" != "$THEME" ] || current=bgrt
        printf '%s\n' "$current" >"$STATE/previous-theme"
    fi
    staged_theme="$(mktemp -d /usr/share/plymouth/themes/.arch-setup-XXXXXX)"
    cp -a /usr/share/plymouth/themes/spinner/. "$staged_theme/"
    rm -f "$staged_theme/spinner.plymouth"
    install -m 644 "$ASSETS/$THEME.plymouth" "$staged_theme/$THEME.plymouth"
    install -m 644 /usr/share/pixmaps/archlinux-logo.png "$staged_theme/watermark.png"
    chmod 755 "$staged_theme"
    rm -rf -- "$THEME_PATH"
    mv -- "$staged_theme" "$THEME_PATH"
    staged_theme=""
    install -m 644 "$ASSETS/mkinitcpio.conf" "$HOOK_PATH"
    install -m 644 "$ASSETS/grub.cfg" "$GRUB_DROPIN"
    plymouth-set-default-theme "$THEME"
else
    rm -f -- "$HOOK_PATH" "$GRUB_DROPIN"
    if [ "$(plymouth-set-default-theme)" = "$THEME" ]; then
        previous="$(cat "$STATE/previous-theme" 2>/dev/null || true)"
        if [ -n "$previous" ] && [ -f "/usr/share/plymouth/themes/$previous/$previous.plymouth" ]; then
            plymouth-set-default-theme "$previous"
        else
            plymouth-set-default-theme --reset
        fi
    fi
    rm -f -- "$STATE/previous-theme"
    # Leave the theme assets available for a future enable.
fi

# Regenerate initramfs using the actual installed kernel presets. Never
# regenerate the GRUB menu before all initramfs images have been validated.
mkinitcpio -P
for image in "${images[@]}"; do
    [ -s "$image" ] || die "образ не создан: $image"
    if [ "$ACTION" = --enable ]; then
        listing="$(lsinitcpio -l "$image")"
        grep -Fq "usr/share/plymouth/themes/$THEME/watermark.png" <<< "$listing" ||
            die "логотип не найден в $image"
        grep -Fq "usr/lib/plymouth/two-step.so" <<< "$listing" ||
            die "плагин Plymouth не найден в $image"
    fi
done
staged_grub="$(mktemp /boot/grub/.arch-setup-grub-XXXXXX)"
grub-mkconfig -o "$staged_grub"
grub-script-check "$staged_grub"
if [ "$ACTION" = --enable ]; then
    grep -Eq '^[[:space:]]*linux(efi)?[[:space:]].*[[:space:]]splash([[:space:]]|$)' "$staged_grub" ||
        die "параметр splash отсутствует в новом GRUB"
fi
# Do not replace the menu if the current system would lose a boot option.
menu_titles() { sed -nE "s/^[[:space:]]*menuentry[[:space:]]+('[^']*').*/\1/p" "$1" | sort; }
if ! diff -q <(menu_titles "$GRUB_CONFIG") <(menu_titles "$staged_grub") >/dev/null; then
    die "при генерации изменился состав загрузочных пунктов GRUB"
fi
chmod --reference="$GRUB_CONFIG" "$staged_grub"
mv -f -- "$staged_grub" "$GRUB_CONFIG"
staged_grub=""
success=1
if [ "$ACTION" = --enable ]; then
    say "Plymouth: тема arch-setup установлена. Клавиша Esc показывает сообщения загрузки."
else
    say "Заставка arch-setup отключена."
fi
say "Изменения вступят в силу при следующей загрузке. Перезагрузка не выполнялась."
