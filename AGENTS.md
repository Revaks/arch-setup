# Инструкция для агентов: управление рабочим столом

Этот файл — для автоматизации и LLM-агентов, которым нужно управлять рабочим столом
arch-setup. Кратко: **управляйте X11-сессией** (`xdotool`, `wmctrl`, `xclip`) или
безголовым экраном `:98`. В Hyprland (Wayland) `xdotool` видит только XWayland-окна
и для полноценного управления не годится.

## 1. Определить, где вы находитесь

```bash
echo "XDG_SESSION_TYPE=$XDG_SESSION_TYPE DISPLAY=$DISPLAY WAYLAND_DISPLAY=$WAYLAND_DISPLAY"
pgrep -x Hyprland >/dev/null && echo "Hyprland запущен"
pgrep -x i3 >/dev/null && echo "i3 запущен"
```

| Признак | Значит |
|---|---|
| `XDG_SESSION_TYPE=x11`, есть `DISPLAY` | X11-сессия: работают `xdotool`, `wmctrl`, `xclip`, `import`, `maim` |
| `XDG_SESSION_TYPE=wayland`, есть `WAYLAND_DISPLAY` | Hyprland: управление через `hyprctl`; `xdotool` — только XWayland |
| Задан `DISPLAY=:98` | безголовый экран (Xvfb), специально для агентов |

Проверка, что X-сервер отвечает:

```bash
xdpyinfo >/dev/null 2>&1 && echo ok
xdotool getdisplaygeometry
```

## 2. Безголовый экран `:98` (рекомендуется для сервера)

Отдельная сессия i3 на виртуальном X-сервере: не мешает локальному входу, RDP и
пользователю. Блокировка экрана и таймеры бездействия в ней отключены.

```bash
systemctl --user start arch-setup-headless.service
systemctl --user status arch-setup-headless.service
export DISPLAY=:98
xdotool getdisplaygeometry          # 1920 1080
xdotool search --name .             # список окон
```

Остановить:

```bash
systemctl --user stop arch-setup-headless.service
# при необходимости остановить и сам виртуальный экран
systemctl --user stop arch-setup-xvfb.service
```

Юниты: `arch-setup-xvfb.service` (Xvfb `:98`, 1920×1080) и
`arch-setup-headless.service` (i3 в приватной шине D-Bus). Файлы —
`~/.config/systemd/user/`.

## 3. Базовые операции (X11)

Все команды ниже выполняются с `DISPLAY`, указывающим на нужный экран
(`:98` для безголового, `:0` или `:1` для локальной X11-сессии).

### Окна

```bash
# список окон с заголовками
for w in $(xdotool search --name .); do echo "$w  $(xdotool getwindowname "$w")"; done

# найти окно по заголовку или классу
xdotool search --name 'Mozilla Firefox'
xdotool search --class 'kitty'

# дождаться появления окна (до 30 с)
for i in $(seq 60); do w=$(xdotool search --name 'Firefox' | head -1); [ -n "$w" ] && break; sleep 0.5; done

# активировать и работать с ним
xdotool windowactivate --sync "$w"
xdotool getactivewindow getwindowname
xdotool getwindowgeometry "$w"

# закрыть (мягко — отправить сигнал закрытия)
xdotool windowclose "$w"
```

### Ввод

```bash
xdotool type --delay 25 'echo hello'
xdotool key Return
xdotool key --clearmodifiers ctrl+shift+t
xdotool key --clearmodifiers super+Right      # сработает биндинг i3
xdotool mousemove 640 400 click 1
```

- Перед вводом обязательно активируйте окно: иначе текст уйдёт в никуда.
- `--clearmodifiers` снимает зажатые модификаторы — используйте его в автоматизации.
- Кириллицу надёжнее вставлять через буфер обмена:

```bash
printf 'Привет' | xclip -selection clipboard
xdotool key --clearmodifiers ctrl+v
```

### Запуск приложений

```bash
setsid kitty --class agent-terminal >/dev/null 2>&1 &
setsid firefox --new-window https://example.org >/dev/null 2>&1 &
```

`setsid` отвязывает процесс от вашей оболочки, чтобы он не умер вместе с ней.
Чтобы новое окно поделило текущее по длинной стороне (как dwindle), запускайте
приложение через `~/.config/bin/dwindle-exec.sh`:

```bash
~/.config/bin/dwindle-exec.sh kitty
~/.config/bin/dwindle-exec.sh firefox https://example.org
```
Ждите окно циклом из раздела «Окна», а не `sleep` на глаз.

### Рабочие столы и раскладка

```bash
i3-msg workspace 2
i3-msg move container to workspace 3
i3-msg layout toggle split
i3-msg -t get_workspaces | jq -c '[.[] | {num,name,focused}]'
i3-msg -t get_tree | jq -r '.. | objects | select(.type? == "con" and (.window? // 0) != 0) | "\(.window) \(.name)"'

xkb-switch            # текущая раскладка
xkb-switch -s ru      # переключить
```

