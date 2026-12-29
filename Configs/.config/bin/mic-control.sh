#!/bin/bash

# Display usage help
print_error() {
    cat <<"EOF"
Usage: ./mic-control.sh <action>
Actions:
    i   -- increase sensitivity [+1%]
    d   -- decrease sensitivity [-1%]
    m   -- toggle mute
EOF
    exit 1
}

# Handle sensitivity changes
action_volume() {
    current_vol=$(pactl get-source-volume @DEFAULT_SOURCE@ 2>/dev/null | grep -m1 'Volume:' | awk '{print $5}' | sed 's/%//')
    [[ $current_vol =~ ^[0-9]+$ ]] || { echo "mic-control: нет данных pactl" >&2; exit 1; }

    case "${1}" in
    i)
        if [ "$current_vol" -lt 100 ]; then
            new_vol=$((current_vol + 1))
            [ "$new_vol" -gt 100 ] && new_vol=100
            pactl set-source-volume @DEFAULT_SOURCE@ "${new_vol}%"
        fi
        ;;
    d)
        new_vol=$((current_vol - 1))
        [ "$new_vol" -lt 0 ] && new_vol=0
        pactl set-source-volume @DEFAULT_SOURCE@ "${new_vol}%"
        ;;
    esac
}

# Main execution
case "${1}" in
i) action_volume i ;;
d) action_volume d ;;
m) pactl set-source-mute @DEFAULT_SOURCE@ toggle ;;
*) print_error ;;
esac
status=$?
if [ "$status" -eq 0 ]; then
    "$(dirname "${BASH_SOURCE[0]}")/media-osd.sh" mic
fi
exit "$status"
