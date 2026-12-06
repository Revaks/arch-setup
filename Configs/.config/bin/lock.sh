#!/bin/bash
#
# Экран блокировки X11 (i3lock) в стиле hyprlock:
# размытые и затемнённые обои, дата, время в 12-часовом формате, имя пользователя, поле пароля.
# Фон пересобирается, когда меняются обои (~/.cache/lock_background).
# Медиа-клавиши и яркость работают и при заблокированном экране, как и в Hyprland.
#

set -euo pipefail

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

# background { blur_passes = 2, blur_size = 4, contrast = 0.8, brightness = 0.6, vibrancy = 0.16 }
if [[ -r $src ]] && { [[ ! -r $cache ]] || [[ $src -nt $cache ]]; }; then
    if ! magick "$src" -resize "${w}x${h}^" -gravity center -extent "${w}x${h}" \
        -blur 0x12 -modulate 60,116,100 "$cache"; then
        magick -size "${w}x${h}" xc:'#211f21' "$cache" || true
    fi
elif [[ ! -r $cache ]]; then
    magick -size "${w}x${h}" xc:'#211f21' "$cache" || true
fi
# Блокировка важнее фона: если картинку собрать не удалось, i3lock нарисует сплошной цвет.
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

# Положение элементов как в hyprlock.conf: отступы от центра экрана
#   дата −250, время −150, пользователь −50, поле ввода +130
# set +e: i3lock может завершиться по сигналу (выход из сессии), но раскладку
# всё равно нужно вернуть.
set +e
i3lock --nofork "${image_args[@]}" \
    --clock --time-str '%I:%M' --date-str '%A, %B %d' \
    --time-pos "x+w/2:y+h/2-150" \
    --date-pos "x+w/2:y+h/2-250" \
    --greeter-pos "x+w/2:y+h/2-50" \
    --ind-pos "x+w/2:y+h/2+130" \
    --time-font 'Inter Display:bold' --date-font 'Inter Display:bold' --greeter-font 'JetBrainsMono Nerd Font:bold' \
    --time-size 120 --date-size 25 --greeter-size 18 \
    --time-color E3E3E3B3 --date-color E3E3E3B3 --greeter-color E7E7E7CC \
    --greeter-text "$(printf '󰑓    %s' "$USER")" \
    --verif-text '' --wrong-text '' --noinput-text '' --lock-text '' --lockfailed-text '' \
    --indicator --radius 24 --ring-width 2 \
    --inside-color 1AFFFFFF --ring-color 00000000 --line-color 00000000 \
    --insidever-color FFFFFFFF --ringver-color 00000000 \
    --insidewrong-color FFFFFFFF --ringwrong-color 00000000 \
    --keyhl-color FFFFFFFF --bshl-color FFFFFFFF \
    --no-modkey-text \
    --pass-media-keys --pass-screen-keys --pass-volume-keys
lock_rc=$?
set -e

# Вернуть раскладку, с которой пользователь работал до блокировки
if [ -n "${prev_layout:-}" ]; then
    xkb-switch -s "$prev_layout" 2>/dev/null || true
fi
exit "$lock_rc"
