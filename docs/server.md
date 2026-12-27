# Домашний сервер: подробности

Профиль `server` ставится поверх базы и X11-окружения и добавляет удалённый доступ,
защиту и обслуживание. Рабочий стол — тот же i3 с оформлением проекта; локальный
монитор не обязателен.

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile server --yes --enable-rdp --enable-headless
```

Без графической части можно выбрать `--profile server-core`. Дополнение
`--with remote-x11` устанавливает i3 и RDP-пакеты. Флаги `--enable-rdp` и
`--enable-headless` включают соответствующие службы.

Установщик включает `sshd`, `fail2ban`, `xrdp` (с `--enable-rdp`), `chrony`, `smartd`
(по желанию), `fstrim.timer`, `paccache.timer`, `reflector.timer` и таймер проверки
обновлений. Firewall включается отдельным вопросом — SSH-порт разрешается до старта
ufw, чтобы не потерять доступ.

## SSH

Ограничения лежат в `/etc/ssh/sshd_config.d/20-arch-setup.conf`:

```
PermitRootLogin prohibit-password
MaxAuthTries 4
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2
#PasswordAuthentication no
#KbdInteractiveAuthentication no
```

Парольный вход **не выключен** намеренно: сначала убедитесь, что вход по ключу
работает, и только потом включайте ограничения.

```bash
# на клиенте: скопировать ключ
ssh-copy-id пользователь@сервер
ssh пользователь@сервер            # проверить вход без пароля

# на сервере: выключить парольный вход
sudo sed -i 's/^#PasswordAuthentication no/PasswordAuthentication no/; s/^#KbdInteractiveAuthentication no/KbdInteractiveAuthentication no/' \
  /etc/ssh/sshd_config.d/20-arch-setup.conf
sudo sshd -t && sudo systemctl reload sshd
```

Другой порт:

```bash
sudo sed -i 's/^#Port 22/Port 2222/' /etc/ssh/sshd_config   # или отдельный файл в sshd_config.d
sudo sshd -t && sudo systemctl reload sshd
sudo ufw allow 2222/tcp && sudo ufw delete allow 22/tcp
```

`fail2ban` читает журнал через systemd и банит адрес на час после 5 неудач за 10 минут:

```bash
sudo fail2ban-client status sshd
sudo fail2ban-client set sshd unbanip 203.0.113.10
```

## RDP (xrdp)

Пакеты `xrdp` и `xorgxrdp` ставятся из AUR (группа `server-aur`, в серверном профиле
включена). Сессия описана в `/etc/xrdp/startwm.sh`: поднимается `dbus-run-session -- i3`
с `XDG_SESSION_TYPE=x11` и тем же оформлением, что и локальный вход.

```bash
sudo systemctl status xrdp-sesman xrdp
ss -ltnp | grep 3389
```

Подключение: Remmina (протокол RDP), Windows «Подключение к удалённому рабочему столу»
или любой RDP-клиент. Адрес — IP сервера, порт 3389, логин и пароль пользователя.

По умолчанию ufw разрешает 3389 только из приватных сетей
(`10/8`, `172.16/12`, `192.168/16`). Из интернета — только через туннель:

```bash
# на клиенте
ssh -L 3389:localhost:3389 пользователь@сервер
# затем подключайтесь RDP к localhost:3389
```

Если RDP-сессия чёрная или пустая:

```bash
journalctl -u xrdp -u xrdp-sesman -n 80
ls -la ~/.xorgxrdp.* 2>/dev/null
cat ~/.xsession-errors 2>/dev/null | tail -30
```

Частые причины: занят порт, не тот `startwm.sh`, нет прав на `/etc/xrdp/startwm.sh`
(должен быть исполняемым), конфликт с локально запущенной сессией того же пользователя.
Для цветовых профилей в RDP добавлено правило polkit
`/etc/polkit-1/rules.d/49-arch-setup-colord.rules` (разрешает `color-manager` группе `wheel`).

## VNC (x11vnc)

Делится любой X-экран: локальный, RDP или безголовый.

```bash
~/.config/bin/x11vnc-start.sh                 # текущий $DISPLAY, порт 5900
DISPLAY=:98 ~/.config/bin/x11vnc-start.sh     # безголовый экран
~/.config/bin/x11vnc-start.sh --stop          # остановить
```

VNC слушает только loopback. При первом запуске создаётся пароль `~/.vnc/passwd`. Подключение — Remmina (VNC) или
любой VNC-клиент. Наружу 5900 не открывайте; используйте SSH-туннель:

```bash
ssh -L 5900:localhost:5900 пользователь@сервер
```

## Безголовый рабочий стол `:98`

Отдельный Xvfb и i3, не зависящий от локального входа и RDP. Нужен для агентов,
автоматизации и VNC-доступа к «виртуальному монитору».

```bash
systemctl --user enable --now arch-setup-headless.service
export DISPLAY=:98
xdotool getdisplaygeometry      # 1920 1080
import -window root /tmp/headless.png
```

В этой сессии отключены блокировка экрана и таймеры бездействия
(`ARCH_SETUP_HEADLESS=1` в юните), иначе экран гас бы без человека.

Юниты:

- `arch-setup-xvfb.service` — Xvfb `:98`;
- `arch-setup-headless.service` — i3 в `dbus-run-session`.

## Обслуживание

| Что | Как |
|---|---|
| Проверка обновлений | `systemctl --user status arch-setup-update-check.timer`; уведомление на экране, журнал `journalctl --user -t arch-setup` |
| Обновление | `yay -Syu` |
| Кэш пакетов | `paccache.timer` (чистит старые версии) |
| Зеркала | `reflector.timer` |
| SSD | `fstrim.timer` |
| Журнал | ограничен 500 МБ (`/etc/systemd/journald.conf.d/50-arch-setup.conf`) |
| Диски | `smartctl -a /dev/nvme0n1`, при включённом `smartd` — журнал `journalctl -u smartd` |

## Резервные копии (restic)

```bash
mkdir -p ~/.config/arch-setup
cp ~/.config/arch-setup/backup.env.example ~/.config/arch-setup/backup.env
$EDITOR ~/.config/arch-setup/backup.env        # репозиторий, пароль, что копировать

