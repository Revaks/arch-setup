#!/bin/bash
# Reload only applications of the current session.
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
mode="$(jq -r '.effective // "dark"' "$HOME/.cache/arch-setup-theme.json" 2>/dev/null || echo dark)"
if [ "$mode" = light ]; then
    gtk=adw-gtk3; icons=Papirus; scheme=prefer-light
else
    gtk=adw-gtk3-dark; icons=Papirus-Dark; scheme=prefer-dark
fi
if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface color-scheme "$scheme" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface icon-theme "$icons" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface font-name 'Inter 12' 2>/dev/null || true
fi
if is_x11; then
    for pid in $(pids_on_display xsettingsd); do kill -HUP "$pid" 2>/dev/null || true; done
    "$HOME/.config/bin/apply-xresources.sh"
    for pid in $(pids_on_display polybar); do polybar-msg -p "$pid" cmd restart 2>/dev/null; done
    "$HOME/.config/bin/reload-dunst.sh" || echo "Не удалось обновить Dunst" >&2
else
    hyprctl reload 2>/dev/null || true
    swaync-client --reload-css 2>/dev/null || true
fi
for pid in $(pids_in_session kitty); do kill -USR1 "$pid" 2>/dev/null; done
for pid in $(pids_in_session cava); do kill -USR1 "$pid" 2>/dev/null; done
command -v vicinae >/dev/null && vicinae theme set matugen 2>/dev/null
exit 0
