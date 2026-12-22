# Ревью кода arch-setup

Дата ревью: 2026-12-22. Основание: `main@03c3ae6`. Объём: 50 shell-скриптов
(`Scripts/`, `Configs/.config/bin/`, `install.sh`), 5 Python-скриптов, 8 Lua-файлов
Hyprland, ~90 конфигов, 19 списков пакетов.

## Как проверяли

- `bash -n` — все shell-скрипты: **синтаксис в порядке**.
- `ShellCheck 0.12` (`-x`, все уровни): ошибок нет. Остаются только benign
  `SC2337` (`grep -q` в pipefail), `SC1091` (sourced-файлы ищутся относительно
  CWD) и намеренные word-split'ы — на них добавлены `shellcheck disable`.
- `python3 -m py_compile` + `pyflakes`: синтаксис в порядке, одно неиспользуемое
  импортирование (исправлено).
- Lua-синтаксис через `lupa` (`lua.compile`): все файлы в порядке.
- JSON/JSONC конфигов валидны (у `vicinae/settings.json` и `fastfetch/config.jsonc`
  комментарии `//` — это JSONC, приложения их принимают).
- Ручной аудит: установщик, блокировка экрана, `edge-resize.py`, watcher'ы,
  соответствие «бинарник в скрипте ↔ пакет в `Scripts/packages/`».

## Исправлено в этой ветке

| # | Файл | Что было | Исправление |
|---|------|----------|-------------|
| 1 | `Configs/.config/bin/window-maximize.sh` | `[[ -n "$focused" ]] && exit 1` — инвертированная проверка: при наличии фокуса скрипт всегда выходил с ошибкой, `Super+Alt+7` не работал | `-n` → `-z` |
| 2 | `Configs/.config/bin/backup.sh` | `shell) exec restic "$@"` — `restic` это shell-функция, `exec` её не запускает (`exec: restic: not found`, exit 127), а `$@` включал сам `shell` | Явный `exec restic --repo … --password-file … "${@:2}"` |
| 3 | `Configs/.config/bin/backup.sh` | `forget --prune $BACKUP_KEEP` при пустом `BACKUP_KEEP` — `forget` без `--keep-*` удаляет все снапшоты; пустой `BACKUP_PATHS` — `restic backup` без путей | Guard'ы на пустые значения |
| 4 | `Configs/.config/bin/edge-resize.py` | `floating != "auto_off"` — значения i3: `auto_on`/`user_on`/`auto_off`/`user_off`; `user_off` (явный тайлинг) считался плавающим и ресайзился через `resize set` + `move` | Проверка по множеству `("auto_on", "user_on")` |
| 5 | `Scripts/install.sh` (`step_theme`) | `gsettings set` без графической сессии (установка по SSH, профиль `server`) падал на D-Bus и ронял весь шаг | Guard по `DISPLAY`/`WAYLAND_DISPLAY`, `2>/dev/null \|\| true` |
| 6 | `Scripts/install.sh` (`install_wallpapers`) | Имя файла из внешнего API (`share.rzx.ovh`) использовалось как путь без проверки: `../…` уводил бы запись за пределы `WALLPAPER_DIR` | Только голое имя файла (`*/`, `..` отклоняются) |
| 7 | `Configs/.config/matugen/config.toml` | `input_path = './templates/vicinae.toml'` — единственный относительный путь; остальные `~/.config/...` | Приведён к общему виду |
| 8 | `Scripts/packages/x11-aur.txt` | `touchegg` запускается из `i3/config` (`exec … touchegg --client`), но пакета нигде не было — жесты тачпада мертвы | Добавлен `touchegg` (AUR) |
| 9 | `Scripts/packages/desktop.txt` | `grim`/`slurp` нужны напрямую (`record.sh`, `session-lib.sh`, бинд `Super+Shift+S`), а были только транзитивной зависимостью `hyprshot` | Добавлены явно |
| 10 | `Configs/.config/bin/toggle-bar.sh` | При показе панели `gaps top 39`, при старте i3 — `42` (значение из `i3/config`) | `39` → `42` |
| 11 | `Configs/.config/bin/brightness-control.sh` | `print_error` не выходил (валил JSON дальше), три вызова `brightnessctl -m` на один прогон, пустой `brightness` — арифметическая ошибка | `exit 1`, один вызов, guard'ы |
| 12 | `Configs/.config/bin/cpu-info.sh` | При `temp=N/A` `jq --argjson` падал; при пустом `/proc/cpuinfo` — деление на ноль | Иконка от `0`, `frequency=n/a` |
| 13 | `Configs/.config/bin/volume-control.sh`, `mic-control.sh` | Пустой `current_vol` (pactl без ответа) — арифметическая ошибка | Guard `^[0-9]+$` |
| 14 | `Scripts/check-packages.sh` | `exit "$missing"` при `missing > 255` оборачивается в `0` — «всё найдено» при 256 пропущенных | `exit 1` при любом пропуске |
| 15 | `Scripts/install.sh` (`step_yay`) | При падении `git clone`/`makepkg` временный каталог не убирался, `set -e` вылетал до `rm` | Очистка и `die` с понятным сообщением |
| 16 | `Configs/.config/kitty/custom-hints.py` | Неиспользуемый импорт `set_primary_selection` | Удалён |
| 17 | `.github/workflows/check.yml` | CI отсутствовал | Добавлен: `bash -n`, `shellcheck -S error`, `py_compile`, дубли в списках пакетов |

