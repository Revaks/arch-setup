#!/bin/sh
# arch-setup: окружение X11-сессии i3. Менеджер входа (GDM, SDDM, startx) выполняет
# этот файл перед запуском сессии из /usr/share/xsessions/arch-setup-i3.desktop,
# поэтому переменные достаются всем приложениям сессии. Для остальных сессий
# файл ничего не делает.
#
# Масштаб текста GTK — как text-scaling-factor в Wayland-сессии. В X11 его нельзя
# передавать через Xft/DPI: Chromium и Electron читают то же значение как масштаб
# всего интерфейса (ZCode, VS Code и подобные стали бы крупнее). GDK_DPI_SCALE
# видят только GTK3 и Firefox; GTK4 его игнорирует и остаётся с текстом 100%.
# Сам Xft/DPI держится на 96 — см. ~/.config/bin/xsettings-sync.sh.
[ "${DESKTOP_SESSION:-${XDG_SESSION_DESKTOP:-}}" = "arch-setup-i3" ] || return 0 2>/dev/null || exit 0

if command -v gsettings >/dev/null 2>&1; then
    scale="$(gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null |
        awk '$1 + 0 > 0 { printf "%g", $1 + 0 }')"
    [ -n "$scale" ] && export GDK_DPI_SCALE="$scale"
fi

# Тема Qt — qt6ct, как в Wayland-сессии (hyprland/general.lua), если она установлена
if [ -e /usr/lib/qt6/plugins/platformthemes/libqt6ct.so ]; then
    export QT_QPA_PLATFORMTHEME=qt6ct
fi
