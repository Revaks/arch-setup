#!/usr/bin/env python3
"""Calendar shared by Waybar and Polybar."""
import fcntl
import locale
import os
from pathlib import Path
import re
import sys
from datetime import date

try:
    from desktop_ui import Gtk, label, popup, surface
except (ImportError, ValueError):
    sys.exit(2)


def main():
    try:
        locale.setlocale(locale.LC_TIME, "")
    except locale.Error:
        pass
    if not Gtk.init_check()[0]:
        return 2
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR", Path.home() / ".cache"))
    key = re.sub(r"[^a-zA-Z0-9._-]", "_", os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", os.environ.get("DISPLAY", "unknown")))
    with (runtime / f"arch-calendar-{key}.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return 0
        window = popup("Календарь", "arch-setup-calendar", 320, "center")
        if window is None:
            return 2
        root = surface()
        window.add(root)
        header = Gtk.Box(spacing=8)
        header.pack_start(label("Календарь", "heading"), True, True, 0)
        close = Gtk.Button(label="×")
        close.connect("clicked", lambda *_: window.destroy())
        header.pack_end(close, False, False, 0)
        root.pack_start(header, False, False, 0)
        selected = label("", "secondary")
        root.pack_start(selected, False, False, 0)
        calendar = Gtk.Calendar()
        calendar.set_display_options(Gtk.CalendarDisplayOptions.SHOW_HEADING | Gtk.CalendarDisplayOptions.SHOW_DAY_NAMES)
        def update(*_args):
            year, month, day = calendar.get_date()
            selected.set_text(date(year, month + 1, day).strftime("%A, %d %B %Y"))
        calendar.connect("day-selected", update)
        root.pack_start(calendar, True, True, 0)
        today = Gtk.Button(label="Сегодня")
        def select_today(*_args):
            now = date.today()
            calendar.select_month(now.month - 1, now.year)
            calendar.select_day(now.day)
        today.connect("clicked", select_today)
        root.pack_start(today, False, False, 0)
        select_today()
        update()
        window.show_all()
        Gtk.main()
    return 0


if __name__ == "__main__":
    sys.exit(main())