## Предложено, не исправлено (нужен живой X11/Hyprland для проверки)

### Безопасность

1. **`lock-screen.py` — один монитор.** Окно создаётся только для
   `display.get_primary_monitor()`. На многомониторной установке остальные
   экраны во время блокировки не закрыты. Нужен цикл по мониторам — одно
   окно на каждый (или `Gdk.MultiMonitor`/`Fullscreen`).
2. **`backup_configs` в `install.sh`** — `~/.config/bin/.env` (API-ключи
   ChibiSafe/Zipline) попадает в копию `~/.config-backups/…` с правами по
   умолчанию (`755`). Стоит `chmod 700` на каталог копии и `600` на `.env`.
3. **`screenshot-{chibisafe,zipline}.sh`** — `curl -s` без `--fail` и
   `--max-time`, `FILE_PATH=/tmp/<дата>.png` предсказуем. Один `jq` на
   невалидном ответе при `set -e` убивает скрипт до уведомления.
4. **`pam.d/arch-setup-lock` / `i3lock`** — `pam_unix` без `pam_faillock`.
   Осознанное решение (опечатки на lock screen не должны блокировать SSH/GDM),
   но стоит продумать rate-limit именно для lock-скрипта, а не глобальный.

### Установщик

5. **oh-my-zsh** в `step_shell`: `sh -c "$(curl …)"` — при падении `curl`
   команда пустая и «успешно» нечего не ставит. Проверить статус `curl`,
   скрывать `>/dev/null` только при успехе.
6. **`run` в `--dry-run`** печатает `$ cmd`, но вызывающие функции после
   `run` пишут `ok "… включён"` / `ok "… установлено"` — dry-run выглядит
   как успешная установка. Разнести `ok` по ветке `DRY_RUN`.
7. **`enable_now fstrim.timer / paccache.timer / reflector.timer`** — без
   guard'ов `have_pkg`/`command -v`; `--only services` без шага `packages`
   упадёт. Как и остальные `enable_now` — только если пакет есть.
8. **`pacman_tweaks`** — `sed` для `[multilib]` с `N` хрупкий к вариантам
   формата (`#Include = …`, пустые строки). Лучше парсить файл явно.
9. **`detect_hardware`** — при `--yes` драйвер `nvidia-open` ставится без
   подтверждения. Это осознанный компромисс, но стоит задокументировать
   в `--help`, а не только в комментарии.
