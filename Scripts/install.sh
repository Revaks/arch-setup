#!/bin/bash
#
# arch-setup — установщик рабочей станции и домашнего сервера на Arch Linux.
# Ставит пакеты, системные файлы и службы, переносит конфиги, настраивает оболочку и тему.
#
#   Scripts/install.sh                              интерактивно
#   Scripts/install.sh --profile desktop --yes      рабочая станция, без вопросов
#   Scripts/install.sh --profile server --yes       домашний сервер, без вопросов
#   Scripts/install.sh --dry-run [...]              только показать действия, ничего не меняя
#   Scripts/install.sh --only packages,configs      только эти шаги   (или --skip …)
#   Scripts/install.sh --with dev,ai                необязательные группы пакетов
#   Scripts/install.sh --skip-group devops          не ставить эту группу
#
#   --replace-configs    заменить конфликтующие файлы после создания копии
#   --enable-ssh, --enable-docker, --enable-rdp, --enable-headless    явное включение возможностей
#   --extra-wallpapers    загрузить дополнительную коллекцию
# Шаги: deps pacman yay packages system configs services shell theme boot-splash finish
#
set -euo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SELF_DIR")"
PKG_DIR="$SELF_DIR/packages"
CONFIGS="$ROOT/Configs"
BACKUP_ROOT="${BACKUP_DIR:-$HOME/.config-backups}"
WALLPAPER_DIR="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"
PROJECT="arch-setup"
REPO_URL="https://github.com/Revaks/arch-setup"
PROTOTYPE="https://github.com/retrilzzy/dotfiles"

# Коллекция обоев проекта-прототипа (retrilzzy): установщик берёт из неё несколько случайных
WALLPAPER_API="https://share.rzx.ovh/api/server/folder/cmik5z0om005001pc7996irnv?page=1"
WALLPAPER_RAW="https://share.rzx.ovh/raw"
CURSOR_URL="https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Classic.tar.xz"

PROFILE="" ASSUME_YES=0 DRY_RUN=0 ONLY="" SKIP="" WITH="" SKIP_GROUP=""
STEPS=(deps pacman yay packages system configs services shell theme boot-splash finish)
GROUPS_REPO=() GROUPS_AUR=() HW_GROUPS=()
REPLACE_CONFIGS=0
ENABLE_SSH=0 ENABLE_DOCKER=0 ENABLE_HEADLESS=0 ENABLE_RDP=0 EXTRA_WALLPAPERS=0
# ───────────────────────── вывод ─────────────────────────
section() { printf '\n\033[1;35m━━━━ %s ━━━\033[0m\n' "$*"; }
info() { printf '  \033[1;36m•\033[0m %s\n' "$*"; }
ok() { printf '  \033[1;32m✔\033[0m %s\n' "$*"; }
warn() { printf '  \033[1;33m!\033[0m %s\n' "$*" >&2; }
die() { printf '  \033[1;31m✘ %s\033[0m\n' "$*" >&2; exit 1; }

ask() { # ask "вопрос" → 0 = да
    if [ "$ASSUME_YES" -eq 1 ]; then return 0; fi
    if [ ! -t 0 ]; then return 1; fi
    if command -v gum >/dev/null; then
        gum confirm "$1" --affirmative="Да" --negative="Нет" --default=false
    else
        local answer
        read -rp "$1 [y/N] " answer
        [[ $answer =~ ^[YyДд] ]]
    fi
}

run() { # выполнить команду; в --dry-run — только показать
    if [ "$DRY_RUN" -eq 1 ]; then
        printf '      $ %s\n' "$*"
    else
        "$@"
    fi
}

usage() {
    sed -n '3,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ───────────────────────── аргументы ─────────────────────────
while [ $# -gt 0 ]; do
    case "$1" in
        --profile) PROFILE="$2"; shift 2 ;;
        --with) WITH="$2"; shift 2 ;;
        --skip-group) SKIP_GROUP="$2"; shift 2 ;;
        --only) ONLY="$2"; shift 2 ;;
        --skip) SKIP="$2"; shift 2 ;;
        --yes | -y) ASSUME_YES=1; shift ;;
        --dry-run | -n) DRY_RUN=1; shift ;;
        --replace-configs) REPLACE_CONFIGS=1; shift ;;
        --enable-ssh) ENABLE_SSH=1; shift ;;
        --enable-docker) ENABLE_DOCKER=1; shift ;;
        --enable-rdp) ENABLE_RDP=1; shift ;;
        --enable-headless) ENABLE_HEADLESS=1; shift ;;
        --extra-wallpapers) EXTRA_WALLPAPERS=1; shift ;;
        --help | -h) usage; exit 0 ;;
        *) die "неизвестный аргумент «$1». --help — справка" ;;
    esac
