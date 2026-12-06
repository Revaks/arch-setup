#!/bin/sh
# arch-setup — сессия xrdp: рабочий стол i3 с оформлением проекта.
# Стандартный startwm.sh подменён, чтобы удалённая сессия запускалась так же,
# как локальная X11-сессия из /usr/share/xsessions/arch-setup-i3.desktop.
[ -r /etc/profile ] && . /etc/profile
[ -r "$HOME/.profile" ] && . "$HOME/.profile"

export XDG_SESSION_TYPE=x11
export XDG_CURRENT_DESKTOP=i3
export XDG_SESSION_DESKTOP=i3
export QT_FONT_DPI=96

# То же окружение, что у локальной сессии: масштаб текста GTK (GDK_DPI_SCALE) и тема Qt
if [ -r /etc/X11/xinit/xinitrc.d/80-arch-setup-x11.sh ]; then
    DESKTOP_SESSION=arch-setup-i3 . /etc/X11/xinit/xinitrc.d/80-arch-setup-x11.sh
fi

exec dbus-run-session -- i3