### Скриншоты, буфер, уведомления

```bash
import -window root /tmp/screen.png                 # весь экран
import -window "$w" /tmp/window.png                 # конкретное окно
maim --select /tmp/region.png                       # выделить область мышью

xclip -selection clipboard -o                       # прочитать буфер
printf 'текст' | xclip -selection clipboard          # записать

notify-send 'Заголовок' 'Текст' -i dialog-information
```

Скриншоты могут содержать личные данные — не публикуйте их без проверки.

### Что нельзя прочитать через xdotool

Дерева доступности (accessibility) в X11 по умолчанию нет: структуру интерфейса
приложения `xdotool` не видит. Работайте через заголовок/класс окна, клавиатурные
сокращения приложения и снимки экрана. При необходимости распознавайте текст:

```bash
import -window "$w" png:- | tesseract - - -l rus+eng 2>/dev/null
```

## 4. Hyprland (Wayland)

`xdotool` здесь видит только XWayland-окна (обычно 1–2 из всех). Для управления
используйте `hyprctl`; синтаксис — Lua API:

```bash
hyprctl -j clients | jq -r '.[] | "\(.address) \(.class) \(.title)"'
hyprctl dispatch 'hl.dsp.focus({ window = "address:0x55..." })'
hyprctl dispatch 'hl.dsp.exec_cmd("kitty")'
hyprctl dispatch 'hl.dsp.window.close()'
hyprctl eval 'hl.dsp.send_key_state({ key = "Return", state = "down" })'
hyprctl eval 'hl.dsp.send_key_state({ key = "Return", state = "up" })'
```

Ограничения, проверенные на Hyprland 0.57:

- `hyprctl eval` возвращает только `ok`; чтобы получить значение, используйте
  `error("...")` внутри Lua.
- `hl.dsp.send_shortcut(...)` вызывает **биндинги**, а не набор текста в приложение.
- Отправленные «вниз» клавиши нужно отпускать `state = "up"`, иначе клавиша
  залипает и продолжает повторяться.
- Для полноценной автоматизации с текстом, кликами и скриншотами используйте
  X11-сессию или безголовый экран `:98`.

## 5. Правила безопасности

- **Не убивайте процессы по имени.** `pkill kitty`, `pkill -f code`, `pkill -f vicinae`
  могут закрыть работу пользователя. Работайте с конкретными окнами по ID или с
  процессами, которые запустили сами (сохраняйте PID).
- **Не запускайте `vicinae server --replace`** в живой сессии: это отбирает
  D-Bus-имя у работающего лаунчера пользователя.
- **Не блокируйте и не разблокируйте экран** пользователя (`i3lock`, `loginctl
  lock-session`) без явной просьбы. В безголовой сессии блокировка отключена.
- **Не меняйте конфиги напрямую в `~/.config`.** Правьте `Configs/` в репозитории
  и применяйте `Scripts/install.sh --only configs` — установщик сделает копию.
  Для отката есть `Scripts/restore.sh`.
- **Не читайте и не копируйте личные данные**: `~/.ssh`, `~/.gnupg`, менеджеры
  паролей, `.env`-файлы, профили Remmina, переписку. Скриншоты и логи перед
  публикацией проверяйте.
- **Не выполняйте `systemctl poweroff/reboot/suspend`** без разрешения.
- На сервере не открывайте RDP (3389) в интернет: только SSH-туннель или VPN.
- Не запускайте команды от `root`; для установки используйте `sudo` от пользователя.

## 6. Типовые сценарии

### Открыть сайт и сделать снимок

```bash
export DISPLAY=:98
setsid firefox --new-window https://example.org >/dev/null 2>&1 &
for i in $(seq 60); do w=$(xdotool search --name 'Firefox' | head -1); [ -n "$w" ] && break; sleep 0.5; done
xdotool windowactivate --sync "$w"
sleep 3
import -window root /tmp/example.png
```

### Заполнить форму в терминале

```bash
export DISPLAY=:98
setsid kitty --class agent >/dev/null 2>&1 &
for i in $(seq 40); do w=$(xdotool search --class '^kitty$' | tail -1); [ -n "$w" ] && break; sleep 0.5; done
xdotool windowactivate --sync "$w"
xdotool type --delay 20 'ls -la ~/arch-setup'
xdotool key Return
sleep 1
import -window "$w" /tmp/terminal.png
```

### Проверить, что сессия жива

```bash
systemctl --user is-active arch-setup-headless.service
DISPLAY=:98 i3-msg -t get_version >/dev/null && echo "i3 отвечает"
DISPLAY=:98 xdotool getdisplaygeometry
```

Если что-то не отвечает: `journalctl --user -u arch-setup-headless.service -u arch-setup-xvfb.service -n 50`.
