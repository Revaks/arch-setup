<p align="center">
  <img src="docs/brand/banner.png" alt="arch-setup — Arch Linux · Hyprland + i3 · desktop & home server" width="100%">
</p>

<h3 align="center">An Arch Linux desktop and home server: two sessions, one design</h3>

<p align="center">
  <code>Hyprland (Wayland)</code> · <code>i3 (X11)</code> · <code>polybar</code> · <code>dunst</code> · <code>matugen</code> · <code>picom</code>
</p>

<p align="center">
  <b>English</b> · <a href="README.md">Русский</a>
</p>

---

**arch-setup** installs and configures an Arch Linux machine as a complete workstation:
two sessions to choose from (Hyprland on Wayland and i3 on X11) with the same look —
bar, notifications, lock screen, wallpaper-derived palette — plus a server profile
with SSH, RDP/VNC, firewall, backups and maintenance.

The project grew out of [retrilzzy/dotfiles](https://github.com/retrilzzy/dotfiles):
the design, colour scheme and config layout come from there, but this is an independent
project — it adds a full X11 session, a profiled installer, server tooling and docs.

## Features

- **Two sessions, one design.** Hyprland (Wayland) and i3 (X11) with the same gaps,
  rounding, translucency and palette. Both appear in GDM.
- **Palette from the wallpaper.** `matugen` generates the scheme and feeds templates for
  Hyprland/i3, waybar/polybar, kitty, GTK, Qt, dunst/swaync, wlogout, cava, vicinae,
  Xresources. Change the wallpaper — the whole theme follows.
- **Smooth windows.** picom fades windows in and out without scaling or desktop
strips around popups.
- **hyprlock-like lock screen.** The X11 locker shows a real password field,
suspend/power/reboot buttons, battery and a blurred wallpaper (GTK + PAM,
i3lock as fallback).
- **One bar.** A rounded floating pill with workspaces, window title, CPU, memory,
  clock/date, Wi-Fi (SSID and signal, with a toggle), network speed, Bluetooth,
  keyboard layout, volume, microphone, brightness, ASUS power profile, battery and
  a power menu.
- **X11 for tools and agents.** `xdotool`, `wmctrl`, `import`/`maim`, `xclip` work in the
  X11 session. A server can run a headless desktop on `:98` for automation.
- **Server profile.** SSH with limits and fail2ban, RDP (xrdp) running the i3 session,
  VNC (x11vnc), ufw, zram, restic backups, update checks, disk/journal maintenance, NUT
  support for UPS.
- **DevOps tooling.** Docker, Podman, Kubernetes (kubectl, helm, k9s, kind),
  Terraform/OpenTofu, Ansible, sops/age, trivy, networking and diagnostics — in both
  profiles.
- **Repeatable install.** Idempotent `Scripts/install.sh`, `--dry-run`, config backups in
  `~/.config-backups/<date>`, and `Scripts/restore.sh`.

## Screenshots

<p align="center">
  <a href="docs/screenshots/desktop-wayland.png"><img src="docs/screenshots/desktop-wayland.png" alt="Hyprland desktop with the updated Waybar" width="100%"></a>
  <br>
  <sub><b>Hyprland (Wayland)</b> · Work mode, Matugen wallpaper-based palette</sub>
</p>

<p align="center">
  <a href="docs/screenshots/control-center-wayland.png"><img src="docs/screenshots/control-center-wayland.png" alt="arch-setup control center" width="100%"></a>
  <br>
  <sub><b>Control center (Super+I)</b> · quick tiles, volume, brightness, media controls, theme and accent</sub>
</p>

<p align="center">
  <a href="docs/screenshots/lock-screen.png"><img src="docs/screenshots/lock-screen.png" alt="i3 lock screen with the Arch Linux logo" width="100%"></a>
  <br>
  <sub><b>Lock screen (i3/X11)</b> · Arch Linux logo, clock and adaptive wallpaper blur</sub>
</p>

> The desktop and control center were captured in a running Wayland session;
> the lock screen was captured in an isolated X11 session. Resolution is 1920×1080.
> Network and user names are demonstration values. Additional X11 examples are
> available in [`docs/screenshots/`](docs/screenshots/) and can be generated with
> [`Scripts/screenshots.sh`](Scripts/screenshots.sh).

## Install

Requirements: a fresh Arch Linux (x86_64), network, a normal user with `sudo`,
about 6–8 GB of free space.

```bash
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh | bash
```

Unattended:

```bash
# workstation
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile desktop --yes

# home server
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile server --yes

# dry run: print actions, change nothing
curl -fsSL https://raw.githubusercontent.com/Revaks/arch-setup/main/install.sh \
  | bash -s -- --profile desktop --yes --dry-run
```

| Flag | Meaning |
|---|---|
| `--profile desktop\|server\|server-core` | workstation, full server, or server without graphical packages |
| `--yes` | no questions (`desktop` by default) |
| `--dry-run` | show commands only |
| `--only` / `--skip` | run/skip steps: `deps,pacman,yay,packages,system,configs,services,shell,theme,boot-splash` |
| `--with devops,dev,ai,devops-aur,remote-x11,xrdp,boot-splash` | optional package groups |
| `--enable-ssh` | start SSH on desktop |
| `--enable-docker` | start Docker and grant socket access (requires devops) |
| `--enable-rdp` | start xrdp if selected |
| `--enable-headless` | start the headless X11 session |
| `--replace-configs` | back up and replace conflicting managed files |
| `--extra-wallpapers` | download extra wallpapers |
| `--skip-group name` | exclude a group |

DevOps tools are optional on a new desktop installation. Use `--profile server-core`
for a server without a graphical package set and `--with remote-x11` to add i3 and RDP
packages. Explicit access flags select which services to activate. Existing packages and
services are retained. The bootstrap dry run prints the download plan if sources are absent.

After a desktop reboot GDM offers **“i3 — arch-setup (X11)”** next to **Hyprland**.

### Early boot splash

On Arch Linux with a standard GRUB + mkinitcpio setup, enable Plymouth with
the official Arch logo on a graphite background.

```bash
Scripts/boot-splash.sh --dry-run
Scripts/boot-splash.sh --enable
Scripts/boot-splash.sh --disable
```

Alternatively select `--with boot-splash` during installation. GRUB and
mkinitcpio drop-ins preserve existing parameters; the installer saves boot files
before rebuilding and rolls them back on failure. See [boot splash](docs/boot-splash.md).

### What gets installed

| Group | Profile | Contents |
|---|---|---|
| `core` | both | Arch base, NetworkManager, SSH, admin tools, man pages, CLI utilities |
| `desktop` | desktop | Hyprland + UWSM, waybar, swaync, hyprlock/hypridle |
| `desktop-common` | graphical profiles | Kitty, Matugen, Rofi, GTK, fonts, device controls |
| `x11` | desktop, server, remote-x11 | i3, picom, polybar, dunst, rofi, feh, maim/slop, clipmenu, i3lock, xsettingsd |
| `apps` | desktop | Firefox, KeePassXC, LibreOffice, Calibre, tesseract, Remmina, Steam |
| `boot-splash` | optional | Plymouth |
| `devops` | server, optional | Docker, Podman, kubectl/helm/k9s, Terraform/OpenTofu, Ansible, sops, trivy, network tools |
| `dev` | optional | Go, Rust, Qt Creator, virtualization, ISO tooling |
| `ai` | optional | llama.cpp, whisper.cpp |
| `remote-x11` | server, optional | x11vnc |
| `server` | server, server-core | sshfs, mosh, fail2ban, ufw, zram, chrony, restic, NUT |
| `server-aur` | server | xrdp + xorgxrdp |
| `hardware-*` | both | CPU microcode, NVIDIA driver, ASUS utilities — detected automatically |

Package lists live in [`Scripts/packages/`](Scripts/packages). Validate names with
`Scripts/check-packages.sh`.

## Sessions

| | Hyprland (Wayland) | i3 (X11) |
|---|---|---|
| Window manager | Hyprland + UWSM | i3 4.25 |
| Bar | waybar | polybar |
| Compositor | built in | picom |
| Notifications | swaync | dunst |
| Launcher | vicinae | vicinae (also works on X11) |
| Lock screen | hyprlock | i3lock-color |
| Power menu | wlogout | rofi |
| Autostart | `hyprland/autostart.lua` | `~/.config/i3/config` (`exec` lines) |
| Idle | hypridle | xidlehook |
| Agent control | `hyprctl` (Lua API) | `xdotool`, `wmctrl`, `xclip` |

The bar has Work and Monitoring modes. Super+I opens the same quick settings
panel in both sessions, with quick tiles, volume and brightness sliders, media controls, theme and accent selection, and a Rofi fallback. Click the clock for a calendar or the bell for notifications. Media keys display a shared animated volume, microphone or brightness OSD. Automatic appearance selects light mode from 08:00 to 19:00 local time. Preferences are stored in `~/.config/arch-setup/theme.json`.
The mode is stored in `~/.config/arch-setup/panel-mode`. Narrow displays show fewer secondary
indicators. The initial wallpaper is the project's own wallpaper.

Both sessions share the scripts in `~/.config/bin` (wallpaper and palette, volume,
screen recording, screenshots, bar toggle, lock). Switch sessions from GDM: click the
gear icon next to your user and pick a session.

Keyboard layouts are `us,ru`, switched with **Alt+Shift** in both sessions.
Letter shortcuts on X11 use key codes (`bindcode`), so they work in either layout.
New windows split along their longer side, like Hyprland's dwindle layout.

Configuration updates are per-file. Run `Scripts/install.sh --profile desktop --yes --only configs --dry-run`
to preview. Local additions and secrets are preserved; conflicts are skipped unless
`--replace-configs` is requested. Restore uses the backup manifest and preserves files modified
after installation. Legacy backups without a manifest restore missing files and report conflicts.

## Key bindings

`Super` is the Windows key. This is the common set; the full lists are in
[`Configs/.config/i3/config`](Configs/.config/i3/config) and
[`Configs/.config/hypr/hyprland/keybindings.lua`](Configs/.config/hypr/hyprland/keybindings.lua).

| Keys | Action |
|---|---|
| `Super+W` / `Super+Shift+W` | terminal / floating terminal |
| `Super+E` / `C` / `B` / `K` | files / editor / browser / password manager |
| `Super+R` / `V` / `Shift+E` | launcher / clipboard history / emoji search |
| `Super+Shift+Q` | close window |
| `Super+F` / `S` / `A` | float / pin / maximize |
| `F11`, `Super+Alt+F` | fullscreen |
| `Super+arrows` | focus |
| `Super+Ctrl+arrows` | resize |
| `Super+Shift+arrows` | move window |
| `Super+D` / `Super+Shift+A` | toggle split / split direction |
| `Super+1…0`, `Super+Shift+1…0` | switch / move window and follow to workspace |
| `Super+Tab`, `Super+Shift+Tab` | scratchpad / move to scratchpad |
| `Super+L` | lock |
| `Super+P` | power menu |
| `Super+Shift+Escape` | log out |
| `Super+Alt+S` / `Super+Alt+D` | suspend / screen off |
| `Super+Escape` | toggle bar |
| `Super+Alt+P` / `Super+Shift+P` | next wallpaper / wallpaper picker |
| `Super+M` / `Super+Shift+R` | microphone / screen recording |
| `Super+I` | quick settings and bar mode |
| `Print`, `Shift+Print`, `Super+Shift+S`, `Super+Print` | region / full / annotate / upload screenshot (files also copied to the clipboard) |
| `Super+Z`, `Super+Shift+Z` | zoom / reset zoom |
| `Alt+Tab` | window switcher (alttab on X11) |

X11 differences: `Super+N` opens dunst history (swaync panel on Wayland); the power
menu is a rofi card instead of wlogout; zoom is `magnus`; the `Super+H`
no-screen-share toggle does not exist on X11.

## Where things live

```
~/.config/hypr/          Hyprland (Lua config, hypridle, hyprlock)
~/.config/i3/config      X11 session
~/.config/picom/         X11 compositor
~/.config/polybar/       bar (config.ini + generated colors.ini)
~/.config/dunst/         X11 notifications (generated from a matugen template)
~/.config/rofi/          power menu and other menus
~/.config/waybar/, swaync/, wlogout/, kitty/, vicinae/
~/.config/matugen/       config.toml + templates
~/.config/bin/           session scripts
~/.config/xsettingsd/    GTK theme and font for X11 (Xft/DPI is always 96)
~/.config/systemd/user/  arch-setup-*.service / *.timer
~/.Xresources(.d/)       cursor, DPI, i3 colours
~/.config-backups/       config backups made by the installer
```

System files installed: `/usr/share/xsessions/arch-setup-i3.desktop`,
`/etc/X11/xinit/xinitrc.d/80-arch-setup-x11.sh` (GTK text scale and Qt theme),
`/etc/X11/xorg.conf.d/41-arch-setup-touchpad.conf`,
`/etc/ssh/sshd_config.d/20-arch-setup.conf`, `/etc/fail2ban/jail.d/sshd.local`,
`/etc/systemd/journald.conf.d/50-arch-setup.conf`,
`/etc/systemd/zram-generator.conf`, `/etc/xrdp/startwm.sh`,
`/etc/polkit-1/rules.d/49-arch-setup-colord.rules`.

## Customization

- **Wallpaper and palette:** `~/.config/bin/change-wall.sh ~/Pictures/Wallpapers`.
  `matugen` regenerates every template listed in `~/.config/matugen/config.toml`;
  add your own with a new `[templates.name]` section.
- **Bar:** polybar `[bar/main]` module lists in `~/.config/polybar/config.ini`;
  waybar `config.jsonc` + `styles.css`. On X11, clicking the Wi-Fi label opens a menu
  (toggle radio, pick a network); right click toggles the radio directly.
- **Key bindings:** edit `~/.config/i3/config` (`i3-msg reload`) or
  `~/.config/hypr/hyprland/keybindings.lua` (`hyprctl reload`).
- **GTK/Qt and scale:** `nwg-look` for GTK; on X11 run
  `~/.config/bin/xsettings-sync.sh` afterwards (it updates the font and cursor size
  in `xsettingsd` — without it GTK apps look light and smaller).
  Text scale comes from `gsettings … text-scaling-factor` (1.2 in this project):
  `80-arch-setup-x11.sh` exports it as `GDK_DPI_SCALE` at login. Do not send scale
  through `Xft/DPI`: Chromium and Electron read it as a UI-wide zoom and become 20%
  larger.
- **Apply repo changes:** `Scripts/install.sh --only configs` (backs up the old files).

## Home server

The `server` profile targets a headless machine: the i3 desktop is reachable remotely,
plus maintenance and hardening. Details: [`docs/server.md`](docs/server.md).

| Access | How | Port |
|---|---|---|
| SSH | `ssh user@host` | 22 |
| RDP | any RDP client (Remmina, Windows) — i3 session | 3389, LAN only |
| VNC | `~/.config/bin/x11vnc-start.sh` and an SSH tunnel | 5900, localhost |
| Headless | `systemctl --user enable --now arch-setup-headless.service` | `DISPLAY=:98` |

Enable RDP explicitly with `--enable-rdp`. VNC listens on loopback; tunnel with
`ssh -L 5900:localhost:5900 user@server`.

Do not expose RDP to the internet: use an SSH tunnel
(`ssh -L 3389:localhost:3389 user@host`) or your own VPN. VPNs are intentionally not
bundled.

On lock the layout is forced to US (i3lock does not switch groups) and restored
after unlock; `/etc/pam.d/i3lock` intentionally omits `pam_faillock` so a mistyped
password cannot lock the whole account.

Included: sshd limits, fail2ban, ufw (SSH allowed; RDP only from private ranges), zram,
chrony, smartd (optional), fstrim/paccache/reflector timers, update-check timer,
restic backups (`~/.config/arch-setup/backup.env`), NUT package for UPS.

## Agents

The X11 session is the one to automate: `xdotool`, `wmctrl`, `xclip`, `import`/`maim`
work there. On Hyprland `xdotool` only sees XWayland windows. Use the X11 session or
the headless desktop:

```bash
systemctl --user start arch-setup-headless.service
export DISPLAY=:98
xdotool search --name . | head
xdotool search --name kitty windowactivate --sync
xdotool type --delay 20 'echo hello'
xdotool key Return
```

See [`AGENTS.md`](AGENTS.md) for recipes and safety rules (in Russian).

## Maintenance

```bash
yay -Syu                        # update repos + AUR
checkupdates                    # check only
journalctl --user -t arch-setup # update-check messages
systemctl --user list-timers
cd ~/arch-setup && Scripts/restore.sh   # restore configs from a backup
```

## Repository layout

```
install.sh              bootstrap: clone repo and run the installer
Scripts/install.sh      installer: profiles, packages, system files, services
Scripts/restore.sh      restore configs from a backup
Scripts/check-packages.sh
Scripts/screenshots.sh
Scripts/packages/       package lists by group
Configs/.config/        desktop configs and scripts
Configs/etc/, usr/      system files
docs/brand/             logo, banner, palette
docs/screenshots/       README images
docs/wallpapers/        project wallpaper
docs/server.md          server details
AGENTS.md               agent/automation guide
```

## Credits and license

Design and a large part of the configuration come from
[**retrilzzy/dotfiles**](https://github.com/retrilzzy/dotfiles) — thanks to the author
for the look, matugen templates and config structure.

Built with [Hyprland](https://hyprland.org), [i3](https://i3wm.org),
[polybar](https://polybar.github.io), [picom](https://github.com/yshui/picom),
[dunst](https://dunst-project.org), [rofi](https://github.com/davatorium/rofi),
[matugen](https://github.com/InioX/matugen), [kitty](https://sw.kovidgoyal.net/kitty),
[waybar](https://github.com/Alexays/Waybar), [swaync](https://github.com/ErikReider/SwayNotificationCenter),
[vicinae](https://github.com/vicinae/vicinae), plus
[JetBrains Mono Nerd Font](https://www.nerdfonts.com) and
[Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme).

Code and configuration in this repository are MIT licensed (see [LICENSE](LICENSE)).
Files inherited from the prototype retain retrilzzy's authorship; the original
repository declares no license file.
