#!/bin/bash
case "$(pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null | awk '{print $2}')" in
    yes) echo "󰍭" ;;
    no) echo "󰍬" ;;
esac
