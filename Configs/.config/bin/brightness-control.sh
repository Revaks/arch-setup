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

# Get the current brightness percentage and device name
# brightnessctl -m: Device,Description,Class,Actual,Percent,Max — один вызов на все поля
get_brightness() {
    local line
    line=$(brightnessctl -m 2>/dev/null | head -n 1)
    [ -n "$line" ] || print_error
    brightness=$(printf '%s' "$line" | grep -o '[0-9]\+%' | head -c-2)
    device=$(printf '%s' "$line" | awk -F',' '{print $1}' | sed 's/_/ /g; s/\<./\U&/g') # Get device name
    current_brightness=$(printf '%s' "$line" | awk -F',' '{print $3}')                  # Get current brightness
    max_brightness=$(printf '%s' "$line" | awk -F',' '{print $5}')                      # Get max brightness
    [[ $brightness =~ ^[0-9]+$ ]] || print_error
}
get_brightness

# Handle options
while getopts o: opt; do
    case "${opt}" in
    o)
        case $OPTARG in
        i) # Increase brightness
            if [[ $brightness -lt 10 ]]; then
                brightnessctl set +1%
            else
                brightnessctl set +5%
            fi
            ;;
        d) # Decrease brightness
            if [[ $brightness -le 1 ]]; then
                brightnessctl set 1%
            elif [[ $brightness -le 10 ]]; then
                brightnessctl set 1%-
            else
                brightnessctl set 5%-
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

echo "{\"text\": \"${module}\", \"tooltip\": \"${tooltip}\"}"
