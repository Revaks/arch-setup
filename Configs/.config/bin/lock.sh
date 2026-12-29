#!/bin/bash
#
# Экран блокировки X11 в стиле hyprlock:
# размытые и затемнённые обои, дата, время, имя пользователя, поле пароля,
# кнопки сна/выключения/перезагрузки и заряд батареи.
# Основной блокировщик — lock-screen.py (GTK + PAM); если GTK недоступен,
# используется i3lock. Фон пересобирается при смене обоев (~/.cache/lock_background).
#

set -euo pipefail

# Пока экран заблокирован, edge-resize.py не трогает окна под блокировщиком:
# он проверяет этот файл и отдаёт клики блокировщику как обычные.
lock_flag="${XDG_RUNTIME_DIR:-/tmp}/arch-setup-lock.pid"
printf '%s\n' "$$" >"$lock_flag" 2>/dev/null || true
trap 'rm -f "$lock_flag"' EXIT

src="$HOME/.cache/lock_background"
mkdir -p "$HOME/.cache"

# Размер главного экрана. В выводе xrandr после "connected" может стоять "primary",
# поэтому ищем поле с геометрией, а не третью колонку.
w="" h=""
read -r w h < <(xrandr --current 2>/dev/null | awk '
    / connected/ {
        for (i = 1; i <= NF; i++) {
            if ($i ~ /^[0-9]+x[0-9]+\+/) { split($i, a, /[+x]/); print a[1], a[2]; exit }
        }
    }') || true
if ! [[ ${w:-} =~ ^[0-9]+$ && ${h:-} =~ ^[0-9]+$ ]]; then
    dims=$(xdpyinfo 2>/dev/null | awk '/dimensions:/{print $2; exit}')
    w=${dims%x*}
    h=${dims#*x}
fi
[[ ${w:-} =~ ^[0-9]+$ ]] || w=1920
[[ ${h:-} =~ ^[0-9]+$ ]] || h=1080
cache="$HOME/.cache/lock_screen_${w}x${h}.png"

# Match the generated Hyprlock brightness and blur on X11.
appearance="$HOME/.config/hypr/hyprlock-appearance.conf"
brightness=$(awk '/^\$lockBrightness/ {printf "%d", $3*100}' "$appearance" 2>/dev/null || true)
blur=$(awk '/^\$lockBlur/ {printf "%d", $3*2}' "$appearance" 2>/dev/null || true)
[[ $brightness =~ ^[0-9]+$ ]] || brightness=55
[[ $blur =~ ^[0-9]+$ ]] || blur=12
if [[ -r $src ]] && { [[ ! -r $cache ]] || [[ $src -nt $cache ]] || [[ $appearance -nt $cache ]]; }; then
    if ! magick "$src" -resize "${w}x${h}^" -gravity center -extent "${w}x${h}" \
        -blur "0x$blur" -modulate "$brightness,116,100" "$cache"; then
        magick -size "${w}x${h}" xc:'#211f21' "$cache" || true
    fi
elif [[ ! -r $cache ]]; then
    magick -size "${w}x${h}" xc:'#211f21' "$cache" || true
fi
# Запасной i3lock: если картинку собрать не удалось, он нарисует сплошной цвет.
image_args=(--image "$cache")
[[ -r $cache ]] || image_args=()

# Раскладка: i3lock не переключает группы, и при русской раскладке латинский пароль
# превращается в кириллицу — войти невозможно. На время блокировки включаем US,
# после разблокировки возвращаем прежнюю раскладку.
prev_layout="$(xkb-switch 2>/dev/null || true)"
# Переключаем группу, а не setxkbmap: иначе русская раскладка исчезнет из списка
# и вернуть её после разблокировки будет нечем.
if command -v xkb-switch >/dev/null; then
    xkb-switch -s us 2>/dev/null || true
fi

# Основной блокировщик: GTK-экран с полем пароля и кнопками питания.
# Если он недоступен/не смог захватить ввод — откатываемся на i3lock.
# set +e: блокировщик может завершиться по сигналу (выход из сессии), но раскладку
# всё равно нужно вернуть.
set +e
bin="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lock_rc=2
if [ -x "$bin/lock-screen.py" ] && command -v python3 >/dev/null; then
    LOCK_BACKGROUND="$cache" LOCK_USER="$USER" python3 "$bin/lock-screen.py"
    lock_rc=$?
fi
# LOCK_NO_FALLBACK=1 — служебный режим для скриншотов: не поднимать i3lock,
# если GTK-блокировщик был завершён снаружи.
if [ "$lock_rc" -ne 0 ] && [ "${LOCK_NO_FALLBACK:-0}" != 1 ]; then
    i3lock --nofork "${image_args[@]}" \
        --clock --time-str '%H:%M' --date-str '%A, %d %B' \
        --time-pos "x+w/2:y+h/2-150" \
        --date-pos "x+w/2:y+h/2-250" \
        --greeter-pos "x+w/2:y+h/2-50" \
        --ind-pos "x+w/2:y+h/2+130" \
        --time-font 'Inter Display:bold' --date-font 'Inter Display:bold' --greeter-font 'JetBrainsMono Nerd Font:bold' \
        --time-size 120 --date-size 25 --greeter-size 18 \
        --time-color E3E3E3B3 --date-color E3E3E3B3 --greeter-color E7E7E7CC \
        --greeter-text "$(printf '󰣇    %s' "$USER")" \
        --verif-text '' --wrong-text '' --noinput-text '' --lock-text '' --lockfailed-text '' \
        --indicator --radius 24 --ring-width 2 \
        --inside-color 1AFFFFFF --ring-color 00000000 --line-color 00000000 \
        --insidever-color FFFFFFFF --ringver-color 00000000 \
        --insidewrong-color FFFFFFFF --ringwrong-color 00000000 \
        --keyhl-color FFFFFFFF --bshl-color FFFFFFFF \
        --keylayout 0 \
        --pass-media-keys --pass-screen-keys --pass-volume-keys
    lock_rc=$?
fi
set -e

# Вернуть раскладку, с которой пользователь работал до блокировки
if [ -n "${prev_layout:-}" ]; then
    xkb-switch -s "$prev_layout" 2>/dev/null || true
fi
exit "$lock_rc"
