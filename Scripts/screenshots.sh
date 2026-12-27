#!/bin/bash
#
# Генерация скриншотов для документации и README.
#
# Поднимает настоящую X11-сессию (i3, polybar, dunst, xsettingsd) на невидимом
# виртуальном экране :97 во временной шине D-Bus, запускает демонстрационные окна
# и снимает их. Фон (обои проекта) и блюр под полупрозрачными окнами восстанавливает
# композитор: виртуальный X-сервер не отдаёт содержимое корневого окна при снимке.
#
#   Scripts/screenshots.sh            # всё в docs/screenshots/
#
# Временный HOME и XDG, новая шина и автоматически выбранный X-дисплей.
# Системные команды подменяются заглушками.
#
set -euo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SELF_DIR")"
OUT="$ROOT/docs/screenshots"
WALL="$ROOT/docs/wallpapers/arch-setup-dark.png"
W="${ARCH_SETUP_WIDTH:-1920}" H="${ARCH_SETUP_HEIGHT:-1080}"
T="$(mktemp -d /tmp/arch-setup-shots.XXXXXX)"
STUBS="$T/stubs"
mkdir -p "$OUT" "$STUBS" "$T/shots" "$T/home" "$T/runtime"
export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config"
export XDG_CACHE_HOME="$T/home/.cache" XDG_DATA_HOME="$T/home/.local/share"
export XDG_RUNTIME_DIR="$T/runtime"
chmod 700 "$XDG_RUNTIME_DIR"
cp -a "$ROOT/Configs/.config" "$HOME/"
cp -a "$ROOT/Configs/.Xresources" "$ROOT/Configs/.Xresources.d" "$HOME/"
unset DBUS_SESSION_BUS_ADDRESS PULSE_SERVER PIPEWIRE_REMOTE XAUTHORITY
export PULSE_SERVER="unix:$T/runtime/nonexistent-pulse"
export ARCH_SETUP_SHOTS="$T" ARCH_SETUP_LOCK_DRY_RUN=1
# The launcher owns this isolated display and all child processes.

# Отдельный IPC-сокет: иначе i3-msg подключится к живой сессии пользователя,
# если она запущена (i3-msg ищет сокет не только по DISPLAY).
export I3SOCK="$T/i3.sock"

# ───────────────────────── проверки ─────────────────────────
need() {
    local missing=()
    for c in "$@"; do command -v "$c" >/dev/null || missing+=("$c"); done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "Не хватает: ${missing[*]}" >&2
        echo "Установить: sudo pacman -S xorg-server-xvfb i3-wm polybar dunst rofi kitty neovim lsd fastfetch imagemagick xdotool jq python-pillow" >&2
        exit 1
    fi
}
need Xvfb i3 polybar dunst rofi kitty nvim lsd fastfetch import xdotool jq python3
[ -r "$WALL" ] || { echo "Нет обоев $WALL" >&2; exit 1; }
python3 -c 'import PIL' 2>/dev/null || { echo "Нужен python-pillow: sudo pacman -S python-pillow" >&2; exit 1; }

# ───────────────────────── изоляция и уборка ─────────────────────────
for c in systemctl loginctl brightnessctl xidlehook xss-lock nwg-look clipmenud \
    vicinae asusctl gnome-keyring-daemon blueman-applet nm-applet touchegg dunstctl pactl; do
    printf '#!/bin/bash\nexit 0\n' >"$STUBS/$c"
    chmod +x "$STUBS/$c"
done

# Stable demo data, no access to the user's NetworkManager or audio session.
cat >"$STUBS/nmcli" <<'STUB'
#!/bin/bash
case "$*" in
    "-t -f DEVICE,TYPE device") echo "wlan0:wifi" ;;
    "-t -f WIFI radio") echo enabled ;;
    "-g GENERAL.STATE device show wlan0") echo "100 (connected)" ;;
    "-g GENERAL.CONNECTION device show wlan0") echo Demo ;;
    "-t -f IN-USE,SSID,SIGNAL device wifi list --rescan no") echo '*:Demo:86' ;;
esac
STUB
cat >"$STUBS/bluetoothctl" <<'STUB'
#!/bin/bash
printf 'Controller 00:00:00:00:00:00\nPowered: no\n'
STUB
cat >"$STUBS/pactl" <<'STUB'
#!/bin/bash
case "$*" in
    "get-source-mute @DEFAULT_SOURCE@") echo "Mute: yes" ;;
    "get-sink-volume @DEFAULT_SINK@") echo "Volume: front-left: 36044 / 55% / -20 dB" ;;
