#!/bin/bash

# Get CPU clock speeds
freqlist=$(awk '/cpu MHz/ {print $4}' /proc/cpuinfo)                                                      # Extract clock speed in MHz
maxfreq=$(sed 's/...$//' /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null)               # Max CPU frequency
if [ -n "$freqlist" ]; then
    frequency=$(printf '%s\n' "$freqlist" | awk "{sum+=\$1} END {printf \"%.0f/%s MHz\", sum/NR, \"$maxfreq\"}") # Average frequency
else
    frequency="n/a"
fi

# Get CPU temperature in Celsius
temp=$(sensors 2>/dev/null | awk '/Package id 0/ {print $4}' | awk -F '[+.]' '{print $2}') # Package temperature
if [[ -z "$temp" ]]; then
    temp=$(sensors 2>/dev/null | awk '/Tctl/ {print $2}' | tr -d '+°C') # Fallback to Tctl if Package id 0 is empty
fi
if ! [[ "$temp" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    echo '{"text":"","tooltip":""}'
    exit 0
fi

# Map icons based on temperature and utilization
set_ico="{\"thermo\":{\"0\":\"󱃃\",\"45\":\"󰔏\",\"65\":\"󱃂\",\"85\":\"󰸁\"},\"util\":{\"0\":\"󰾆\",\"30\":\"󰾅\",\"60\":\"󰓅\",\"90\":\"󰀪\"}}"
eval_ico() {
    local key="$1"
    local value="$2"
    map_ico=$(echo "$set_ico" | jq -r --arg aky "$key" --argjson avl "$value" '.[$aky] | keys_unsorted | map(tonumber) | map(select(. <= $avl)) | max')
    echo "$set_ico" | jq -r --arg aky "$key" --arg avl "$map_ico" '.[$aky] | .[$avl]' # Get the corresponding icon
}

# eval_ico ждёт число (--argjson): при N/A иконка берётся от 0, текст остаётся N/A
thermo=$(eval_ico thermo "$([[ $temp =~ ^[0-9]+(\.[0-9]+)?$ ]] && printf '%s' "$temp" || printf '0')")

tooltip="Clock Speed: ${frequency}"

# Module and tooltip
echo "{\"text\": \"${thermo} ${temp}°C\", \"tooltip\": \"$tooltip\"}"
