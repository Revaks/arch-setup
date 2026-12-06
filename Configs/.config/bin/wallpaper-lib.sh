#!/bin/bash
#
# Работа с обоями в обеих сессиях: Wayland — awww (с плавным переходом), X11 — feh.
# Используется скриптами change-wall.sh, restore-wall.sh и wall-selector.sh.
# Текущие обои запоминаются в ~/.cache/current_wallpaper, чтобы их можно было
# восстановить в любой сессии и заново собрать фон для экрана блокировки.
#

DOT_WALLPAPER_STATE="$HOME/.cache/current_wallpaper"

# wallpaper_set <изображение> [позиция перехода] — установить обои, обновить палитру и фон блокировки
wallpaper_set() {
    local image="$1"
    local transition_pos="${2:-0.50,0.50}"

    mkdir -p "$HOME/.cache"
    printf '%s\n' "$image" >"$DOT_WALLPAPER_STATE"

    if [[ "${XDG_SESSION_TYPE:-}" == "wayland" ]] && command -v awww >/dev/null; then
        awww img -t grow \
            --transition-pos "$transition_pos" \
            --transition-duration 1.8 \
            --transition-step 255 \
            --transition-fps 60 \
            "$image"
    elif command -v feh >/dev/null; then
        feh --no-fehbg --bg-fill "$image"
    fi

    # Цветовая палитра для всех приложений и фон экрана блокировки
    matugen image "$image" -t scheme-neutral --prefer value
    cp "$image" "$HOME/.cache/lock_background"
}

# Напечатать путь к текущим обоям
wallpaper_current() {
    if [[ -r "$DOT_WALLPAPER_STATE" ]]; then
        cat "$DOT_WALLPAPER_STATE"
    elif command -v awww >/dev/null; then
        awww query -a 2>/dev/null | grep -oP 'image:\s*\K.*' | head -1
    fi
}

# Показать текущие обои на рабочем столе
wallpaper_show() {
    local image
    image="$(wallpaper_current)"
    [[ -n "$image" && -r "$image" ]] || return 1

    if [[ "${XDG_SESSION_TYPE:-}" == "wayland" ]] && command -v awww >/dev/null; then
        awww restore
    elif command -v feh >/dev/null; then
        feh --no-fehbg --bg-fill "$image"
    fi
}

# Пересобрать палитру matugen по текущим обоям
wallpaper_palette() {
    local image
    image="$(wallpaper_current)"
    [[ -n "$image" && -r "$image" ]] || return 1
    matugen image "$image" -t scheme-neutral --prefer value
}
