#!/bin/bash
# Short connection indicator; determine the current route at each update.
iface="$(ip route show default 2>/dev/null | awk '{for (i=1;i<NF;i++) if ($i=="dev") {print $(i+1); exit}}')"
if [ -z "$iface" ]; then
    echo "󰖪"
elif [ -d "/sys/class/net/$iface/wireless" ]; then
    echo "󰖩"
else
    echo "󰈀"
fi
