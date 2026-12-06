#!/bin/bash
#
# Настройки GTK для X11: базовый конфиг xsettingsd выгружает nwg-look, а шрифт, размер
# курсора и масштаб текста (text-scaling-factor) он не выгружает — дописываем из gsettings
# и перезагружаем xsettingsd. Без этого GTK4-приложения стартуют со светлой Adwaita и
# с текстом на 17% мельче, чем в Wayland-сессии.
#
# Вызывается при старте X11-сессии и после смены темы в nwg-look (кнопка Apply).
#
conf="${XDG_CONFIG_HOME:-$HOME/.config}/xsettingsd/xsettingsd.conf"
[ -n "${DISPLAY:-}" ] || { echo "xsettings-sync: это для X11-сессии (DISPLAY не задан)" >&2; exit 1; }
command -v xsettingsd >/dev/null || exit 0

if [ ! -s "$conf" ] && command -v nwg-look >/dev/null; then
    nwg-look -x >/dev/null 2>&1 # gtk-3.0/settings.ini, gtkrc-2.0, xsettingsd.conf
fi
[ -s "$conf" ] || exit 0

scheme=org.gnome.desktop.interface
extra=$(
    font=$(gsettings get $scheme font-name 2>/dev/null | tr -d "'")
    size=$(gsettings get $scheme cursor-size 2>/dev/null)
    dpi=$(gsettings get $scheme text-scaling-factor 2>/dev/null | awk '{ printf "%d", $1 * 96 * 1024 }')
    [ -n "$font" ] && echo "Net/FontName \"$font\""
    [[ $size == [0-9]* ]] && echo "Gtk/CursorThemeSize $size"
    [[ $dpi == [0-9]* ]] && [ "$dpi" -gt 0 ] && echo "Xft/DPI $dpi"
    true
)
{
    grep -vE '^(Net/FontName|Gtk/CursorThemeSize|Xft/DPI) ' "$conf"
    [ -n "$extra" ] && echo "$extra"
    true
} >"$conf.tmp" && mv "$conf.tmp" "$conf"

# xsettingsd перечитывает конфиг по SIGHUP; если он не запущен — запускаем
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
if [ -n "$(pids_on_display xsettingsd)" ]; then
    pkill -HUP -x xsettingsd
else
    xsettingsd >/dev/null 2>&1 &
fi
