#!/bin/bash
set -euo pipefail
bin="$(dirname "${BASH_SOURCE[0]}")"
source "$bin/session-lib.sh"
mode="$("$bin/panel-mode.sh" --get)"
# Work in logical pixels; use the narrowest output for a consistent bar.
width="$(hyprctl -j monitors 2>/dev/null | jq -r '[.[] | .width / .scale] | min // 1920' || echo 1920)"
width="${width%.*}"
[[ $width =~ ^[0-9]+$ ]] || width=1920
state="$(session_state_dir)"
# Preserve strings while removing JSONC comments from local overrides.
python3 - "$HOME/.config/waybar/config.jsonc" <<'PYCODE' | jq --arg mode "$mode" --argjson width "$width" '
    if $mode == "monitoring" then
        ."modules-center" = ["custom/cpu","custom/cpuinfo","memory","network"] |
        ."modules-right" = (["clock#time"] + ."modules-right")
    else . end |
    if $width < 1600 then
        ."modules-left" |= map(select(. != "hyprland/window")) |
        ."hyprland/workspaces".format = "{name}" |
        ."modules-center" |= map(select(. != "clock#date" and . != "network"))
    else . end
' >"$state/waybar.json"
import re
import sys
from pathlib import Path
text = Path(sys.argv[1]).read_text()
print(re.sub(r'("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/',
             lambda m: m.group(1) or "", text))
PYCODE
exec waybar -c "$state/waybar.json" -s "$HOME/.config/waybar/styles.css"
