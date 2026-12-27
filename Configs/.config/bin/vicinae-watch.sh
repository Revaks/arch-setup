#!/bin/bash
#
# Держит сервер vicinae запущенным: если он падает, панель запуска и история
# буфера обмена перестают открываться (Win+R, Win+V, Win+Shift+E).
# Повторяет запуск с небольшой паузой, как picom-watch.sh для композитора.
#
set -uo pipefail
command -v vicinae >/dev/null || exit 0

log="${XDG_CACHE_HOME:-$HOME/.cache}/vicinae-server.log"
mkdir -p "$(dirname "$log")"

# Один наблюдатель на экран
lock="${XDG_RUNTIME_DIR:-/tmp}/arch-setup-vicinae-${DISPLAY//[^a-zA-Z0-9]/_}.pid"
if [ -r "$lock" ]; then
    other="$(cat "$lock" 2>/dev/null)"
    if [ -n "$other" ] && [ "$other" != "$$" ] && kill -0 "$other" 2>/dev/null; then
        exit 0
    fi
fi
printf '%s\n' "$$" >"$lock" 2>/dev/null || true
trap 'rm -f "$lock"' EXIT

fails=0
while :; do
    vicinae server >>"$log" 2>&1
    code=$?
    # Штатное завершение — выходим. Падение (в том числе по сигналу, код >128)
    # перезапускаем: при выходе из сессии наблюдатель получает TERM сам.
    if [ "$code" -eq 0 ]; then
        exit 0
    fi
    fails=$((fails + 1))
    if [ "$fails" -ge 5 ]; then
        echo "$(date '+%F %T') vicinae: пять падений подряд, сдаюсь" >>"$log"
        exit "$code"
    fi
    echo "$(date '+%F %T') vicinae: завершился с кодом $code, перезапуск" >>"$log"
    sleep "$fails"
done