printf '%s\n' 'пароль-репозитория' > ~/.config/arch-setup/backup.password
chmod 600 ~/.config/arch-setup/backup.password

~/.config/bin/backup.sh init                   # один раз
~/.config/bin/backup.sh backup                 # проверить вручную
systemctl --user enable --now arch-setup-backup.timer
```

Восстановление:

```bash
source ~/.config/arch-setup/backup.env
restic --repo "$BACKUP_REPOSITORY" --password-file "$BACKUP_PASSWORD_FILE" snapshots
restic ... restore latest --target /tmp/restore
restic ... mount /mnt/restic                   # посмотреть файлы
```

Репозиторий может быть каталогом, `sftp:user@host:/path` или S3-совместимым хранилищем —
см. документацию restic. Пароль и пути в репозиторий не попадают: `backup.env`
и `backup.password` исключены через `.gitignore`.

## ИБП (NUT)

Пакет `nut` устанавливается, но конфигурация зависит от модели ИБП. Минимально:

```bash
sudoedit /etc/nut/ups.conf      # [ups] driver=usbhid-ups port=auto
sudoedit /etc/nut/upsmon.conf   # MONITOR ups@localhost 1 monuser пароль primary
sudoedit /etc/nut/nut.conf      # MODE=standalone
sudo systemctl enable --now nut-driver-enumerator nut-server nut-monitor
upsc ups
```

При пропадании питания `upsmon` корректно выключит машину. Не запускайте сервисы NUT,
пока конфиги не заполнены, — они не стартуют без оборудования.

## Чек-лист безопасности

- [ ] Вход по SSH-ключу проверен, парольный вход выключен.
- [ ] `fail2ban` активен: `sudo fail2ban-client status sshd`.
- [ ] `ufw` включён: `sudo ufw status verbose`; 3389 доступен только из локальной сети.
- [ ] RDP наружу не опубликован; для внешнего доступа — SSH-туннель или VPN.
- [ ] Пароль пользователя надёжный, `sudo` требует пароль.
- [ ] Резервные копии настроены и проверено восстановление.
- [ ] Обновления ставятся регулярно; таймер проверки включён.
- [ ] Личные ключи и `.env` не попали в репозиторий.
