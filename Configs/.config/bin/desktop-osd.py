#!/usr/bin/env python3
"""Coalesce consecutive media-key events into one animated, non-focusable OSD."""
import fcntl
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import time


def state_dir():
    key = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", os.environ.get("WAYLAND_DISPLAY", os.environ.get("DISPLAY", "unknown")))
    key = re.sub(r"[^a-zA-Z0-9._-]", "_", key)
    path = Path(os.environ.get("XDG_RUNTIME_DIR", Path.home() / ".cache")) / f"arch-osd-{key}"
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    return path


def main():
    kind, value = sys.argv[1:3]
    muted = len(sys.argv) > 3 and sys.argv[3] == "yes"
    icons = {"volume": ("󰕾", "󰝟", "Громкость"), "mic": ("󰍬", "󰍭", "Микрофон"), "brightness": ("󰃠", "󰃠", "Яркость")}
    if kind not in icons or not value.isdecimal():
        return 1
    path = state_dir()
    data = path / "state.json"
    with tempfile.NamedTemporaryFile(mode="w", dir=path, delete=False) as handle:
        json.dump([kind, min(100, int(value)), muted, time.monotonic()], handle)
    os.replace(handle.name, data)
    with (path / "window.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return 0
        try:
            from desktop_ui import Gtk, label, popup, surface
            from gi.repository import GLib
        except (ImportError, ValueError):
            return 0
        if not Gtk.init_check()[0]:
            return 0
        window = popup("Индикатор", "arch-setup-osd", 280, "bottom", interactive=False)
        if window is None:
            return 0
        root = surface(7)
        window.add(root)
        top = Gtk.Box(spacing=10)
        icon = label("", "tile-icon")
        title = label("", "heading")
        percent = label("", "secondary")
        top.pack_start(icon, False, False, 0)
        top.pack_start(title, True, True, 0)
        top.pack_end(percent, False, False, 0)
        root.pack_start(top, False, False, 0)
        bar = Gtk.ProgressBar()
        root.pack_start(bar, False, False, 0)
        shown = time.monotonic()
        target = current = 0.0
        def update():
            nonlocal current, target
            try:
                event_kind, level, off, stamp = json.loads(data.read_text())
            except (OSError, ValueError):
                return True
            normal, disabled, caption = icons[event_kind]
            icon.set_text(disabled if off else normal)
            title.set_text(caption)
            percent.set_text("Выкл." if off else f"{level}%")
            target = 0 if off else level / 100
            current += (target - current) * 0.28
            bar.set_fraction(current)
            now = time.monotonic()
            elapsed = now - stamp
            window.set_opacity(max(0, min(1, (now - shown) / .16, (1.45 - elapsed) / .2)))
            if elapsed >= 1.45:
                window.destroy()
                return False
            return True
        window.set_opacity(0)
        window.show_all()
        GLib.timeout_add(25, update)
        Gtk.main()
    return 0


if __name__ == "__main__":
    sys.exit(main())
