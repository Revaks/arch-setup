#!/bin/bash
#
# Запуск picom с перезапуском после падения.
# Пять неудач подряд — останавливается, чтобы не кружиться после выхода из сессии.
#

config="$HOME/.config/picom/picom.conf"
log="$HOME/.cache/picom.log"
mkdir -p "$HOME/.cache"

# xorgxrdp needs software compositing for ARGB panels. Keep blur and shadows disabled.
if [ -n "${XRDP_SESSION:-}" ]; then
    exec picom --config /dev/null --backend xrender >>"$HOME/.cache/picom-rdp.log" 2>&1
fi

fails=0
backend=""
while true; do
    started=$(date +%s)
    # $backend — пусто или «--backend xrender»: word split намеренный
    # shellcheck disable=SC2086
    picom --config "$config" $backend >>"$log" 2>&1
    code=$?
    # Упал сразу после старта — скорее всего, в этой сессии нет GLX (xrdp, драйвер без 3D).
    # Один раз пробуем программный backend xrender: без блюра, но с прозрачностью и скруглениями.
    if [ -z "$backend" ] && [ "$code" -gt 0 ] && [ "$code" -le 128 ] && [ $(($(date +%s) - started)) -lt 3 ]; then
        echo "picom failed with the glx backend, retrying with xrender" >>"$log"
        backend="--backend xrender"
        continue
    fi
    # Завершение по сигналу (выход из сессии) — не перезапускать
    if [ "$code" -eq 0 ] || [ "$code" -gt 128 ]; then
        exit "$code"
    fi
    fails=$((fails + 1))
    if [ "$fails" -ge 5 ]; then
        exit "$code"
    fi
    sleep "$fails"
done
