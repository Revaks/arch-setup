#!/bin/bash
#
# Настройка X11-сессии при старте i3.
# Аналог блока AUTOSTART в hyprland/autostart.lua: окружение, раскладка, буфер обмена,
# блокировка экрана и действия при бездействии.
#

export PATH="$HOME/.config/bin:$PATH"
bin="$HOME/.config/bin"
source "$bin/session-lib.sh"

# Ресурсы X: тема курсора и цвета для i3 (их генерирует matugen)
[ -r "$HOME/.Xresources" ] && xrdb -merge "$HOME/.Xresources"

# Окружение для пользовательских служб systemd и D-Bus
systemctl --user import-environment DISPLAY XAUTHORITY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE
dbus-update-activation-environment --systemd DISPLAY XAUTHORITY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP

# Тема, значки, курсор и шрифты GTK. В Wayland их приложения читают из gsettings,
# а в X11 — у менеджера XSETTINGS; логика — в xsettings-sync.sh (она же нужна после
# смены темы в nwg-look).
if command -v nwg-look >/dev/null; then
    nwg-look -a >/dev/null 2>&1 # те же gsettings, что применяет автозапуск Hyprland
fi
"$bin/xsettings-sync.sh"

# Раскладка us,ru с переключением по Alt+Shift (input.kb_layout в Hyprland)
setxkbmap -layout us,ru -variant , -option grp:alt_shift_toggle
numlockx on

# Буфер обмена с историей (замена wl-clip-persist)
if [ -z "$(pids_on_display clipmenud)" ]; then clipmenud & fi

# Блокировка экрана и действия при бездействии не нужны в «безголовой» сессии
# (Xvfb без человека): там некому двигать мышью, и таймеры тут же погасили бы
# экран или заблокировали бы другой сеанс этого пользователя.
if [ "${ARCH_SETUP_HEADLESS:-}" != "1" ]; then
    # Блокировка экрана: по команде loginctl lock-session и перед уходом в сон
    if [ -z "$(pids_on_display xss-lock)" ]; then
        # --session обязателен: без него xss-lock не находит сессию (NoSessionForPID)
        # и не получает сигнал Lock, поэтому Win+L ничего не делал.
        xss_args=(--ignore-xss --transfer-sleep-lock)
        [ -n "${XDG_SESSION_ID:-}" ] && xss_args+=(--session="$XDG_SESSION_ID")
        xss-lock "${xss_args[@]}" -- "$bin/lock.sh" &
    fi

    # Действия при бездействии — таймауты из hypridle.conf.
    # Каждое действие пропускается, пока бездействие запрещено (idle-guard.sh);
    # у настольных машин без батареи таймер засыпания не запускается.
    if [ -z "$(pids_on_display xidlehook)" ]; then
        timers=(
            --timer 600 "$bin/idle-guard.sh brightnessctl -s set 20%" "brightnessctl -r"
            --timer 180 "$bin/idle-guard.sh notify-send -t 3000 Hypridle 'You are idle!'" "brightnessctl -r"
            --timer 120 "$bin/idle-guard.sh loginctl lock-session" ""
            --timer 60 "$bin/idle-guard.sh xset dpms force off" "xset dpms force on"
        )
        if compgen -G "/sys/class/power_supply/BAT*" >/dev/null; then
            timers+=(--timer 120 "$bin/idle-guard.sh systemctl suspend" "")
        fi
        xidlehook --detect-sleep "${timers[@]}" &
    fi
fi
