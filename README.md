<p align="center">
  <img src="docs/brand/banner.png" alt="arch-setup — Arch Linux · Hyprland + i3 · desktop & home server" width="100%">
</p>

<h3 align="center">Рабочий стол и домашний сервер на Arch Linux: две сессии, один дизайн</h3>

<p align="center">
  <code>Hyprland (Wayland)</code> · <code>i3 (X11)</code> · <code>polybar</code> · <code>dunst</code> · <code>matugen</code> · <code>picom</code>
</p>

<p align="center">
  <a href="README-en.md">English</a> · <b>Русский</b>
</p>

---

**arch-setup** — установщик и конфигурация для Arch Linux, которые превращают чистую
систему в готовое рабочее место: две сессии на выбор (Hyprland на Wayland и i3 на X11)
с одинаковым оформлением, панелью, уведомлениями, блокировкой экрана и палитрой,
плюс серверный профиль — SSH, RDP/VNC, firewall, резервные копии и обслуживание.

Проект вырос из [retrilzzy/dotfiles](https://github.com/retrilzzy/dotfiles): дизайн,
цветовая схема и структура конфигов взяты оттуда, но это самостоятельный проект —
добавлена полноценная X11-сессия, установщик с профилями, серверная часть и документация.

## Содержание

- [Возможности](#возможности)
- [Скриншоты](#скриншоты)
- [Установка](#установка)
- [Две сессии](#две-сессии)
- [Сочетания клавиш](#сочетания-клавиш)
- [Где что лежит](#где-что-лежит)
- [Настройка под себя](#настройка-под-себя)
- [Домашний сервер](#домашний-сервер)
- [Агенты и автоматизация](#агенты-и-автоматизация)
- [Обслуживание и восстановление](#обслуживание-и-восстановление)
- [Устранение неполадок](#устранение-неполадок)
- [Структура репозитория](#структура-репозитория)
- [Благодарности и лицензия](#благодарности-и-лицензия)

## Возможности

- **Две сессии с одним дизайном.** Hyprland (Wayland) и i3 (X11): одинаковые отступы,
  скругления, палитра и сочетания клавиш. Новые окна делятся
  по длинной стороне, как dwindle в Hyprland. На экране входа GDM
  доступны обе — можно переключаться без переустановки.
- **Палитра из обоев.** `matugen` строит цветовую схему по картинке и раскладывает её
  по шаблонам: Hyprland/i3, waybar/polybar, kitty, GTK, Qt, dunst/swaync, wlogout, cava,
  vicinae, Xresources. Сменили обои — сменилась вся тема.
- **Два режима панели.** «Работа» показывает время, рабочие столы и основные состояния,
  «Мониторинг» добавляет CPU, температуру, память и скорость сети. На узких экранах
  длинный заголовок и вторичные показатели скрываются. `Super+I` открывает общие
  центр управления с плитками Wi-Fi, Bluetooth, микрофона, питания, ползунками громкости и яркости, мультимедиа, темой и акцентом; без GTK доступно меню Rofi.
  Щелчок по часам открывает календарь, по колокольчику — уведомления. Клавиши громкости, микрофона и яркости показывают общий анимированный OSD.
- **Светлая и тёмная тема.** Режим «Авто» выбирает светлую палитру с 08:00 до 19:00 по местному времени. В центре управления можно выбрать постоянную тему и акцент из обоев, Arch Blue, бирюзовый, фиолетовый или янтарный. Настройки сохраняются в `~/.config/arch-setup/theme.json`.
- **Уведомления, блокировка, меню выхода.** dunst/swaync, rofi/wlogout — в одной палитре.
  Экран блокировки X11 — как hyprlock: размытые обои, время, поле пароля,
  кнопки сна/выключения/перезагрузки и заряд батареи.
- **Плавные окна.** picom плавно показывает и скрывает окна (fade) — без «прыжков»
  и без полос рабочего стола вокруг всплывающих панелей.
- **X11-сессия для инструментов и агентов.** В X11 работают `xdotool`, `wmctrl`,
  `import`/`maim`, `xclip` — то, чем управляют автоматизация и LLM-агенты.
  Для сервера есть невидимый «безголовый» рабочий стол на `:98`.
- **Серверный профиль.** SSH с лимитами и fail2ban, RDP (xrdp) с сессией i3,
  VNC (x11vnc), firewall (ufw), zram, резервные копии (restic), проверка обновлений,
  обслуживание диска и журнала, поддержка ИБП (NUT).
- **Инструменты DevOps.** Docker, Podman, Kubernetes (kubectl, helm, k9s, kind),
  Terraform/OpenTofu, Ansible, sops/age, trivy, сеть и диагностика — группа `devops`.
- **Повторяемая установка.** Идемпотентный `Scripts/install.sh`: можно запускать
  повторно, конфиги сохраняются в `~/.config-backups/<дата>`, есть `restore.sh`
  и режим `--dry-run`.

## Скриншоты

<p align="center">
  <a href="docs/screenshots/desktop-x11.png"><img src="docs/screenshots/desktop-x11.png" alt="X11-сессия: i3, polybar, picom" width="100%"></a>
  <br>
  <sub><b>i3 (X11)</b>: два терминала и редактор, панель polybar, обои проекта</sub>
</p>

<table align="center">
  <tr>
    <td align="center" width="50%">
      <a href="docs/screenshots/bar.png"><img src="docs/screenshots/bar.png" alt="Панель polybar" width="100%"></a><br>
      <sub><b>Панель</b>: рабочие столы, время, связь, батарея</sub>
    </td>
    <td align="center" width="50%">
      <a href="docs/screenshots/floating-window.png"><img src="docs/screenshots/floating-window.png" alt="Плавающее окно" width="100%"></a><br>
      <sub><b>Плавающее окно</b>: правила i3 и скругления picom</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <a href="docs/screenshots/notifications.png"><img src="docs/screenshots/notifications.png" alt="Уведомления dunst" width="100%"></a><br>
      <sub><b>Уведомления</b> в палитре обоев</sub>
    </td>
    <td align="center">
      <a href="docs/screenshots/power-menu.png"><img src="docs/screenshots/power-menu.png" alt="Меню выхода" width="100%"></a><br>
      <sub><b>Меню выхода</b>: те же действия, что в wlogout</sub>
    </td>
  </tr>
</table>

<p align="center">
  <a href="docs/screenshots/lock-screen.png"><img src="docs/screenshots/lock-screen.png" alt="Экран блокировки" width="100%"></a>
  <br>
  <sub><b>Блокировка</b>: размытые обои, время, дата, поле пароля</sub>
</p>

<p align="center">
  <img src="docs/screenshots/bar-monitoring.png" alt="Режим мониторинга" width="100%"><br>
  <sub><b>Мониторинг</b>: нагрузка, температура и память</sub>
</p>

<p align="center">
  <img src="docs/screenshots/quick-settings.png" alt="Быстрые настройки" width="360"><br>
  <sub><b>Быстрые настройки</b> (Super+I), демонстрационные значения</sub>
</p>

> Скриншоты сгенерированы скриптом [`Scripts/screenshots.sh`](Scripts/screenshots.sh)
> на отдельном виртуальном экране с временным HOME и настройками из репозитория;
> значения устройств для демонстрации подменяются. Запускается настоящая X11-сессия, снимаются
> реальные окна и панель, а обои и блюр под полупрозрачными окнами восстанавливаются
> композитором (виртуальный X-сервер не отдаёт фон корневого окна при снимке).
> Конфигурация Hyprland использует ту же палитру и режимы панели.

## Установка

Нужен свежий Arch Linux (x86_64), подключение к сети, обычный пользователь с `sudo`
и около 6–8 ГБ свободного места под приложения.

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh | bash
```

Установщик скачает репозиторий в `~/arch-setup`, спросит профиль и что доустановить,
затем поставит пакеты, системные файлы, службы и конфиги. После завершения — перезагрузка.

**Рабочая станция без вопросов:**

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile desktop --yes
```

**Домашний сервер:**

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile server --yes
```

**Сначала посмотреть, что будет сделано:**

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile desktop --yes --dry-run
```

### Параметры установщика

| Параметр | Значение |
|---|---|
| `--profile desktop\|server\|server-core` | рабочая станция, полный сервер или сервер без графических пакетов |
| `--yes` | без вопросов (профиль `desktop`, если не указан) |
| `--dry-run` | показать команды, ничего не меняя |
| `--only шаги` | выполнить только эти шаги: `deps,pacman,yay,packages,system,configs,services,shell,theme,boot-splash` |
| `--skip шаги` | пропустить шаги |
| `--with devops,dev,ai,devops-aur,remote-x11,xrdp,boot-splash` | выбрать дополнительные группы |
| `--enable-ssh` | включить SSH на desktop (на сервере включён по назначению профиля) |
| `--enable-docker` | включить Docker и дать пользователю доступ к его сокету; требует devops |
| `--enable-rdp` | включить xrdp вместе с профилем server или группой xrdp |
| `--enable-headless` | включить безголовую X11-сессию |
| `--replace-configs` | заменить конфликтующие управляемые файлы после создания копии |
| `--extra-wallpapers` | скачать дополнительные обои из коллекции прототипа |
| `--skip-group имя` | не ставить группу (например, `devops`, `hardware-nvidia`) |

На новой рабочей станции DevOps выбирается через `--with devops`. Для сервера без
графических пакетов используйте `--profile server-core`. Добавление `--with remote-x11`
установит i3 и RDP-пакеты. Включение доступа выполняется отдельными флагами.
Уже установленные пакеты и службы сохраняются. Без исходников загрузочный
`--dry-run` покажет план загрузки репозитория.

После установки desktop в GDM появится сессия **«i3 — arch-setup (X11)»** рядом с **Hyprland**.

### Заставка загрузки

На Arch Linux с GRUB и mkinitcpio можно включить заставку Plymouth с официальным
логотипом Arch Linux на графитовом фоне.

```bash
Scripts/boot-splash.sh --dry-run    # посмотреть план
Scripts/boot-splash.sh --enable     # установка и проверка
Scripts/boot-splash.sh --disable    # вернуть прежнюю тему и убрать параметры
```

При полной установке выберите `--with boot-splash`. Изменения вносятся через
дополнительные конфиги GRUB и mkinitcpio; перед пересборкой сохраняются текущие
образы и загрузочное меню. Если пересборка или проверка завершится ошибкой,
установщик восстановит файлы. Подробности и откат — [заставка загрузки](docs/boot-splash.md).

### Что ставится

| Группа | Профиль | Содержимое |
|---|---|---|
| `core` | оба | база Arch, NetworkManager, SSH, администрирование, man-страницы, CLI-утилиты |
| `desktop` | desktop | Hyprland + UWSM, waybar, swaync, hyprlock/hypridle |
| `desktop-common` | обе графические сессии | Kitty, Matugen, Rofi, GTK, шрифты, настройки устройств |
| `x11` | desktop, server, remote-x11 | i3, picom, polybar, dunst, rofi, feh, maim/slop, clipmenu, i3lock, xsettingsd |
| `apps` | desktop | Firefox, KeePassXC, LibreOffice, Calibre, tesseract, Remmina, Steam |
| `boot-splash` | по желанию | Plymouth |
| `devops` | server, дополнение | Docker, Podman, kubectl/helm/k9s, Terraform/OpenTofu, Ansible, sops, trivy, сеть |
| `dev` | по желанию | Go, Rust, Qt Creator, виртуализация, сборка ISO |
| `ai` | по желанию | llama.cpp, whisper.cpp |
| `remote-x11` | server, дополнение | x11vnc |
| `server` | server, server-core | sshfs, mosh, fail2ban, ufw, zram, chrony, restic, NUT |
| `server-aur` | server, remote-x11, xrdp | xrdp + xorgxrdp |
| `hardware-*` | оба | микрокод CPU, драйвер NVIDIA, утилиты ASUS — по обнаруженному железу |

Списки пакетов лежат в [`Scripts/packages/`](Scripts/packages), их можно править.
Проверка, что все имена существуют в репозиториях и AUR:

```bash
Scripts/check-packages.sh
```

## Две сессии

| | Hyprland (Wayland) | i3 (X11) |
|---|---|---|
| Оконный менеджер | Hyprland + UWSM | i3 4.25 |
| Панель | waybar | polybar |
| Композитор | встроенный | picom |
| Уведомления | swaync | dunst |
| Лаунчер | vicinae | vicinae (работает и в X11) |
| Блокировка | hyprlock | i3lock-color |
| Меню выхода | wlogout | rofi |
| Автозапуск | `hyprland/autostart.lua` | `~/.config/i3/config` (строки `exec`) |
| Бездействие | hypridle | xidlehook |
| Раскладка | Hyprland `input` | `setxkbmap` в `xsession-init.sh` |
| Скрипты для агентов | `hyprctl` (Lua API) | `xdotool`, `wmctrl`, `xclip` |

Обе сессии используют **одни и те же** скрипты в `~/.config/bin`: обои и палитра,
громкость, запись экрана, скриншоты, переключение панели, блокировка.

Переключение — на экране входа GDM: щёлкните по шестерёнке рядом с именем
пользователя и выберите сессию. Из уже запущенной сессии — выход и вход заново.

### Раскладка и Alt+Tab

- Раскладки `us,ru`, переключение **Alt+Shift** (одинаково в обеих сессиях).
- В X11 **Alt+Tab** обслуживает `alttab` (в Hyprland — `cycle_next`).

## Сочетания клавиш

`Super` — клавиша Windows. Ниже — основные клавиши; полный список для X11 —
в [`Configs/.config/i3/config`](Configs/.config/i3/config), для Hyprland —
в [`Configs/.config/hypr/hyprland/keybindings.lua`](Configs/.config/hypr/hyprland/keybindings.lua).
Буквенные сочетания в X11 заданы кодами клавиш (`bindcode`), поэтому работают
и в русской, и в английской раскладке.

### Приложения и лаунчер

| Клавиши | Действие |
|---|---|
| `Super+W` | терминал (kitty) |
| `Super+Shift+W` | плавающий терминал 700×400 |
| `Super+E` | файловый менеджер (Nautilus) |
| `Super+C` | редактор (VSCodium) |
| `Super+B` | браузер (Firefox) |
| `Super+K` | менеджер паролей (KeePassXC) |
| `Super+R` | лаунчер vicinae |
| `Super+V` | история буфера обмена (vicinae) |
| `Super+Shift+E` | поиск эмодзи (vicinae) |

### Окна

| Клавиши | Действие |
|---|---|
| `Super+Shift+Q` | закрыть окно |
| `Super+F` | плавающее окно вкл/выкл |
| `Super+S` | закрепить (pin / sticky) |
| `Super+A` | развернуть на весь экран (maximize) |
| `F11`, `Super+Alt+F` | полноэкранный режим |
| `Super+←/→/↑/↓` | фокус на окно в стороне |
| `Super+Ctrl+←/→/↑/↓` | изменить размер окна |
| `Super+Shift+←/→/↑/↓` | переместить окно |
| `Super+D` | переключить направление разбиения (togglesplit) |
| `Super+Shift+A` | направление следующего разбиения (pseudo/split) |
| `Alt+Tab` | переключение между окнами (в X11 — alttab) |

### Рабочие столы

| Клавиши | Действие |
|---|---|
| `Super+1…0` | перейти на рабочий стол 1–10 |
| `Super+Shift+1…0` | перенести окно на рабочий стол 1–10 и перейти туда |
| `Super+Tab` | показать/скрыть scratchpad |
| `Super+Shift+Tab` | перенести окно в scratchpad |

### Система

| Клавиши | Действие |
|---|---|
| `Super+L` | заблокировать экран |
| `Super+P` | меню выхода (wlogout / rofi) |
| `Super+I` | быстрые настройки и переключение режима панели |
| `Super+Shift+Escape` | выйти из сессии |
| `Super+Alt+S` | сон |
| `Super+Alt+D` | выключить экран |
| `Super+Escape` | показать/скрыть панель |
| `Super+Alt+P` | сменить обои (и палитру) |
| `Super+Shift+P` | выбрать обои из галереи |
| `Super+M` | выключить/включить микрофон |
| `Super+Shift+R` | запись экрана вкл/выкл |
| `Super+F3/F4/F5` | громкость −/+/mute |
| `Super+Z` / `Super+Shift+Z` | лупа / сбросить лупу |
| `Print` | выделить область → файл и буфер обмена |
| `Shift+Print` | весь экран → файл и буфер обмена |
| `Super+Shift+S` | область → редактор satty |
| `Super+Print` | скриншот → загрузка (zipline) |
| `XF86Audio*`, `XF86MonBrightness*` | мультимедиа и яркость |

### Отличия X11

| Действие | Hyprland | i3 (X11) |
|---|---|---|
| Панель уведомлений | `Super+N` — панель swaync | `Super+N` — история dunst |
| Запрет трансляции экрана | `Super+H` | — (в X11 нет такого понятия) |
| Лупа | масштаб курсора Hyprland | `magnus` |
| Ресайз окна за край | `resize_on_border` | `edge-resize.py`: тянется край в 3 px от границы окна |
| Выход из сессии | `uwsm stop` | `i3-msg exit` |
| Меню выхода | wlogout (сетка) | rofi (карточка) |

## Где что лежит

```
~/.config/
├── hypr/                 Hyprland: hyprland.lua + hyprland/{general,keybindings,rules,autostart,monitors,colors}.lua,
│                         hypridle.conf, hyprlock.conf
├── i3/config             X11-сессия: клавиши, правила окон, автозапуск
├── picom/picom.conf      композитор X11: блюр, скругления, прозрачность
├── polybar/              config.ini (модули и вид) + colors.ini (генерирует matugen)
├── dunst/dunstrc         уведомления X11 (генерируется из шаблона matugen)
├── rofi/                 power.rasi (меню выхода), config.rasi, остальные меню
├── waybar/               config.jsonc + styles.css + colors.css (Wayland)
├── swaync/               уведомления Wayland + theme.css
├── wlogout/              меню выхода Wayland: layout, style.css, colors.css
├── kitty/                kitty.conf, colors.conf (matugen)
├── matugen/              config.toml + templates/ — из чего собирается палитра
├── bin/                  все скрипты сессии (см. ниже)
├── xsettingsd/           xsettingsd.conf — тема и шрифт GTK в X11 (Xft/DPI = 96)
├── systemd/user/         arch-setup-*.service и *.timer (headless, обновления, бэкапы)
└── arch-setup/           backup.env — настройки резервных копий (создаётся вами)

~/.Xresources             курсор, DPI, цвета i3 (включает ~/.Xresources.d/colors)
~/.Xresources.d/colors    цвета i3 из matugen
~/.config-backups/        копии конфигов, сделанные установщиком
```

Системные файлы, которые ставит установщик:

| Файл | Назначение |
|---|---|
| `/usr/share/xsessions/arch-setup-i3.desktop` | сессия «i3 — arch-setup (X11)» в GDM |
| `/etc/X11/xinit/xinitrc.d/80-arch-setup-x11.sh` | масштаб текста GTK (`GDK_DPI_SCALE`) и тема Qt для X11-сессии |
| `/etc/X11/xorg.conf.d/41-arch-setup-touchpad.conf` | тачпад: естественная прокрутка, два пальца |
| `/etc/ssh/sshd_config.d/20-arch-setup.conf` | лимиты SSH (парольный вход сохраняется) |
| `/etc/fail2ban/jail.d/sshd.local` | бан после 5 неудачных входов |
| `/etc/systemd/journald.conf.d/50-arch-setup.conf` | журнал не больше 500 МБ |
| `/etc/systemd/zram-generator.conf` | сжатый swap в памяти (≤ 4 ГиБ) |
| `/etc/xrdp/startwm.sh` | сессия xrdp = i3 с оформлением проекта |
| `/etc/pam.d/arch-setup-lock` | PAM для экрана блокировки X11 (GTK): `pam_unix`, без `pam_faillock` |
| `/etc/pam.d/i3lock` | то же для запасного i3lock |
| `/etc/polkit-1/rules.d/49-arch-setup-colord.rules` | цветовые профили без пароля в RDP |

### Скрипты в `~/.config/bin`

| Скрипт | Что делает |
|---|---|
| `xsession-init.sh` | старт X11: XSETTINGS, раскладка, буфер обмена, блокировка, бездействие |
| `xsettings-sync.sh` | тема и шрифт GTK для X11; запускайте после смены темы в nwg-look |
| `session-lib.sh` | общие функции: тип сессии, буфер обмена, скриншоты, PID на экране |
| `wallpaper-lib.sh` | обои и палитра: awww (Wayland) / feh (X11) + matugen |
| `change-wall.sh`, `wall-selector.sh`, `restore-wall.sh` | смена, выбор и восстановление обоев |
| `lock.sh` | экран блокировки: GTK-блокировщик с откатом на i3lock |
| `lock-screen.py` | GTK-блокировщик: поле пароля, PAM, кнопки питания, батарея |
| `power-menu.sh` | меню выхода для X11 (rofi) |
| `logout-launch.sh` | меню выхода: wlogout в Wayland, rofi в X11 |
| `polybar-launch.sh`, `toggle-bar.sh` | запуск панели на всех экранах, скрыть/показать |
| `bar-fullscreen-watch.sh` | скрывает панель под полноэкранным окном (F11, видео) и возвращает обратно |
| `picom-watch.sh` | композитор с перезапуском и запасным backend |
| `edge-resize.py` | перетаскивание края окна мышью (как `resize_on_border` в Hyprland) |
| `vicinae-watch.sh` | сервер лаунчера vicinae с перезапуском после падения |
| `dwindle-exec.sh` | запуск приложения с разбиением по длинной стороне (dwindle) |
| `focus-dir.sh` | направленный фокус (в том числе с плавающих окон) |
| `window-maximize.sh`, `workspace-toggle.sh`, `zoom-toggle.sh` | максимизация, scratchpad, лупа |
| `screenshot.sh`, `screenshot-zipline.sh`, `screenshot-chibisafe.sh` | скриншоты и загрузка |
| `record.sh` | запись экрана (gpu-screen-recorder) |
| `volume-control.sh`, `mic-control.sh`, `brightness-control.sh`, `asus-profile.sh` | звук, микрофон, яркость, профиль ASUS |
| `bluetooth-status.sh`, `bluetooth-toggle.sh`, `mic-status.sh`, `net-status.sh` | модули панели |
| `wifi-status.sh`, `wifi-toggle.sh`, `wifi-menu.sh` | Wi-Fi в панели: SSID и сигнал, вкл/выкл, меню выбора сети |
| `idle-inhibitor.sh`, `idle-guard.sh` | запрет бездействия и его учёт |
| `alttab-start.sh` | Alt+Tab в X11 |
| `update-check.sh` | проверка обновлений (таймер) |
| `backup.sh` | резервные копии restic |
| `x11vnc-start.sh` | доступ к X-экрану по VNC |
| `apply-xresources.sh` | применить `~/.Xresources` и перезагрузить i3 |

## Настройка под себя

### Обои и палитра

```bash
~/.config/bin/change-wall.sh ~/Pictures/Wallpapers   # случайные обои + палитра
~/.config/bin/wall-selector.sh ~/Pictures/Wallpapers # выбрать из списка
```

`matugen` берёт цвет из картинки и перегенерирует файлы по шаблонам из
`~/.config/matugen/templates`. Список шаблонов и команды после генерации —
в `~/.config/matugen/config.toml`. Свой шаблон: положите файл в `templates/`
и добавьте секцию `[templates.имя]` с `input_path`, `output_path`, `post_hook`.

Официальные обои проекта — `docs/wallpapers/arch-setup-dark.png` (можно поставить
как свои: `~/.config/bin/change-wall.sh docs/wallpapers`).

### Панель

- **X11**: `~/.config/polybar/config.ini`. Модули включаются в `[bar/main]`
  (`modules-left`, `modules-center`, `modules-right`). Скрипт запуска определяет
  состав модулей по режиму, ширине экрана и наличию батареи:
  `~/.config/bin/polybar-launch.sh`. Яркость, профиль ASUS и выбор Wi-Fi вынесены
  в общие быстрые настройки.
- **Wayland**: `~/.config/waybar/config.jsonc` и `styles.css`.
- Перезапуск: `Super+Escape` (скрыть/показать) или `~/.config/bin/polybar-launch.sh main`.

### Горячие клавиши

- X11: правьте `~/.config/i3/config`, затем `i3-msg reload`.
- Hyprland: правьте `~/.config/hypr/hyprland/keybindings.lua`, затем `hyprctl reload`.

После правок в репозитории (не в `~/.config`) обновляйте систему так:

```bash
cd ~/arch-setup && Scripts/install.sh --only configs
```

Обновляются отдельные управляемые файлы. Установщик сохраняет локальные файлы,
включая `bin/.env` и `arch-setup/backup.env`. Перед применением просмотрите
`Scripts/install.sh --profile desktop --yes --only configs --dry-run`.
Конфликтующие файлы остаются на месте. Для применения проектной версии используйте
`--replace-configs`; предыдущие файлы сохраняются в `~/.config-backups/<дата>`.
Журнал `manifest.json` используется для обратного отката; локальные изменения после
установки будут сохранены. Для старых копий без журнала восстанавливаются
отсутствующие файлы, конфликты выводятся с путями к копиям.

Режим панели хранится в `~/.config/arch-setup/panel-mode`. Переключение доступно
в быстрых настройках или командой `~/.config/bin/panel-mode.sh toggle`.
Фирменные обои устанавливаются при первом входе. После смены обоев
`theme-apply.py` генерирует комплект Matugen во временном каталоге, применяет
его и обновляет состояние. При ошибке сохраняется прежний комплект.

### Тема GTK/Qt и масштаб

- GTK в Wayland: `nwg-look` (тема, значки, курсор) — значения хранятся в gsettings.
- GTK в X11: тема, значки и шрифт приходят из `xsettingsd`. После смены темы выполните
  `~/.config/bin/xsettings-sync.sh` — он обновит шрифт и размер курсора и перезагрузит
  демон. Без этого GTK-приложения в X11 выглядят светлыми и мельче.
- Масштаб текста: `gsettings set org.gnome.desktop.interface text-scaling-factor 1.2`
  (по умолчанию в проекте 1.2 — как в Wayland-сессии). В X11 значение применяется при
  входе: `/etc/X11/xinit/xinitrc.d/80-arch-setup-x11.sh` выставляет из него
  `GDK_DPI_SCALE`. Передавать масштаб через `Xft/DPI` нельзя: Chromium и Electron
  читают его как масштаб всего интерфейса, и окна редакторов становятся на 20% крупнее.

### Шрифты

- Терминал: `~/.config/kitty/kitty.conf` (`font_family`, `font_size`).
- Панель X11: шрифты в `[bar/main]` (`font-0`, `font-1`, `font-2`).
- Интерфейс GTK: `gsettings set org.gnome.desktop.interface font-name 'Noto Sans 12'`.

### Пакеты и группы

Списки — обычные текстовые файлы в `Scripts/packages/` (по одному имени в строке,
`#` — комментарий). Добавили пакет — проверьте имена и примените:

```bash
Scripts/check-packages.sh
sudo pacman -S --needed $(grep -v '^#' Scripts/packages/devops.txt)
```

## Домашний сервер

Профиль `server` рассчитан на машину без монитора: рабочий стол i3 доступен
удалённо и локально, плюс обслуживание и защита. Подробности —
в [`docs/server.md`](docs/server.md).

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile server --yes --enable-rdp --enable-headless
```

### Доступ

| Способ | Как | Порт |
|---|---|---|
| SSH | `ssh пользователь@адрес` | 22 (настраивается) |
| RDP | любой RDP-клиент (Remmina, Windows) — сессия i3 | 3389, только из локальной сети |
| VNC | `~/.config/bin/x11vnc-start.sh` и SSH-туннель | 5900, localhost |
| Безголовый экран | `systemctl --user enable --now arch-setup-headless.service` | `DISPLAY=:98` |

RDP из интернета: не открывайте 3389 наружу — используйте SSH-туннель
(`ssh -L 3389:localhost:3389 пользователь@сервер`) или свою VPN.
VPN в проект намеренно не входит.

Для запуска RDP добавьте `--enable-rdp`. VNC по умолчанию слушает loopback;
подключайтесь через `ssh -L 5900:localhost:5900 пользователь@сервер`.
При первом запуске `x11vnc-start.sh` создаёт пароль в `~/.vnc/passwd`.
`DISPLAY=:98 ~/.config/bin/x11vnc-start.sh` — поделиться безголовым экраном.

### Что включено

- `sshd` с лимитами (`MaxAuthTries 4`, `LoginGraceTime 30`); парольный вход
  оставлен, пока вы не проверите вход по ключу.
- `fail2ban`: бан на час после 5 неудачных попыток за 10 минут.
- `ufw`: входящие запрещены, SSH разрешён, RDP — только из приватных диапазонов.
- `zram`: сжатый swap в памяти (≤ 4 ГиБ), полезно на машинах без swap.
- `chrony`: точное время; `smartd` (по желанию) — здоровье дисков.
- `fstrim.timer`, `paccache.timer`, `reflector.timer` — обслуживание.
- Проверка обновлений: таймер `arch-setup-update-check.timer`, уведомление на экране.
- Резервные копии: `restic`, настройка в `~/.config/arch-setup/backup.env`
  (образец — `backup.env.example`), затем
  `systemctl --user enable --now arch-setup-backup.timer`.
- ИБП: пакет `nut` установлен; конфигурация `ups.conf`/`upsmon.conf` — под ваше
  оборудование (см. `docs/server.md`).

## Агенты и автоматизация

X11-сессия — единственная, которой можно управлять стандартными инструментами:
`xdotool`, `wmctrl`, `xclip`, `import`/`maim`. В Hyprland `xdotool` видит только
XWayland-окна, поэтому для автоматизации используйте X11 или безголовый экран.

```bash
# безголовый рабочий стол (не мешает локальному входу и RDP)
systemctl --user start arch-setup-headless.service
export DISPLAY=:98

xdotool search --name .                 # список окон
xdotool search --name kitty windowactivate --sync
xdotool type --delay 20 'echo hello'
xdotool key Return
xdotool getactivewindow getwindowname
import -window root shot.png            # снимок экрана
xclip -selection clipboard -o           # буфер обмена
```

Подробные рецепты, ограничения и правила безопасности — в [`AGENTS.md`](AGENTS.md).

## Обслуживание и восстановление

```bash
yay -Syu                                # обновление системы (репозитории + AUR)
checkupdates                            # только проверка обновлений
journalctl --user -t arch-setup         # сообщения проверки обновлений
systemctl --user list-timers            # таймеры пользователя
sudo systemctl status sshd fail2ban xrdp
```

Восстановление конфигов из копии:

```bash
cd ~/arch-setup && Scripts/restore.sh          # выбрать копию из списка
Scripts/restore.sh ~/.config-backups/<дата>    # конкретную
```

Копии создаются, если установка изменяет управляемые файлы.

## Устранение неполадок

| Симптом | Что делать |
|---|---|
| В X11 GTK-приложения светлые и мелкий текст | `~/.config/bin/xsettings-sync.sh`; проверьте, что установлен `xsettingsd` |
| Print не копирует в буфер | Print привязан через `bindsym`: с i3 4.25 это покрывает все keycode клавиши, включая «ноутбучный» 218. Проверьте `xclip -selection clipboard -t image/png -o > /tmp/clip.png` после снимка |
| Буквенные сочетания не работают в русской раскладке | в X11 они заданы через `bindcode`; при своих привязках используйте `bindcode`, а не `bindsym` с буквой |
| Win+L не блокирует экран | xss-lock должен быть запущен с `--session="$XDG_SESSION_ID"` (так в `xsession-init.sh`); проверьте `pgrep -a xss-lock` и перезайдите в сессию |
| Панель выглядит без фона, модули «разбросаны» | не запущен `picom`: `~/.config/bin/picom-watch.sh &`; причина в `~/.cache/picom.log` |
| Win+L не блокирует или не пускает обратно | `xss-lock` должен быть с `--session`; на замке принудительно включается US, после разблокировки возвращается прежняя раскладка. Если аккаунт заблокирован: `sudo faillock --user $USER --reset`. Подробности — в `~/.cache`/journal |
| Вокруг всплывающих меню полоса с размытым фоном окна | в `picom.conf` должно быть правило `match = "override_redirect || window_type = 'menu'"` с `blur-background = false`; обновите конфиги и перезапустите picom |
| Верхняя панель обведена красной рамкой, окна сдвинуты вниз | i3 показывает `i3-nagbar` из-за ошибки в конфиге: посмотрите `/run/user/$(id -u)/i3/errorlog.*`, исправьте и `i3-msg reload` |
| Меню выхода показывает команды рядом с подписями | обновите конфиги: `Scripts/install.sh --only configs` |
| Electron-приложение не запускается в X11 | в `~/.config/code-flags.conf` и `electron-flags.conf` должен быть `--ozone-platform-hint=auto`, а не `--ozone-platform=wayland` |
| Экран блокировки чёрный | `change-wall.sh` сохраняет фон для блокировки; поставьте обои заново |
| Панель не появилась в X11 | `~/.config/bin/polybar-launch.sh main`; проверьте `~/.cache` и лог `polybar` |
| В X11 нет трея | i3bar не должен забирать системный трей: в `bar {}` нужен `tray_output none` (так в конфиге). После правки — `i3-msg reload`, затем `~/.config/bin/polybar-launch.sh main` |
| После смены обоев цвета не обновились | `~/.config/bin/restore-wall.sh` или `change-wall.sh` заново |
| Не работает Alt+Tab в X11 | перезапустите `~/.config/bin/alttab-start.sh` |

## Структура репозитория

```
arch-setup/
├── install.sh                 быстрый старт: клонирует репозиторий и запускает установщик
├── Scripts/
│   ├── install.sh             установщик: профили, пакеты, системные файлы, службы
│   ├── restore.sh             восстановление конфигов из копии
│   ├── check-packages.sh      проверка имён пакетов в репозиториях и AUR
│   ├── screenshots.sh         генерация скриншотов для документации
│   └── packages/              списки пакетов по группам
├── Configs/
│   ├── .config/               конфиги рабочего стола и скрипты
│   ├── etc/                   системные файлы (/etc)
│   ├── usr/                   файлы в /usr (сессия GDM)
│   ├── .Xresources(.d/)       ресурсы X11
│   └── .zshrc, .p10k.zsh, .nanorc
├── docs/
│   ├── brand/                 логотип, баннер, палитра
│   ├── screenshots/           скриншоты для README
│   ├── wallpapers/            обои проекта
│   └── server.md              подробности по домашнему серверу
├── AGENTS.md                  инструкция для агентов и автоматизации
├── README.md                  этот файл
└── README-en.md               краткая версия на английском
```

## Благодарности и лицензия

Дизайн и значительная часть конфигурации — из проекта
[**retrilzzy/dotfiles**](https://github.com/retrilzzy/dotfiles). Спасибо автору
за оформление, шаблоны matugen и структуру.

Проект использует: [Hyprland](https://hyprland.org), [i3](https://i3wm.org),
[polybar](https://polybar.github.io), [picom](https://github.com/yshui/picom),
[dunst](https://dunst-project.org), [rofi](https://github.com/davatorium/rofi),
[matugen](https://github.com/InioX/matugen), [kitty](https://sw.kovidgoyal.net/kitty),
[waybar](https://github.com/Alexays/Waybar), [swaync](https://github.com/ErikReider/SwayNotificationCenter),
[vicinae](https://github.com/vicinae/vicinae), а также
[JetBrains Mono Nerd Font](https://www.nerdfonts.com) и
[Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme).

Код и конфигурация этого репозитория — под лицензией MIT (см. [LICENSE](LICENSE)).
Файлы, унаследованные от прообраза, сохраняют авторство retrilzzy; в оригинальном
репозитории файл лицензии не указан.
