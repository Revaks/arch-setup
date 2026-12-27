#!/bin/bash
#
# Меню Wi-Fi в панели (левый клик по модулю wifi).
# Показывает сети, которые видит адаптер (а не сохранённые профили):
# включить/выключить радио, подключиться к сети, скрытая сеть,
# сохранённые подключения — в nm-connection-editor.
#
set -uo pipefail

if ! command -v nmcli >/dev/null 2>&1; then
    notify-send -i network-wireless "Wi-Fi" "nmcli не найден"
    exit 1
fi

bin="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

radio="$(nmcli -t -f WIFI radio 2>/dev/null)"
if [ "$radio" = "enabled" ]; then
    toggle="Выключить Wi-Fi"
    state_text="включён"
else
    toggle="Включить Wi-Fi"
    state_text="выключен"
fi

labels=("$toggle")
action=("toggle")
ssid_of=("")
sec_of=("")

if [ "$radio" = "enabled" ]; then
    nmcli device wifi rescan >/dev/null 2>&1 || true
    # IN-USE,SSID,SIGNAL,SECURITY: terse-вывод экранирует ':' в SSID как '\:',
    # поэтому разбираем по неэкранированным двоеточиям. На один SSID (2.4/5 ГГц,
    # несколько точек) оставляем запись с лучшим сигналом.
    while IFS=$'\t' read -r ssid sig sec used; do
        [ -n "$ssid" ] || continue
        labels+=("$ssid  ${sig}%$([ "$sec" != "--" ] && printf '  󰌾')$([ "$used" = "1" ] && printf '  •')")
        action+=("net")
        ssid_of+=("$ssid")
        sec_of+=("$sec")
    done < <(
        nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list 2>/dev/null |
            awk '
                function unescape(line, f,    i, c, n, cur, esc) {
                    n = 0; cur = ""; esc = 0
                    for (i = 1; i <= length(line); i++) {
                        c = substr(line, i, 1)
                        if (esc) { cur = cur c; esc = 0; continue }
                        if (c == "\\") { esc = 1; continue }
                        if (c == ":") { f[++n] = cur; cur = ""; continue }
                        cur = cur c
                    }
                    f[++n] = cur
                    return n
                }
                {
                    unescape($0, f)
                    use = (f[1] == "*")
                    ssid = f[2]; sig = f[3] + 0; sec = f[4]
                    if (ssid == "" || ssid == "--") next
                    if (!(ssid in best) || use > used[ssid] ||
                        (use == used[ssid] && sig > best[ssid])) {
                        best[ssid] = sig; secu[ssid] = sec; used[ssid] = use
                    }
                }
                END {
                    for (s in best)
                        printf "%s\t%d\t%s\t%d\n", s, best[s], secu[s], used[s]
                }
            ' |
            sort -t$'\t' -k4,4nr -k2,2nr
    )
fi

labels+=("Скрытая сеть…")
action+=("hidden")
ssid_of+=("")
sec_of+=("")

labels+=("Сохранённые сети…")
action+=("saved")
ssid_of+=("")
sec_of+=("")

# --list — служебный режим: показать, что попадёт в меню, без запуска rofi
if [ "${1:-}" = "--list" ]; then
    printf '%s\n' "${labels[@]}"
    exit 0
fi

idx="$(printf '%s\n' "${labels[@]}" |
    rofi -dmenu -i -no-custom -format i -p "Wi-Fi" -theme "$HOME/.config/rofi/settings.rasi" -mesg "Сейчас: $state_text")" || exit 0
[[ $idx =~ ^[0-9]+$ ]] || exit 0

connect_open() {
    local ssid="$1"
    if nmcli device wifi connect "$ssid" >/dev/null 2>&1; then
        notify-send -i network-wireless "Wi-Fi" "Подключено: $ssid"
    else
        notify-send -i network-wireless "Wi-Fi" "Не удалось подключиться: $ssid"
    fi
    polybar-msg action "#wifi.hook.0" >/dev/null 2>&1 || true
}

# В терминале — чтобы nmcli мог спросить пароль и показать ошибку.
# hidden=1 — для сети со скрытым SSID (nmcli иначе её не найдёт).
connect_secured() {
    local ssid="$1" hidden="${2:-0}"
    kitty --class wifi-connect -e bash -c '
        if [ "$2" = "1" ]; then
            nmcli --ask device wifi connect "$1" hidden yes
        else
            nmcli --ask device wifi connect "$1"
        fi
        rc=$?
        polybar-msg action "#wifi.hook.0" >/dev/null 2>&1 || true
        if [ $rc -ne 0 ]; then
            echo
            read -r -n1 -p "Нажмите Enter, чтобы закрыть…" _
        fi
    ' _ "$ssid" "$hidden" >/dev/null 2>&1 &
}

case "${action[$idx]}" in
    toggle)
        "$bin/wifi-toggle.sh"
        ;;
    net)
        if [ "${sec_of[$idx]}" = "--" ]; then
            connect_open "${ssid_of[$idx]}" &
        else
            connect_secured "${ssid_of[$idx]}"
        fi
        ;;
    hidden)
        # без -no-custom: имя сети вводится вручную, иначе rofi не даёт печатать
        ssid="$(rofi -dmenu -p "Имя скрытой сети" -mesg "Введите SSID" </dev/null)" || exit 0
        [ -n "$ssid" ] && connect_secured "$ssid" 1
        ;;
    saved)
        nm-connection-editor >/dev/null 2>&1 &
        ;;
esac

exit 0