esac
STUB
printf '#!/bin/sh\necho "panel,backlight,155,62%%,250"\n' >"$STUBS/brightnessctl"
chmod +x "$STUBS/"*
cat >"$HOME/.config/bin/cpu-usage.sh" <<'STUB'
#!/bin/sh
echo '{"text":"󰻠 23%"}'
STUB
cat >"$HOME/.config/bin/cpu-info.sh" <<'STUB'
#!/bin/sh
echo '{"text":"󱃂 60°C"}'
STUB

mine() { # PID процессов, начатых этим скриптом (по метке в окружении)
    local p
    for p in /proc/[0-9]*; do
        [[ ${p#/proc/} == "$$" ]] && continue
        if grep -zFxq "ARCH_SETUP_SHOTS=$T" "$p/environ" 2>/dev/null; then echo "${p#/proc/}"; fi
    done
}
cleanup() {
    local p
    for p in $(mine); do kill "$p" 2>/dev/null; done
    sleep 0.4
    for p in $(mine); do kill -9 "$p" 2>/dev/null; done
    if [ "${ARCH_SETUP_KEEP:-0}" = 1 ]; then
        echo "временный каталог сохранён: $T" >&2
    else
        rm -rf "$T"
    fi
}
trap cleanup EXIT

# ───────────────────────── подготовка сессии ─────────────────────────
# Polybar uses the actual monitor geometry from RandR.
cp "$HOME/.config/polybar/config.ini" "$T/poly.ini"
cp "$HOME/.config/polybar/colors.ini" "$T/colors.ini"

# i3 без автозапуска; место панели освобождаем отступом сверху
sed '/^exec/d' "$HOME/.config/i3/config" >"$T/i3.conf"
printf '\ngaps top 39\n' >>"$T/i3.conf"

# Demo terminal content is deterministic and contains no host-specific data.
cat >"$T/fastfetch-demo.sh" <<'STUB'
#!/bin/bash
printf '\e[38;2;23;147;209m  ╭────╮ ╭────╮\e[0m    OS     Arch Linux\n'
printf '\e[38;2;23;147;209m  │ >_ │ ╰────╯\e[0m    WM     i3\n'
printf '\e[38;2;23;147;209m  │    │ ╭────╮\e[0m    Shell  zsh\n'
printf '\e[38;2;23;147;209m  ╰────╯ ╰────╯\e[0m    Term   kitty\n'
printf '\n  arch-setup\n'
sleep 600
STUB

Xvfb -displayfd 3 -screen 0 "${W}x${H}x24" -nolisten tcp 3>"$T/display" >"$T/xvfb.log" 2>&1 &
for _ in {1..30}; do [ -s "$T/display" ] && break; sleep 0.1; done
[ -s "$T/display" ] || { cat "$T/xvfb.log" >&2; exit 1; }
export DISPLAY=":$(cat "$T/display")"
# Some Xvfb builds advertise a smaller RandR monitor than the root window.
read -r real_w real_h < <(xrandr --query | awk '/ connected/ {for(i=1;i<=NF;i++) if($i~/^[0-9]+x[0-9]+[+-]/){split($i,a,/[x+-]/);print a[1],a[2];exit}}') || true
if [[ "${real_w:-}" =~ ^[0-9]+$ && "${real_h:-}" =~ ^[0-9]+$ ]]; then
    W="$real_w" H="$real_h"
fi
unset WAYLAND_DISPLAY
export XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=i3 XDG_SESSION_DESKTOP=i3
export PATH="$STUBS:$PATH"

setsid dbus-run-session -- bash -c '
    echo "$DBUS_SESSION_BUS_ADDRESS" >'"$T"'/bus
    i3 -c '"$T"'/i3.conf >'"$T"'/i3.log 2>&1 &
    sleep 2
    POLY_RIGHT="tray privacy record xkb connection volume battery settings" \
        polybar -c '"$T"'/poly.ini main >'"$T"'/polybar.log 2>&1 &
    dunst -conf ~/.config/dunst/dunstrc >'"$T"'/dunst.log 2>&1 &
    ~/.config/bin/xsettings-sync.sh
    wait' >/dev/null 2>&1 &
sleep 5
BUS="$(cat "$T/bus")"

# ───────────────────────── демонстрационные окна ─────────────────────────
win() { timeout 10 xdotool search --name "$1" 2>/dev/null | head -1; }
hold() { "$@" >/dev/null 2>&1 & sleep 1; } # запустить и не ждать завершения

hold kitty --class zcshot --title "nvim" --directory "$ROOT" \
    nvim --clean -c 'set number laststatus=3 showtabline=0 signcolumn=no nowrap' \
    -c 'colorscheme habamax' -c '44' Configs/.config/hypr/hyprland/general.lua
hold kitty --class zcshot --title "fastfetch" --directory "$ROOT" bash "$T/fastfetch-demo.sh"
sleep 2
ff="$(win '^fastfetch$')"
if [ -n "${ff:-}" ]; then i3-msg -q "[id=$ff] focus, split vertical" || true; fi
hold kitty --class zcshot --title "repo" --directory "$ROOT" \
    bash -c 'printf "~/arch-setup  main\n\n"; lsd --color always -1; sleep 600'
i3-msg -q '[title="nvim"] focus'
sleep 3

# ───────────────────────── съёмка окон ─────────────────────────
i3-msg -t get_tree >"$T/tree.json"
jq -r '.. | objects | select(.type? == "con" and (.window? // 0) != 0) | "\(.window) \(.name) \(.window_rect.x),\(.window_rect.y) \(.window_rect.width)x\(.window_rect.height) focus=\(.focused)"' "$T/tree.json"
for id in $(jq -r '.. | objects | select(.type? == "con" and (.window? // 0) != 0) | .window' "$T/tree.json"); do
    timeout 10 import -window "$id" "$T/shots/win-$id.png" 2>/dev/null || true
done

polid="$(timeout 5 xdotool search --class polybar 2>/dev/null | tail -1)"
[ -n "$polid" ] || { cat "$T/polybar.log" >&2; exit 1; }
timeout 10 import -window "$polid" "$T/shots/polybar.png" 2>/dev/null
xwininfo -id "$polid" | awk '/Absolute upper-left X/{x=$NF}/Absolute upper-left Y/{y=$NF}/Width/{w=$NF}/Height/{h=$NF}END{print "{\"x\":"x",\"y\":"y",\"w\":"w",\"h\":"h"}"}' >"$T/polybar.json"

# Capture Monitoring using the actual session switcher.
DBUS_SESSION_BUS_ADDRESS="$BUS" "$HOME/.config/bin/panel-mode.sh" monitoring
sleep 3
monitoring_id="$(timeout 5 xdotool search --class polybar 2>/dev/null | tail -1 || true)"
if [ -n "$monitoring_id" ]; then
    timeout 10 import -window "$monitoring_id" "$OUT/bar-monitoring.png"
fi
DBUS_SESSION_BUS_ADDRESS="$BUS" "$HOME/.config/bin/panel-mode.sh" work
sleep 2

# ───────────────────────── плавающее окно ─────────────────────────
kitty --class kitty-float --title "float" --directory "$ROOT" \
    bash -c 'lsd --color always --tree --depth 2 Configs/.config/hypr | head -n 22; sleep 600' >/dev/null 2>&1 &
float_pid=$!
sleep 3
i3-msg -t get_tree >"$T/tree-float.json"
float_id=$(jq -r '.. | objects | select(.type? == "con" and .name? == "float") | .window' "$T/tree-float.json" | head -1)
[ -n "$float_id" ] && timeout 10 import -window "$float_id" "$T/shots/float.png" 2>/dev/null
kill "$float_pid" 2>/dev/null || true

# ───────────────────────── быстрые настройки ─────────────────────────
DBUS_SESSION_BUS_ADDRESS="$BUS" "$HOME/.config/bin/quick-settings.sh" >"$T/settings.log" 2>&1 &
settings_pid=$!
sid="$(timeout 10 xdotool search --sync --class arch-setup-settings 2>/dev/null | head -1 || true)"
if [ -n "$sid" ]; then
    sleep 2
    timeout 10 import -window "$sid" "$OUT/quick-settings.png"
    xdotool windowactivate --sync "$sid" key Escape || true
fi
kill "$settings_pid" 2>/dev/null || true

# ───────────────────────── уведомления ─────────────────────────
DBUS_SESSION_BUS_ADDRESS="$BUS" notify-send -t 60000 "arch-setup" \
    "Доступны обновления: 3 пакета (репозитории: 2, AUR: 1)" -i system-software-update || true
sleep 1
DBUS_SESSION_BUS_ADDRESS="$BUS" notify-send -t 60000 "Запись экрана" \
    "Сохранено в ~/Videos/Recordings" -i media-record || true
sleep 2
: >"$T/dunst.json"
for id in $(timeout 5 xdotool search --class dunst 2>/dev/null); do
    timeout 10 import -window "$id" "$T/shots/dunst-$id.png" 2>/dev/null || continue
    xwininfo -id "$id" | awk -v id="$id" '/Absolute upper-left X/{x=$NF}/Absolute upper-left Y/{y=$NF}/Width/{w=$NF}/Height/{h=$NF}END{printf "{\"id\":\"%s\",\"x\":%s,\"y\":%s,\"w\":%s,\"h\":%s}\n", id,x,y,w,h}' >>"$T/dunst.json"
done

# ───────────────────────── меню выхода ─────────────────────────
"$HOME/.config/bin/power-menu.sh" >"$T/rofi.log" 2>&1 &
sleep 3
rid="$(timeout 5 xdotool search --class Rofi 2>/dev/null | tail -1)"
[ -n "${rid:-}" ] && timeout 10 import -window "$rid" "$T/shots/rofi.png" 2>/dev/null
xwininfo -id "${rid:-0}" 2>/dev/null | awk '/Absolute upper-left X/{x=$NF}/Absolute upper-left Y/{y=$NF}/Width/{w=$NF}/Height/{h=$NF}END{if (w) print "{\"x\":"x",\"y\":"y",\"w\":"w",\"h\":"h"}"}' >"$T/rofi.json"
# завершаем только своё окно rofi: pkill -x rofi закрыл бы меню пользователя в его сессии
if [ -n "${rid:-}" ]; then kill "$(xdotool getwindowpid "$rid" 2>/dev/null)" 2>/dev/null || true; fi
sleep 1

# ───────────────────────── экран блокировки ─────────────────────────
mkdir -p "$HOME/.cache"
cp "$WALL" "$HOME/.cache/lock_background"
USER=arch LOCK_NO_FALLBACK=1 "$HOME/.config/bin/lock.sh" >"$T/lock.log" 2>&1 &
sleep 4
lid="$(timeout 5 xdotool search --class 'arch-setup-lock' 2>/dev/null | tail -1)"
[ -z "${lid:-}" ] && lid="$(timeout 5 xdotool search --class i3lock 2>/dev/null | tail -1)"
# снимок всего экрана: блокировщик полноэкранный, а у GTK-окна бывает ARGB
[ -n "${lid:-}" ] && timeout 15 import -window root -crop "${W}x${H}+0+0" "$T/shots/lock.png" 2>/dev/null
# завершаем только свой блокировщик (LOCK_NO_FALLBACK не даёт поднять i3lock)
if [ -n "${lid:-}" ]; then kill "$(xdotool getwindowpid "$lid" 2>/dev/null)" 2>/dev/null || true; fi
sleep 1

# ───────────────────────── сборка кадров ─────────────────────────
python3 - "$T" "$OUT" "$WALL" "$W" "$H" <<'PY'
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageColor

T, OUT, WALL, W, H = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5])
S = os.path.join(T, "shots")


def cover(im, w, h):
    r = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * r), round(im.height * r)), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((x, y, x + w, y + h))


