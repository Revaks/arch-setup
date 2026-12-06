#!/bin/bash
#
# Пропустить команду, пока бездействие запрещено: переключатель idle-inhibitor на панели,
# плеер или другой процесс, поставивший у logind блокировку типа idle.
# Так экран не гаснет и не блокируется во время просмотра видео.
#

if systemd-inhibit --list --no-pager 2>/dev/null | awk -v uid="$(id -u)" '
    $1 == "WHO" { next }
    $2 == uid && $6 ~ /(^|,)idle(,|$)/ { found = 1 }
    END { exit found ? 0 : 1 }
'; then
    exit 0
fi

exec "$@"
