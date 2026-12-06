#!/bin/bash
#
# Направленный перевод фокуса (hl.dsp.focus({ direction = "l" }) в Hyprland).
#
# Для тайлящихся окон — штатный `i3-msg focus`. А вот из плавающего окна i3 стрелками
# не отпускает: плавающие окна лежат вне тайлового дерева, и `focus left` для них
# ничего не находит. Поэтому для плавающих цель ищется по геометрии окон рабочей
# области; если в этой стороне окон нет, фокус возвращается к тайловым.
#
case "$1" in left | right | up | down) dir="$1" ;; *) exit 1 ;; esac

target=$(i3-msg -t get_tree | jq -r --arg dir "$dir" '
    # get_tree показывает только видимые рабочие области; служебная __i3_scratch не нужна
    [.. | objects | select(.type? == "workspace" and (.name? | startswith("__i3") | not))
     | .. | objects | select(.type? == "con" and (.window? // 0) != 0)] as $w
    | ($w | map(select(.focused? == true)) | first) as $c
    | if $c == null then "native"
      elif (($c.floating? // "auto_off") | test("on$") | not) then "native"
      else
        ($c.rect.x + $c.rect.width / 2) as $cx | ($c.rect.y + $c.rect.height / 2) as $cy
        | [$w[] | select(.focused? != true)
               | (.rect.x + .rect.width / 2) as $x | (.rect.y + .rect.height / 2) as $y
               | select(if $dir == "left" then $x < $cx elif $dir == "right" then $x > $cx
                        elif $dir == "up" then $y < $cy else $y > $cy end)
               | { id,
                   perp: (if $dir == "left" or $dir == "right" then ($y - $cy | fabs) else ($x - $cx | fabs) end),
                   dist: (if $dir == "left" then $cx - $x elif $dir == "right" then $x - $cx
                          elif $dir == "up" then $cy - $y else $y - $cy end) }]
        | sort_by(.perp, .dist) | (first | .id // "tiling")
      end')

case "$target" in
    native) i3-msg -q "focus $dir" ;;
    tiling) i3-msg -q "focus tiling" ;;
    *) i3-msg -q "[con_id=$target] focus" ;;
esac
