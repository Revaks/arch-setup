#!/usr/bin/env python3
"""Shared, compact control center for i3 and Hyprland."""
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import sys
import threading
import time

try:
    from desktop_ui import BIN, action, label, popup, query, surface, Gtk
    from gi.repository import GLib, Pango
except (ImportError, ValueError):
    sys.exit(2)


def output(script, *args):
    return query(str(BIN / script), *args)


def sensor(script):
    try:
        return json.loads(output(script)).get("text", "")
    except (ValueError, AttributeError):
        return ""


class Settings:
    def __init__(self, window):
        self.window = window
        self.timers = {}
        self.tiles = []
        self.root = surface(10)
        window.add(self.root)
        header = Gtk.Box(spacing=8)
        header.pack_start(label("Управление", "heading"), True, True, 0)
        close = Gtk.Button(label="×")
        close.connect("clicked", lambda *_: window.destroy())
        header.pack_end(close, False, False, 0)
        self.root.pack_start(header, False, False, 0)
        self.grid = Gtk.Grid(column_spacing=8, row_spacing=8, column_homogeneous=True)
        self.root.pack_start(self.grid, False, False, 0)
        self.tile("󰓅", "Панель", lambda: ("Мониторинг" if output("panel-mode.sh", "--get") == "monitoring" else "Работа", output("panel-mode.sh", "--get") == "monitoring"), (BIN / "panel-mode.sh", "toggle"))
        devices = query("nmcli", "-t", "-f", "DEVICE,TYPE", "device")
        if any(line.endswith(":wifi") for line in devices.splitlines()):
            self.tile("󰖩", "Wi-Fi", lambda: (output("wifi-status.sh"), query("nmcli", "radio", "wifi") == "enabled"), (BIN / "wifi-menu.sh",), close=True)
        elif shutil.which("nm-connection-editor"):
            self.tile("󰈀", "Сеть", lambda: (output("connection-status.sh"), True), ("nm-connection-editor",), close=True)
        if "Controller " in query("bluetoothctl", "show"):
            def bluetooth():
                enabled = "Powered: yes" in query("bluetoothctl", "show")
                return ("Включён" if enabled else "Выключен", enabled)
            self.tile("󰂯", "Bluetooth", bluetooth, (BIN / "bluetooth-toggle.sh",))
        if query("pactl", "get-source-mute", "@DEFAULT_SOURCE@"):
            def mic():
                enabled = not query("pactl", "get-source-mute", "@DEFAULT_SOURCE@").endswith("yes")
                return ("Включён" if enabled else "Выключен", enabled)
            self.tile("󰍬", "Микрофон", mic, (BIN / "mic-control.sh", "m"))
        self.tile("󰅶", "Не засыпать", lambda: (output("idle-inhibitor.sh", "--label").split(" ", 1)[-1], bool(output("idle-inhibitor.sh", "--icon"))), (BIN / "idle-inhibitor.sh", "--toggle"))
        if sensor("asus-profile.sh"):
            self.tile("󰓅", "Питание", lambda: (sensor("asus-profile.sh"), False), ("asusctl", "profile", "next"))
        self.add_audio()
        self.add_brightness()
        self.add_media()
        self.add_theme()
        footer = Gtk.Box(spacing=8)
        for caption, command in (("Мониторинг", ("kitty", "-e", "btop")), ("Выход", (BIN / "logout-launch.sh",))):
            button = Gtk.Button(label=caption)
            button.connect("clicked", lambda _button, cmd=command: self.open(*cmd))
            footer.pack_start(button, True, True, 0)
        self.root.pack_start(footer, False, False, 0)

    def open(self, *command):
        action(*command)
        self.window.destroy()

    def tile(self, icon, title, status, command, close=False):
        button = Gtk.Button()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
        top = Gtk.Box(spacing=6)
        top.pack_start(label(icon, "tile-icon"), False, False, 0)
        top.pack_start(label(title), True, True, 0)
        box.pack_start(top, False, False, 0)
        value = label("", "secondary")
        value.set_ellipsize(Pango.EllipsizeMode.END)
        value.set_max_width_chars(17)
        box.pack_start(value, False, False, 0)
        button.add(box)
        def present(result):
            text, enabled = result
            value.set_text(text)
            context = button.get_style_context()
            (context.add_class if enabled else context.remove_class)("active")
            return False
        present(status())
        def refresh():
            def worker():
                action(*command)
                time.sleep(0.35)
                GLib.idle_add(present, status())
            threading.Thread(target=worker, daemon=True).start()
        button.connect("clicked", lambda *_: self.open(*command) if close else refresh())
        index = len(self.tiles)
        self.tiles.append(button)
        self.grid.attach(button, index % 2, index // 2, 1, 1)

    def add_slider(self, title, initial, command, minimum=0):
        section = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
        header = Gtk.Box()
        header.pack_start(label(title), True, True, 0)
        value = label(f"{initial}%", "secondary")
        header.pack_end(value, False, False, 0)
        section.pack_start(header, False, False, 0)
        scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, minimum, 100, 1)
        scale.set_value(max(minimum, min(100, initial)))
        scale.set_draw_value(False)
        def apply_value():
            self.timers.pop(title, None)
            action(*command, f"{int(scale.get_value())}%")
            return False
        def changed(widget):
            value.set_text(f"{int(widget.get_value())}%")
            if title in self.timers:
                GLib.source_remove(self.timers[title][0])
            self.timers[title] = (GLib.timeout_add(100, apply_value), apply_value)
        scale.connect("value-changed", changed)
        section.pack_start(scale, False, False, 0)
        self.root.pack_start(section, False, False, 0)

    def add_audio(self):
        volume = re.search(r"(\d+)%", query("pactl", "get-sink-volume", "@DEFAULT_SINK@"))
        if volume:
            self.add_slider("Громкость", int(volume[1]), ("pactl", "set-sink-volume", "@DEFAULT_SINK@"))

    def add_brightness(self):
        level = re.search(r"(\d+)%", query("brightnessctl", "-c", "backlight", "-m"))
        if level:
            self.add_slider("Яркость", int(level[1]), ("brightnessctl", "-c", "backlight", "set"), 1)

    def add_media(self):
        if not shutil.which("playerctl"):
            return
        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=5)
        card.get_style_context().add_class("card")
        song = label("Мультимедиа")
        song.set_ellipsize(Pango.EllipsizeMode.END)
        card.pack_start(song, False, False, 0)
        controls = Gtk.Box(spacing=6)
        for icon, command in (("󰒮", "previous"), ("󰐎", "play-pause"), ("󰒭", "next")):
            button = Gtk.Button(label=icon)
            button.get_style_context().add_class("tile-icon")
            button.connect("clicked", lambda _button, cmd=command: action("playerctl", cmd))
            controls.pack_start(button, True, True, 0)
        card.pack_start(controls, False, False, 0)
        self.root.pack_start(card, False, False, 0)
        def update():
            title = query("playerctl", "metadata", "--format", "{{title}} — {{artist}}")
            song.set_text(title.strip(" —") or "Мультимедиа · плеер не запущен")
            controls.set_sensitive(bool(query("playerctl", "status")))
            return True
        update()
        GLib.timeout_add_seconds(2, update)

    def add_theme(self):
        try:
            preferences = json.loads(output("theme-apply.py", "--preferences"))
        except (ValueError, TypeError):
            return
        box = Gtk.Box(spacing=8)
        for name, field, choices in (
            ("Тема", "mode", (("auto", "Авто"), ("dark", "Тёмная"), ("light", "Светлая"))),
            ("Акцент", "accent", (("wallpaper", "Из обоев"), ("arch", "Arch Blue"), ("teal", "Бирюзовый"), ("violet", "Фиолетовый"), ("amber", "Янтарный"))),
        ):
            group = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
            group.pack_start(label(name, "section"), False, False, 0)
            combo = Gtk.ComboBoxText()
            for key, text in choices:
                combo.append(key, text)
            combo.set_active_id(preferences[field])
            combo.connect("changed", lambda widget, key=field: self.open(BIN / "theme-apply.py", "--" + key, widget.get_active_id()))
            group.pack_start(combo, False, False, 0)
            box.pack_start(group, True, True, 0)
        self.root.pack_start(box, False, False, 0)


def main():
    if not Gtk.init_check()[0]:
        return 2
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR", Path.home() / ".cache"))
    key = re.sub(r"[^a-zA-Z0-9._-]", "_", os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", os.environ.get("DISPLAY", "unknown")))
    runtime.mkdir(parents=True, exist_ok=True)
    with (runtime / f"arch-setup-settings-{key}.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return 0
        window = popup("Быстрые настройки", "arch-setup-settings", 380)
        if window is None:
            return 2
        settings = Settings(window)
        window.show_all()
        Gtk.main()
        for source, callback in list(settings.timers.values()):
            GLib.source_remove(source)
            callback()
    return 0


if __name__ == "__main__":
    sys.exit(main())
