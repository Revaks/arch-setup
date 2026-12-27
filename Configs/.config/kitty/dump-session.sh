#!/usr/bin/env bash
set -euo pipefail
session="$HOME/.config/kitty/session.conf"
temp="$(mktemp "$(dirname "$session")/.session.XXXXXX")"
trap 'rm -f "$temp"' EXIT
kitty @ ls | "$HOME/.config/kitty/kitty-convert-dump.py" > "$temp"
mv "$temp" "$session"
echo "kitty session dumped"
