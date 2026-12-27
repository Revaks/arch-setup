#!/bin/bash

###
# Source: https://github.com/basecamp/omarchy/blob/master/bin/omarchy-cmd-screenrecord
###

OUTPUT_DIR="$HOME/Videos/Recordings"

# Работает в обеих сессиях: в Wayland область выделяет slurp, в X11 — slop
source "$(dirname "${BASH_SOURCE[0]}")/session-lib.sh"
if is_x11; then area_tool=slop; else area_tool=slurp; fi

state="$(session_state_dir)"
rec="$state/record.pid"
webcam="$state/webcam.pid"

# Keep the start time with each PID so an unrelated recycled PID is never signalled.
process_start() { awk '$3 != "Z" {print $22}' "/proc/$1/stat" 2>/dev/null; }
remember() { printf '%s %s\n' "$2" "$(process_start "$2")" >"$1"; }
read_pid() {
    local pid start
    [ -r "$1" ] && read -r pid start <"$1" || return 1
    [[ $pid =~ ^[0-9]+$ && -n $start ]] || return 1
    [ "$(process_start "$pid")" = "$start" ] || return 1
    kill -0 "$pid" 2>/dev/null || return 1
    echo "$pid"
}
if [ "${1:-}" = --status ]; then
    if read_pid "$rec" >/dev/null; then
        start="$(stat -c %Y "$rec")"
        elapsed=$(( $(date +%s) - start ))
        printf '● REC %02d:%02d\n' "$((elapsed / 60))" "$((elapsed % 60))"
    fi
    exit 0
fi
exec 9>"$state/record.lock"
flock -n 9 || exit 0
mkdir -p "$OUTPUT_DIR" || exit 1
command -v gpu-screen-recorder >/dev/null || {
    notify-send "Запись экрана" "gpu-screen-recorder не установлен" -u critical
    exit 1
}

SCOPE=""
AUDIO="false"
WEBCAM="false"

for arg in "$@"; do
    case "$arg" in
    --with-audio) AUDIO="true" ;;
    --with-webcam) WEBCAM="true" ;;
    output | region) SCOPE="$arg" ;;
    esac
done

cleanup_webcam() {
    local pid
    if pid="$(read_pid "$webcam")"; then kill "$pid" 2>/dev/null || true; fi
    rm -f "$webcam"
}

start_webcam_overlay() {
    cleanup_webcam

    local scale target_width preferred_resolutions video_size_arg available_formats

    # Get monitor scale
    scale=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .scale' || true)
    scale=${scale:-1}

    # Target width (base 360px, scaled to monitor)
    target_width=$(awk "BEGIN {printf \"%.0f\", 360 * $scale}")

    # Try preferred 16:9 resolutions in order, use first available
    preferred_resolutions=("640x360" "1280x720" "1920x1080")
    available_formats=$(v4l2-ctl --list-formats-ext -d /dev/video0 2>/dev/null)

    for resolution in "${preferred_resolutions[@]}"; do
        if echo "$available_formats" | grep -q "$resolution"; then
            video_size_arg="-video_size $resolution"
            break
        fi
    done

    # $video_size_arg — «-video_size 640x360» или пусто: word split намеренный
    # shellcheck disable=SC2086
    ffplay -f v4l2 $video_size_arg -framerate 30 /dev/video0 \
        -vf "scale=${target_width}:-1" \
        -window_title "WebcamOverlay" \
        -noborder \
        -fflags nobuffer -flags low_delay \
        -probesize 32 -analyzeduration 0 \
        -loglevel quiet 9>&- &
    remember "$webcam" "$!"
    sleep 1
}

start_screenrecording() {
    local filename audio_args

    filename="$OUTPUT_DIR/$(date +%Y-%m-%d_%H-%M-%S).mp4"

    # Merge audio tracks into one - separate tracks only play one at a time in most players
    [[ "$AUDIO" == "true" ]] && audio_args="-a default_output|default_input"

    notify-send "Screen recording" "Starting recording to $filename" -t 1000 -i record-desktop
    sleep 1.1

    # $audio_args — «-a default_output|default_input» или пусто: word split намеренный
    # shellcheck disable=SC2086
    gpu-screen-recorder -w "$@" -f 60 -c mp4 -o "$filename" $audio_args 9>&- &
    remember "$rec" "$!"
    sleep 0.3
    if ! read_pid "$rec" >/dev/null; then
        cleanup_webcam
        rm -f "$rec"
        notify-send "Запись экрана" "Не удалось запустить рекордер" -u critical
    fi
}

stop_screenrecording() {
    local pid count=0
    pid="$(read_pid "$rec")" || return 0
    kill -INT "$pid" 2>/dev/null || true
    while read_pid "$rec" >/dev/null && [ "$count" -lt 50 ]; do
        sleep 0.1
        count=$((count + 1))
    done
    if read_pid "$rec" >/dev/null; then
        notify-send "Запись экрана" "Рекордер ещё сохраняет видео" -u critical
    else
        rm -f "$rec"
        cleanup_webcam
        notify-send "Запись экрана" "Сохранено в $OUTPUT_DIR"
    fi
}

if read_pid "$rec" >/dev/null; then
    stop_screenrecording
elif [[ "$SCOPE" == "output" ]] && is_x11; then
    # X11: весь экран целиком
    start_screenrecording screen
elif [[ "$SCOPE" == "output" ]]; then
    [[ "$WEBCAM" == "true" ]] && start_webcam_overlay

    if ! output=$(slurp -o -f "%o"); then
        [[ "$WEBCAM" == "true" ]] && cleanup_webcam
        exit 1
    fi

    if [[ -z "$output" ]]; then
        notify-send "Screen recording" "Could not detect monitor" -u critical
        [[ "$WEBCAM" == "true" ]] && cleanup_webcam
        exit 1
    fi

    start_screenrecording "$output"
else
    [[ "$WEBCAM" == "true" ]] && start_webcam_overlay

    scale=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .scale' || true)
    scale=${scale:-1}

    if ! region=$("$area_tool" -f "%wx%h+%x+%y"); then
        [[ "$WEBCAM" == "true" ]] && cleanup_webcam
        exit 1
    fi

    if [[ "$region" =~ ^([0-9]+)x([0-9]+)\+([0-9]+)\+([0-9]+)$ ]]; then
        w=$(awk "BEGIN {printf \"%.0f\", ${BASH_REMATCH[1]} * $scale}")
        h=$(awk "BEGIN {printf \"%.0f\", ${BASH_REMATCH[2]} * $scale}")
        x=$(awk "BEGIN {printf \"%.0f\", ${BASH_REMATCH[3]} * $scale}")
        y=$(awk "BEGIN {printf \"%.0f\", ${BASH_REMATCH[4]} * $scale}")
        scaled_region="${w}x${h}+${x}+${y}"
    else
        scaled_region="$region"
    fi

    if is_x11; then
        start_screenrecording screen -region "$scaled_region"
    else
        start_screenrecording region -region "$scaled_region"
    fi
fi
