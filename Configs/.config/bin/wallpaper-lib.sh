#!/bin/bash
# Общая тема, фон рабочего стола и блокировки.
DOT_WALLPAPER_STATE="$HOME/.cache/current_wallpaper"
wallpaper_set() {
    python3 "$(dirname "${BASH_SOURCE[0]}")/theme-apply.py" "$1" "${2:-0.50,0.50}"
}
wallpaper_current() {
    if [[ -r "$DOT_WALLPAPER_STATE" ]]; then
        cat "$DOT_WALLPAPER_STATE"
    fi
}
wallpaper_show() {
    local image
    image="$(wallpaper_current)"
    [[ -n "$image" && -r "$image" ]] || return 1
    if [[ "${XDG_SESSION_TYPE:-}" == wayland || -n "${WAYLAND_DISPLAY:-}" ]]; then
        awww img "$image"
    else
        feh --no-fehbg --bg-fill "$image"
    fi
}
wallpaper_palette() {
    local image
    image="$(wallpaper_current)"
    [[ -n "$image" && -r "$image" ]] || return 1
    wallpaper_set "$image"
}
