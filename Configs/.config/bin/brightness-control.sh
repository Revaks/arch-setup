#!/bin/bash

# Print error message for invalid arguments
print_error() {
    cat <<"EOF"
Usage: ./brightness-control.sh <action>
Valid actions are:
    i -- <i>ncrease brightness [+5%]
    d -- <d>ecrease brightness [-5%]
EOF
    exit 1
}

# brightnessctl machine output: device,class,current,percent,max.
get_brightness() {
    local line percent class
    line="$(brightnessctl -c backlight -m 2>/dev/null)" || return 1
    IFS=, read -r device class current_brightness percent max_brightness <<< "$line"
    brightness="${percent%%%}"
    [[ $class == backlight && $brightness =~ ^[0-9]+$ && $max_brightness =~ ^[0-9]+$ ]]
}
if ! get_brightness; then
    if [ "$#" -gt 0 ]; then exit 1; fi
    echo '{"text":"","tooltip":""}'
    exit 0
fi

# Handle options
while getopts o: opt; do
    case "${opt}" in
    o)
        case $OPTARG in
        i) # Increase brightness
            if [[ $brightness -lt 10 ]]; then
                brightnessctl -c backlight set +1% || exit $?
            else
                brightnessctl -c backlight set +5% || exit $?
            fi
            ;;
        d) # Decrease brightness
            if [[ $brightness -le 1 ]]; then
                brightnessctl -c backlight set 1% || exit $?
            elif [[ $brightness -le 10 ]]; then
                brightnessctl -c backlight set 1%- || exit $?
            else
                brightnessctl -c backlight set 5%- || exit $?
            fi
            ;;
        *)
            print_error
            ;;
        esac
        ;;
    *)
        print_error
        ;;
    esac
done
if [ "$#" -gt 0 ]; then
    "$(dirname "${BASH_SOURCE[0]}")/media-osd.sh" brightness
    get_brightness || exit 1
fi

# Determine the icon based on brightness level
get_icon() {
    if ((brightness <= 5)); then
        icon=""
    elif ((brightness <= 15)); then
        icon=""
    elif ((brightness <= 30)); then
        icon=""
    elif ((brightness <= 45)); then
        icon=""
    elif ((brightness <= 55)); then
        icon=""
    elif ((brightness <= 65)); then
        icon=""
    elif ((brightness <= 80)); then
        icon=""
    elif ((brightness <= 95)); then
        icon=""
    else
        icon=""
    fi
}

# Backlight module and tooltip
get_icon
module="${icon} ${brightness}%"

tooltip="Device Name: ${device}"
tooltip+="\nBrightness:  ${current_brightness} / ${max_brightness}"

jq -nc --arg text "$module" --arg tooltip "$tooltip" '{text:$text,tooltip:$tooltip}'
