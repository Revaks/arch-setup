#!/bin/bash
#
# Модуль панели: скорость сети и состояние интерфейса.
# internal/network в polybar не обрабатывает клики, поэтому модуль свой.
#
set -uo pipefail

iface="$(ip route show default 2>/dev/null | awk '{for (i = 1; i < NF; i++) if ($i == "dev") {print $(i + 1); exit}}')"
if [ -z "$iface" ] || [ ! -d "/sys/class/net/$iface" ]; then
    echo "󰖪"
    exit 0
fi
if [ "$(cat "/sys/class/net/$iface/operstate" 2>/dev/null)" != "up" ]; then
    echo "󰖪"
    exit 0
fi

rx=$(cat "/sys/class/net/$iface/statistics/rx_bytes" 2>/dev/null || echo 0)
tx=$(cat "/sys/class/net/$iface/statistics/tx_bytes" 2>/dev/null || echo 0)
now=$(date +%s%N)
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
cache="$(session_state_dir)/net-$iface"
exec 9>"$cache.lock"
flock 9

speed=0
if [ -r "$cache" ]; then
    read -r last_now last_rx last_tx <"$cache" 2>/dev/null || true
    if [ -n "${last_now:-}" ] && [ "$now" -gt "$last_now" ]; then
        bytes=$(( (rx + tx) - (last_rx + last_tx) ))
        ms=$(( (now - last_now) / 1000000 ))
        [ "$ms" -gt 0 ] && [ "$bytes" -gt 0 ] && speed=$(( bytes * 1000 / ms ))
    fi
fi
printf '%s %s %s\n' "$now" "$rx" "$tx" >"$cache" 2>/dev/null || true

human=$(awk -v b="$speed" 'BEGIN {
    split("B KB MB GB", u, " "); i = 1
    while (b >= 1024 && i < 4) { b /= 1024; i++ }
    if (i == 1) printf "%d %s/s", b, u[i]; else printf "%.0f %s/s", b, u[i]
}')
echo "󰖩 $human"