10. **Копии конфигов (`backup_configs`/`apply_configs`)** — `cp -a .config/.`
    переносит `__pycache__` и служебные файлы; `chmod +x …/*.sh` не трогает
    `.py`. Переносить только известные поддеревья или добавить `chmod +x`
    для `*.py`.

### Скрипты сессии

11. **`record.sh`** — `pkill -f gpu-screen-recorder` по имени (в `AGENTS.md`
    прямо запрещено для чужих процессов). Сохранять PID при запуске и
    завершать только свой процесс.
12. **`net-status.sh`** — кэш скорости в `${XDG_RUNTIME_DIR}/arch-setup-net-$iface`
    общий для всех X-сессий (локальная, xrdp, `:98`). При смене сессии
    первый прогон даёт всплеск. Добавить суффикс по `DISPLAY`, как в
    `bar-fullscreen-watch.sh` и `vicinae-watch.sh`.
13. **`xsession-init.sh`** — таймер `systemctl suspend` на 120 с добавлен
    после таймера `loginctl lock-session` на 120 с. Порядок срабатывания
    в `xidlehook` не гарантирован: сон может опередить блокировку.
14. **`wallpaper-lib.sh`** — `matugen`/`feh`/`awww` без проверки результата:
    при отсутствии `matugen` палитра и `lock_background` молча не обновляются.
15. **`cpu-usage.sh`** — `vmstat 1 2` ждёт секунду на каждый прогон панели.
    Дельта `/proc/stat` с кэшем прошлого чтения (как в `net-status.sh`) —
    мгновенно.

### Конфиги

16. **`hyprland/keybindings.lua`** — зум курсора через вложенные `$(…)` в
    одной строке Lua/shell: хрупко к изменениям `hyprctl getoption`.
    Вынести в `bin/zoom-ctl.sh` с параметром `+0.3` / `-0.5`.
17. **`i3/config`** — `bindcode` с жёсткими keycode (US-раскладка). При
    смене раскладки по умолчанию бинды поедут. Рассмотреть `bindsym`
    там, где это возможно (как уже сделано с `Print`).
18. **`hyprland/colors.lua`** — `active_border`/`inactive_border` — глобалы,
    а не `local`. Работает, но загрязняет namespace; matugen-шаблон
    переписывает файл, поэтому `local` туда не влезет — оставить, но
    задокументировать.
19. **`Configs/.zshrc`** — `ARCHFLAGS="-arch x86_64"` (macOS-остаток),
    `export PATH` без кавычек и дублирующийся `export PATH` для npm.
    Косметика.

## Что сделано хорошо (не трогать)

- `session-lib.sh::pids_on_display` — корректная изоляция между X-сессиями
  через `/proc/<pid>/environ`, а не `pkill -x` вслепую.
- `lock.sh` — восстановление раскладки в `set +e`-ветке, fallback на
  `i3lock`, кэш фона по разрешению.
- `edge-resize.py` — `XAllowEvents(ReplayPointer)` для обычных кликов,
  кэш дерева i3 с TTL, `session_locked()` через lock-флаг.
- `wifi-menu.sh` — разбор `nmcli -t` с экранированными `\:`, дедупликация
  SSID по лучшему сигналу.
- Установщик: backup перед заменой конфигов, `--dry-run`, `--only/--skip`,
  профили, `sshd -t` перед применением, `ufw` до `--force enable`.
- `AGENTS.md` — реалистичные ограничения `xdotool`/`hyprctl`, запрет
  `pkill` по имени и правок `~/.config` напрямую.

## Проверка после правок

`bash -n` (все скрипты), `shellcheck -S error -x`, `py_compile`,
`pyflakes` (чисто), Lua-компиляция, плюс моки: `window-maximize` с
заглушкой `i3-msg`/`jq` (раньше exit 1 при фокусе, теперь идёт дальше),
`backup.sh shell` с фейковым `restic` (раньше exit 127).
