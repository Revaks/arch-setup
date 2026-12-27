#!/bin/bash
# Actual capture streams, distinct from an unmuted microphone.
if pactl -f json list source-outputs 2>/dev/null |
    jq -e 'any(.[]; .corked == false)' >/dev/null 2>&1; then
    echo "󰍬"
fi