done

in_list() { # in_list "a,b,c" значение
    local item
    for item in ${1//,/ }; do [ "$item" = "$2" ] && return 0; done
    return 1
}

step_enabled() {
    if [ -n "$ONLY" ] && ! in_list "$ONLY" "$1"; then return 1; fi
    if [ -n "$SKIP" ] && in_list "$SKIP" "$1"; then return 1; fi
    return 0
}

have_pkg() { pacman -Qq "$1" &>/dev/null; }
list_pkgs() { sed -E 's/[[:space:]]+#.*$//' "$PKG_DIR/$1.txt" | grep -v '^[[:space:]]*#' | awk 'NF'; }

# ───────────────────────── профиль и группы пакетов ─────────────────────────
select_profile() {
    if [ -z "$PROFILE" ]; then
        if [ "$ASSUME_YES" -eq 1 ]; then
            PROFILE=desktop
            return
        fi
        [ -t 0 ] || die "без терминала укажите --profile или --yes"
        if command -v gum >/dev/null; then
            PROFILE=$(gum choose --header "Для чего эта машина?" \
                "desktop — рабочая станция: Hyprland (Wayland) + i3 (X11), приложения" \
                "server — домашний сервер: i3 (X11), SSH, RDP, обслуживание" \
                "server-core — сервер без рабочего стола" | awk '{print $1}')
            [ -n "$PROFILE" ] || die "профиль не выбран"
        else
            read -rp "Для чего эта машина? desktop, server или server-core [desktop]: " PROFILE
            PROFILE=${PROFILE:-desktop}
        fi
    fi
    case "$PROFILE" in
        desktop | workstation) PROFILE=desktop ;;
        server | server-core) ;;
        *) die "неизвестный профиль «$PROFILE»: desktop, server или server-core" ;;
    esac
}

# Имена групп однозначно задают источник: *-aur.txt — AUR, остальные — pacman.
add_group() {
    local group="$1"
    if [ -f "$PKG_DIR/$group.txt" ] && ! in_list "$SKIP_GROUP" "$group"; then
        if [[ $group == *-aur ]]; then
            in_list "${GROUPS_AUR[*]:-}" "$group" || GROUPS_AUR+=("$group")
        else
            in_list "${GROUPS_REPO[*]:-}" "$group" || GROUPS_REPO+=("$group")
        fi
    fi
    return 0
}

add_desktop_group() {
    if ! in_list "$SKIP_GROUP" "$1"; then
        add_group "$1"
        add_group "$1-aur"
    fi
    return 0
}

detect_hardware() {
    HW_GROUPS=()
    if command -v lspci >/dev/null && grep -qi nvidia <<< "$(lspci 2>/dev/null)"; then
        if ! in_list "$SKIP_GROUP" hardware-nvidia && ask "Обнаружена видеокарта NVIDIA. Установить драйвер nvidia-open?"; then HW_GROUPS+=(hardware-nvidia); fi
    fi
    if grep -qi asus /sys/class/dmi/id/sys_vendor 2>/dev/null; then HW_GROUPS+=(hardware-asus); fi
    case "$(awk '/^vendor_id/{print $3; exit}' /proc/cpuinfo 2>/dev/null)" in
        GenuineIntel) HW_GROUPS+=(hardware-intel) ;;
        AuthenticAMD) HW_GROUPS+=(hardware-amd) ;;
    esac
}

