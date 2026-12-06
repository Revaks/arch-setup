#!/bin/bash
#
# Настройки GTK для X11: базовый конфиг xsettingsd выгружает nwg-look, а шрифт и
# размер курсора он не выгружает — дописываем из gsettings и перезагружаем xsettingsd.
# Без этого GTK-приложения стартуют со светлой Adwaita и шрифтом по умолчанию.
#
# Масштаб текста (text-scaling-factor) сюда не пишем: Xft/DPI всегда 96. Chromium
# и Electron читают Xft/DPI как масштаб всего интерфейса, а не только текста.
# Масштаб текста GTK3 и Firefox в X11 задаёт GDK_DPI_SCALE — его при входе
# выставляет /etc/X11/xinit/xinitrc.d/80-arch-setup-x11.sh.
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
    dpi=$((96 * 1024)) # всегда 96 — см. вверху
    [ -n "$font" ] && echo "Net/FontName \"$font\""
    [[ $size == [0-9]* ]] && echo "Gtk/CursorThemeSize $size"
    echo "Xft/DPI $dpi"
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