def mask(w, h, radius, ss=4):
    m = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=radius * ss, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def blur_under(base, box, radius=13):
    x, y, w, h = box
    region = base.crop((x, y, x + w, y + h)).convert("RGB").filter(ImageFilter.GaussianBlur(radius))
    base.paste(region.convert("RGBA"), (x, y))


def window_layer(path, w, h, radius, border, opacity):
    im = Image.open(path).convert("RGB").resize((w, h), Image.LANCZOS)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    layer.paste(im, (0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([1, 1, w - 2, h - 2], radius=max(1, radius - 1),
                        outline=ImageColor.getrgb(border) + (255,), width=2)
    layer.putalpha(mask(w, h, radius).point(lambda v: int(v * opacity)))
    return layer


def paste_window(base, path, rect, radius=13, border="#484648", opacity=0.94):
    x, y, w, h = rect
    blur_under(base, rect)
    base.alpha_composite(window_layer(path, w, h, radius, border, opacity), (x, y))


desk = cover(Image.open(WALL).convert("RGB"), W, H).convert("RGBA")
tree = json.load(open(os.path.join(T, "tree.json")))

# окна i3: заголовок → узел дерева
wins = {}
def walk(node):
    if isinstance(node, dict):
        if node.get("type") == "con" and node.get("window") and node.get("name"):
            wins[node["name"]] = node
        for key in ("nodes", "floating_nodes"):
            for child in node.get(key, []) or []:
                walk(child)
walk(tree)

order = [("fastfetch", "#484648"), ("repo", "#484648"), ("nvim", "#939091")]
for name, border in order:
    node = wins.get(name)
    if not node:
        continue
    r = node["rect"]  # rect — абсолютные координаты на экране (window_rect — относительные)
    path = os.path.join(S, f'win-{node["window"]}.png')
    if os.path.exists(path):
        paste_window(desk, path, (r["x"], r["y"], r["width"], r["height"]), border=border)

bar = json.load(open(os.path.join(T, "polybar.json")))
box = (bar["x"], bar["y"], bar["w"], bar["h"])
blur_under(desk, box)
bar_im = Image.open(os.path.join(S, "polybar.png")).convert("RGBA")
bar_im.putalpha(mask(bar["w"], bar["h"], 15).point(lambda v: int(v * 0.97)))
desk.alpha_composite(bar_im, (bar["x"], bar["y"]))

desk_rgb = desk.convert("RGB")
desk_rgb.save(os.path.join(OUT, "desktop-x11.png"))
desk_rgb.crop((0, 0, W, 60)).save(os.path.join(OUT, "bar.png"))

# плавающее окно
float_tree = json.load(open(os.path.join(T, "tree-float.json")))
fnode = None
def find(node, title):
    global fnode
    if isinstance(node, dict):
        if node.get("type") == "con" and node.get("name") == title:
            fnode = node
        for key in ("nodes", "floating_nodes"):
            for child in node.get(key, []) or []:
                find(child, title)
find(float_tree, "float")
if fnode and os.path.exists(os.path.join(S, "float.png")):
    r = fnode["rect"]
    floating = desk_rgb.convert("RGBA")
    paste_window(floating, os.path.join(S, "float.png"),
                 (r["x"], r["y"], r["width"], r["height"]), border="#939091")
    floating.convert("RGB").save(os.path.join(OUT, "floating-window.png"))

# уведомления
notes = desk_rgb.convert("RGBA")
for line in open(os.path.join(T, "dunst.json")):
    line = line.strip()
    if not line:
        continue
    n = json.loads(line)
    path = os.path.join(S, f'dunst-{n["id"]}.png')
    if not os.path.exists(path):
        continue
    im = Image.open(path).convert("RGBA")
    im = im.resize((n["w"], n["h"]), Image.LANCZOS)
    blur_under(notes, (n["x"], n["y"], n["w"], n["h"]))
    notes.alpha_composite(im, (n["x"], n["y"]))
notes.convert("RGB").save(os.path.join(OUT, "notifications.png"))

# меню выхода: rofi отдаёт окно с прозрачностью — накладываем как есть
if os.path.exists(os.path.join(T, "rofi.json")):
    try:
        rr = json.load(open(os.path.join(T, "rofi.json")))
        if rr.get("w") and os.path.exists(os.path.join(S, "rofi.png")):
            menu = desk_rgb.convert("RGBA")
            im = Image.open(os.path.join(S, "rofi.png")).convert("RGBA")
            menu.alpha_composite(im, (rr["x"], rr["y"]))
            menu.convert("RGB").save(os.path.join(OUT, "power-menu.png"))
    except json.JSONDecodeError:
        pass

# экран блокировки
if os.path.exists(os.path.join(S, "lock.png")):
    lock = Image.open(os.path.join(S, "lock.png")).convert("RGB")
    lock.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, "lock-screen.png"))

# деталь: скруглённый угол окна и блюр
detail = desk_rgb.crop((W // 2 + 40, 30, W // 2 + 240, 170)).resize((800, 560), Image.LANCZOS)
detail.save(os.path.join(OUT, "corner-detail.png"))

print("готово:", ", ".join(sorted(os.listdir(OUT))))
PY

echo
echo "Скриншоты: $OUT"
ls -la "$OUT" | awk 'NR > 1 { printf "  %-24s %8.1f KB\n", $9, $5 / 1024 }'