select_groups() {
    local opt
    add_group core
    case "$PROFILE" in
        desktop) add_desktop_group desktop; add_desktop_group x11; add_desktop_group apps ;;
        server) add_group server; add_group remote-x11; add_desktop_group x11; add_group server-aur; add_group devops ;;
        server-core) add_group server ;;
    esac
    if [ -z "$WITH" ] && [ "$ASSUME_YES" -eq 0 ] && [ -t 0 ]; then
        local chosen
        if command -v gum >/dev/null; then
            chosen=$(gum choose --no-limit --header "Дополнительно (пробел — выбрать)" \
                "boot-splash — логотип Arch Linux при загрузке (GRUB, mkinitcpio)" \
                "devops — инструменты DevOps" \
                "remote-x11 — удалённый рабочий стол i3" \
                "dev — разработка ПО: Go, Rust, Qt, виртуализация, ISO" \
                "ai — локальные LLM (llama.cpp, whisper)" \
                "devops-aur — hadolint, tfsec, k3s" \
                "xrdp — RDP-доступ к этой машине" | awk '{print $1}')
        else
            read -rp "Дополнительно (через запятую: boot-splash, devops, dev, ai, devops-aur, remote-x11, xrdp; пусто — ничего): " chosen
        fi
        # $chosen — имена групп через перевод строки: word split намеренный
        # shellcheck disable=SC2086
        WITH=$(printf '%s\n' $chosen | paste -sd, -)
    fi
    for opt in ${WITH//,/ }; do
        case "$opt" in
            boot-splash) add_group boot-splash ;;
            devops) add_group devops ;;
            remote-x11) add_desktop_group x11; add_group server; add_group remote-x11; add_group server-aur ;;
            dev) add_group dev ;;
            ai) add_group ai ;;
            devops-aur) add_group devops-aur ;;
            xrdp) add_desktop_group x11; add_group server-aur ;;
            *) warn "неизвестная дополнительная группа: $opt" ;;
        esac
    done
    if in_list "${GROUPS_REPO[*]}" desktop || in_list "${GROUPS_REPO[*]}" x11; then
        add_desktop_group desktop-common
    fi
    detect_hardware
    local g
    for g in "${HW_GROUPS[@]}"; do add_group "$g"; done
    [ -z "$SKIP_GROUP" ] || warn "группы исключены: $SKIP_GROUP"
    return 0
}

group_selected() { # имя пакета → выбрана ли группа, в которой он есть
    local g
    for g in "${GROUPS_REPO[@]}" "${GROUPS_AUR[@]}"; do
        grep -qxF "$1" <<< "$(list_pkgs "$g")" && return 0
    done
    return 1
}

# ───────────────────────── шаги ─────────────────────────
step_deps() {
    section "Подготовка"
    command -v pacman >/dev/null || die "pacman не найден: это не Arch Linux"
    [ "$(id -u)" -ne 0 ] || die "Запускайте от обычного пользователя с sudo, не от root"
    info "профиль: $PROFILE"
    if [ "$DRY_RUN" -eq 0 ]; then sudo -v || die "нужен sudo"; fi
    run sudo pacman -S --needed --noconfirm git base-devel gum pacman-contrib python
    ok "базовые зависимости готовы"
}

pacman_tweaks() {
    section "Pacman"
    if [ "$DRY_RUN" -eq 0 ]; then
        sudo cp -n /etc/pacman.conf "/etc/pacman.conf.bak-$PROJECT" 2>/dev/null || true
        sudo sed -i -E 's/^#Color$/Color/; s/^#ParallelDownloads = [0-9]+$/ParallelDownloads = 5/' /etc/pacman.conf
    else
        info "Color и ParallelDownloads = 5 в /etc/pacman.conf"
    fi
    # Steam и lib32-драйвер NVIDIA живут в репозитории multilib
    if group_selected lib32-nvidia-utils || group_selected steam; then
        if grep -qE '^#\[multilib\]$' /etc/pacman.conf; then
            info "включаем репозиторий multilib"
            run sudo sed -i -E '/^#\[multilib\]$/{N;s/^#\[multilib\]\n(#?)Include/\[multilib]\nInclude/}' /etc/pacman.conf
        elif ! grep -qE '^\[multilib\]$' /etc/pacman.conf; then
            warn "в /etc/pacman.conf нет секции multilib — включите её вручную"
        fi
    fi
    # Полное обновление перед установкой: иначе получится «частичный upgrade»
    run sudo pacman -Syu --noconfirm
    ok "система обновлена"
}

