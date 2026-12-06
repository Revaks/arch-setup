#!/bin/bash

confDir="${XDG_CONFIG_HOME:-$HOME/.config}"

# В X11-сессии вместо wlogout — меню на rofi с теми же действиями
if [[ "${XDG_SESSION_TYPE:-}" == "x11" ]]; then
    exec "$confDir/bin/power-menu.sh"
fi

# Check if wlogout is already running
if pgrep -x "wlogout" >/dev/null; then
    pkill -x "wlogout"
    exit 0
fi

# Define configuration directories
wLayout="${confDir}/wlogout/layout"
wlTmplt="${confDir}/wlogout/style.css"

# Detect monitor resolution and scale
# scale is multiplied by 100: 1.0 -> 100, 1.25 -> 125, 1.5 -> 150
y_mon=$(hyprctl -j monitors 2>/dev/null | jq -r '.[] | select(.focused==true) | .height' 2>/dev/null)
hypr_scale=$(hyprctl -j monitors 2>/dev/null | jq -r '.[] | select(.focused==true) | .scale * 100' 2>/dev/null)

# Fallbacks in case hyprctl/jq are unavailable
y_mon=${y_mon:-1080}
hypr_scale=${hypr_scale:-100}

# Compact 3x2 grid margins:
# horizontal margin ~23% of screen height, vertical margin ~18% of screen height
export mgn=$((y_mon * 23 / hypr_scale))
export vmr=$((y_mon * 18 / hypr_scale))

# Render style template into a temporary file
# (more reliable than process substitution for GTK CSS loading)
css_tmp="$(mktemp /tmp/wlogout-XXXXXX.css)"
envsubst <"$wlTmplt" >"$css_tmp"

# Launch wlogout: 3 buttons per row -> 2 rows of 3
wlogout -b 3 -c 0 -r 0 -m 0 --layout "${wLayout}" --css "${css_tmp}" --protocol layer-shell

rm -f "$css_tmp"