step_yay() {
    section "AUR-помощник"
    if command -v yay >/dev/null; then
        ok "yay уже установлен"
        return
    fi
    [ ${#GROUPS_AUR[@]} -gt 0 ] || { info "AUR-пакеты не выбраны, yay не нужен"; return; }
    local tmp
    info "собираем yay (зависимости AUR-пакетов)"
    if [ "$DRY_RUN" -eq 1 ]; then
        info "git clone yay → makepkg -si (во временном каталоге)"
        return
    fi
    tmp=$(mktemp -d)
    if git clone --depth=1 https://aur.archlinux.org/yay.git "$tmp/yay" >/dev/null 2>&1 &&
        (cd "$tmp/yay" && makepkg -si --noconfirm); then
        :
    else
        rm -rf "$tmp"
        die "не удалось собрать yay из AUR"
    fi
    rm -rf "$tmp"
    ok "yay установлен"
}

install_repo() {
    local to=() p
    for p in "$@"; do have_pkg "$p" || to+=("$p"); done
    if [ ${#to[@]} -eq 0 ]; then ok "уже установлены"; return; fi
    info "${to[*]}"
    run sudo pacman -S --needed --noconfirm "${to[@]}"
    ok "${#to[@]} пакет(ов) установлено"
}

install_aur() {
    local to=() p
    for p in "$@"; do yay -Qq "$p" &>/dev/null || to+=("$p"); done
    if [ ${#to[@]} -eq 0 ]; then ok "уже установлены"; return; fi
    info "${to[*]}"
    if [ "$DRY_RUN" -eq 0 ] && ! command -v yay >/dev/null; then die "yay не установлен"; fi
    run yay -S --needed --noconfirm "${to[@]}"
    ok "${#to[@]} AUR-пакет(ов) установлено"
}

step_packages() {
    section "Пакеты"
    local g p
    local -a repo=() aur=()
    local -A seen=()
    for g in "${GROUPS_REPO[@]}"; do
        info "репозитории · $g"
        while read -r p; do
            if [[ ! ${seen[$p]+set} ]]; then repo+=("$p"); seen[$p]=1; fi
        done < <(list_pkgs "$g")
    done
    for g in "${GROUPS_AUR[@]}"; do
        info "AUR · $g"
        while read -r p; do
            if [[ ! ${seen[$p]+set} ]]; then aur+=("$p"); seen[$p]=1; fi
        done < <(list_pkgs "$g")
    done
    install_repo "${repo[@]}"
    install_aur "${aur[@]}"
}

install_tree() { # install_tree <каталог репозитория> <корень назначения>
    local src_root="$1" dest_root="$2" f rel mode
    while IFS= read -r -d '' f; do
        rel="${f#"$src_root"/}"
        # файлы, привязанные к необязательным пакетам, ставим только вместе с ними
        case "$rel" in
            X11/* | share/xsessions/* | pam.d/*) group_selected i3-wm || continue ;;
            xrdp/* | polkit-1/*) group_selected xrdp || continue ;;
            fail2ban/*) group_selected fail2ban || continue ;;
            systemd/zram-generator.conf) group_selected zram-generator || continue ;;
        esac
        if [ -e "$dest_root/$rel" ] && cmp -s "$f" "$dest_root/$rel"; then continue; fi
        if [ -e "$dest_root/$rel" ] && [ ! -e "$dest_root/$rel.bak-$PROJECT" ]; then
            info "резервная копия: $dest_root/$rel.bak-$PROJECT"
            run sudo cp -a "$dest_root/$rel" "$dest_root/$rel.bak-$PROJECT"
        fi
        mode=$(stat -c %a "$f")
        info "$dest_root/$rel"
        run sudo install -Dm"$mode" "$f" "$dest_root/$rel"
    done < <(find "$src_root" -type f -print0 | sort -z)
}

service_enabled() { systemctl is-enabled --quiet "$1" &>/dev/null; }
enable_now() { # enable_now <unit> [текст]
    if service_enabled "$1" && systemctl is-active --quiet "$1" 2>/dev/null; then
        ok "${2:-$1}: уже включён"
    else
        run sudo systemctl enable --now "$1"
        ok "${2:-$1}: включён"
    fi
}

display_manager() {
    local d
    for d in gdm sddm lightdm lxdm ly greetd; do
        service_enabled "$d" && { echo "$d"; return; }
    done
    return 1
}

ssh_port() { # порт sshd из конфигурации (по умолчанию 22)
    local port
    port=$(awk '/^[[:space:]]*Port[[:space:]]+[0-9]+/{p=$2} END{print p}' \
        /etc/ssh/sshd_config /etc/ssh/sshd_config.d/*.conf 2>/dev/null | tail -n1 || true)
    echo "${port:-22}"
}

step_system() {
    section "Системные файлы и настройки"
    install_tree "$CONFIGS/etc" /etc
    install_tree "$CONFIGS/usr" /usr

    info "раскладка X11: us,ru, переключение Alt+Shift"
    run sudo localectl --no-convert set-x11-keymap us,ru pc105 "" grp:alt_shift_toggle

    if have_pkg openssh && [ -d /etc/ssh/sshd_config.d ] && [ "$DRY_RUN" -eq 0 ]; then
        sudo sshd -t
        ok "конфигурация sshd корректна"
    fi
    if [ -f /etc/systemd/journald.conf.d/50-$PROJECT.conf ] && [ "$DRY_RUN" -eq 0 ]; then
        sudo systemctl restart systemd-journald
        ok "лимит журнала применён"
    fi
}

firewall_setup() {
    section "Firewall (ufw)"
    local port
    port=$(ssh_port)
    info "разрешаем SSH (порт $port) до включения firewall"
    run sudo ufw default deny incoming
    run sudo ufw default allow outgoing
    run sudo ufw limit "$port/tcp" comment 'SSH'
    if [ "$ENABLE_RDP" -eq 1 ] && group_selected xrdp; then
        info "RDP (3389) — только из локальной сети; из интернета — через SSH-туннель или вашу VPN"
        run sudo ufw allow from 10.0.0.0/8 to any port 3389 proto tcp
        run sudo ufw allow from 172.16.0.0/12 to any port 3389 proto tcp
        run sudo ufw allow from 192.168.0.0/16 to any port 3389 proto tcp
    fi
    run sudo ufw --force enable
    ok "firewall включён"
}

step_services() {
    section "Службы"
    local dm
    enable_now NetworkManager "NetworkManager"

    if [ "$PROFILE" = desktop ]; then
        if group_selected bluez && { have_pkg bluez || [ "$DRY_RUN" -eq 1 ]; }; then enable_now bluetooth "bluetooth"; fi
        if dm=$(display_manager) && [ "$dm" != gdm ]; then
            info "экран входа $dm уже включён — сессии Hyprland и i3 появятся и в нём"
        elif group_selected gdm; then
            enable_now gdm "GDM"
        fi
        if [ "$ENABLE_SSH" -eq 1 ]; then enable_now sshd "sshd"; fi
    else
        enable_now sshd "sshd"
        if group_selected fail2ban && { have_pkg fail2ban || [ "$DRY_RUN" -eq 1 ]; }; then enable_now fail2ban "fail2ban"; fi
        if group_selected chrony && { have_pkg chrony || [ "$DRY_RUN" -eq 1 ]; }; then
            run sudo systemctl disable --now systemd-timesyncd
            enable_now chronyd "chrony (NTP)"
        fi
        if ask "Включить контроль здоровья дисков (smartd)?"; then enable_now smartd "smartd"; fi
        if ask "Включить firewall: запретить входящие, кроме SSH (и RDP из локальной сети)?"; then
            if [ "$ASSUME_YES" -eq 1 ] || ask "SSH на порту $(ssh_port) будет разрешён. Продолжить?"; then
                firewall_setup
            fi
        fi
    fi

    if [ "$ENABLE_RDP" -eq 1 ] && group_selected xrdp && { have_pkg xrdp || [ "$DRY_RUN" -eq 1 ]; }; then
        enable_now xrdp-sesman "xrdp-sesman"
        enable_now xrdp "xrdp (порт 3389)"
    fi
    enable_now fstrim.timer "fstrim.timer (еженедельная очистка SSD)"
    enable_now paccache.timer "paccache.timer (очистка кэша пакетов)"
    enable_now reflector.timer "reflector.timer (свежие зеркала)"

    if [ "$ENABLE_DOCKER" -eq 1 ] && group_selected docker; then
        enable_now docker "Docker"
        if ! grep -qw docker <<< "$(id -nG "$USER")"; then
            run sudo usermod -aG docker "$USER"
            info "$USER добавлен в группу docker"
        fi
    fi

    # Таймеры пользователя
    if [ "$DRY_RUN" -eq 1 ] || systemctl --user show-environment &>/dev/null; then
        run systemctl --user daemon-reload
        if [ "$DRY_RUN" -eq 0 ] && [ ! -f "$HOME/.config/systemd/user/arch-setup-update-check.timer" ]; then
            warn "unit-файлы не установлены; выполните --only configs,services"
            return
        fi
        run systemctl --user enable --now arch-setup-update-check.timer
        ok "ежедневная проверка обновлений включена"
        if [ "$ENABLE_HEADLESS" -eq 1 ] && group_selected i3-wm; then
            run systemctl --user enable --now arch-setup-headless.service
            ok "безголовый рабочий стол включён (DISPLAY=:98)"
        fi
        info "резервные копии: настройте ~/.config/arch-setup/backup.env и выполните
          systemctl --user enable --now arch-setup-backup.timer"
    else
        warn "пользовательская шина недоступна; после входа выполните --only services"
    fi
}

step_configs() {
    section "Конфиги"
    local -a args=(install)
    [ "$REPLACE_CONFIGS" -eq 0 ] || args+=(--replace)
    [ "$DRY_RUN" -eq 0 ] || args+=(--dry-run)
    BACKUP_DIR="$BACKUP_ROOT" python3 "$SELF_DIR/manage-configs.py" "${args[@]}"
}

step_shell() {
    section "Zsh"
    local zsh_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
    if [ ! -d "$HOME/.oh-my-zsh" ]; then
        info "oh-my-zsh"
        if [ "$DRY_RUN" -eq 0 ]; then
            sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended >/dev/null
        fi
    fi
    git_clone_once() { # git_clone_once <url> <каталог>
        if [ -d "$2" ]; then return 0; fi
        info "$(basename "$2")"
        run git clone --depth=1 "$1" "$2"
    }
    git_clone_once https://github.com/romkatv/powerlevel10k.git "$zsh_custom/themes/powerlevel10k"
    git_clone_once https://github.com/zsh-users/zsh-autosuggestions.git "$zsh_custom/plugins/zsh-autosuggestions"
    git_clone_once https://github.com/zsh-users/zsh-syntax-highlighting.git "$zsh_custom/plugins/zsh-syntax-highlighting"
    if ask "Сделать zsh оболочкой по умолчанию для $USER?"; then
        run sudo chsh -s "$(command -v zsh || echo /usr/bin/zsh)" "$USER"
        ok "zsh — оболочка по умолчанию"
    fi
}

install_cursor() {
    local tmp
    if [ -d /usr/share/icons/Bibata-Modern-Classic ]; then ok "курсор Bibata уже установлен"; return; fi
    info "курсор Bibata-Modern-Classic"
    [ "$DRY_RUN" -eq 1 ] && return
    tmp=$(mktemp -d)
    if curl -fsSL --connect-timeout 10 --max-time 120 "$CURSOR_URL" -o "$tmp/bibata.tar.xz" &&
        tar -xf "$tmp/bibata.tar.xz" -C "$tmp" && [ -d "$tmp/Bibata-Modern-Classic" ]; then
        sudo cp -r "$tmp/Bibata-Modern-Classic" /usr/share/icons/
        ok "курсор установлен"
    else
        warn "не удалось скачать курсор — будет курсор по умолчанию"
    fi
    rm -rf "$tmp"
}

install_wallpapers() {
    local names name dest n=0
    info "фирменные обои → $WALLPAPER_DIR/arch-setup-dark.png"
    [ "$DRY_RUN" -eq 1 ] && return
    mkdir -p "$WALLPAPER_DIR"
    [ -e "$WALLPAPER_DIR/arch-setup-dark.png" ] || cp "$ROOT/docs/wallpapers/arch-setup-dark.png" "$WALLPAPER_DIR/"
    [ "$EXTRA_WALLPAPERS" -eq 1 ] || return 0
    info "скачиваем дополнительные обои из коллекции прототипа ($PROTOTYPE)"
    names=$(curl -fsSL --connect-timeout 10 --max-time 30 "$WALLPAPER_API" | jq -r '.page[].name' | shuf -n 5) || true
    while IFS= read -r name; do
        # имя из внешнего API: только имя файла, без путей и «..»
        case "$name" in
            '' | */* | *..*) continue ;;
        esac
        dest="$WALLPAPER_DIR/$name"
        [ ! -e "$dest" ] && [ ! -L "$dest" ] || continue
        if curl --fail -fsSL --connect-timeout 10 --max-time 60 -o "$dest" "$WALLPAPER_RAW/$name"; then
            n=$((n + 1))
        else
            rm -f "$dest"
        fi
    done <<<"$names"
    if [ "$n" -gt 0 ]; then
        ok "обоев скачано: $n"
    else
        warn "обои не скачались — положите свои в $WALLPAPER_DIR"
    fi
}

step_theme() {
    section "Тема"
    if ! group_selected i3-wm && ! group_selected hyprland && [ "$ONLY" != theme ]; then
        info "графическая сессия не выбрана"
        return
    fi
    local schema=org.gnome.desktop.interface
    if [ "$DRY_RUN" -eq 0 ] && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v gsettings >/dev/null; then
        gsettings set $schema gtk-theme 'adw-gtk3-dark'
        gsettings set $schema color-scheme 'prefer-dark'
        gsettings set $schema icon-theme 'Papirus-Dark'
        gsettings set $schema cursor-theme 'Bibata-Modern-Classic'
        ok "тема GTK, значки и курсор заданы"
    fi
    install_cursor
    if command -v nwg-look >/dev/null && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
        run nwg-look -a
    fi
    install_wallpapers
    if [ -x "$HOME/.config/bin/restore-wall.sh" ] && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
        run "$HOME/.config/bin/restore-wall.sh" "$WALLPAPER_DIR/arch-setup-dark.png" || warn "палитра применится при первом входе в сессию"
    fi
}

step_boot_splash() {
    group_selected plymouth || return 0
    section "Заставка загрузки"
    if [ "$DRY_RUN" -eq 1 ]; then
        "$SELF_DIR/boot-splash.sh" --dry-run
    else
        "$SELF_DIR/boot-splash.sh" --enable
    fi
}

step_finish() {
    section "Готово"
    ok "профиль $PROFILE настроен"
    if [ "$PROFILE" = desktop ]; then
        info "на экране входа GDM (шестерёнка) доступны сессии «Hyprland» и «i3 — arch-setup (X11)»"
    else
        info "вход по SSH: ssh $USER@<адрес>"
        if [ "$ENABLE_RDP" -eq 1 ]; then info "рабочий стол по RDP: порт 3389"; fi
        if group_selected i3-wm; then info "VNC через SSH-туннель: ~/.config/bin/x11vnc-start.sh"; fi
    fi
    info "документация и сочетания клавиш: README.md в $ROOT"
    info "репозиторий: $REPO_URL (проект-прототип: $PROTOTYPE)"
    warn "перезагрузитесь, чтобы применились все изменения (ядро, драйверы, группы)"
}

# ───────────────────────── запуск ─────────────────────────
trap 'die "ошибка в строке $LINENO: $BASH_COMMAND"' ERR

select_profile
select_groups
if { group_selected i3-wm || group_selected hyprland; } && ! group_selected kitty; then
    die "графические профили требуют desktop-common"
fi
if [ "$ENABLE_DOCKER" -eq 1 ] && ! group_selected docker; then
    die "--enable-docker требует --with devops"
fi
if [ "$ENABLE_HEADLESS" -eq 1 ] && ! group_selected i3-wm; then
    die "--enable-headless требует X11"
fi
if [ "$ENABLE_RDP" -eq 1 ] && ! group_selected xrdp; then
    die "--enable-rdp требует --with xrdp или профиль server"
fi
if group_selected xrdp && ! group_selected i3-wm; then
    die "xrdp требует группу x11"
fi
info "группы пакетов: ${GROUPS_REPO[*]:-} ${GROUPS_AUR[*]:-}"
info "профиль: $PROFILE · SSH desktop=$ENABLE_SSH · Docker=$ENABLE_DOCKER · RDP=$ENABLE_RDP · headless=$ENABLE_HEADLESS"
[ "$DRY_RUN" -eq 1 ] && warn "режим --dry-run: ничего не меняется"

for step in "${STEPS[@]}"; do
    step_enabled "$step" || continue
    case "$step" in
        deps) step_deps ;;
        pacman) pacman_tweaks ;;
        yay) step_yay ;;
        packages) step_packages ;;
        system) step_system ;;
        services) step_services ;;
        configs) step_configs ;;
        shell) step_shell ;;
        theme) step_theme ;;
        boot-splash) step_boot_splash ;;
        finish) step_finish ;;
    esac
done
