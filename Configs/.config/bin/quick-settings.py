#!/usr/bin/env python3
"""Compact shared GTK settings panel for i3 and Hyprland."""
import configparser
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

try:
    import gi
    gi.require_version("Gtk", "3.0")
    gi.require_version("Gdk", "3.0")
    gi.require_version("Pango", "1.0")
    from gi.repository import Gdk, GLib, Gtk, Pango
except (ImportError, ValueError):
    sys.exit(2)

BIN = Path(__file__).resolve().parent
CONFIG = Path.home() / ".config"


def query(*command):
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=2, check=True)
        return result.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def action(*command):
    try:
        subprocess.Popen(command, start_new_session=True)
    except OSError:
        pass


def output(script, *args):
    return query(str(BIN / script), *args)


def sensor(script):
    try:
        return json.loads(output(script)).get("text", "")
    except (ValueError, AttributeError):
        return ""


def palette():
    colors = configparser.ConfigParser(interpolation=None)
    colors.read(CONFIG / "polybar/colors.ini")
    default = {"background": "#211f21", "foreground": "#e6e1e3",
               "selected": "#3a393a", "active": "#cec3d4", "active-text": "#141314"}
    for key, fallback in default.items():
        value = colors.get("colors", key, fallback=fallback)
        if re.fullmatch(r"#[a-fA-F0-9]{6}", value):
            default[key] = value
    return default


def configure_window(window, wayland):
    window.set_title("Быстрые настройки")
    window.set_decorated(False)
    window.set_resizable(False)
    window.set_keep_above(True)
    window.set_skip_taskbar_hint(True)
    window.set_skip_pager_hint(True)
    window.set_default_size(360, -1)
    if wayland:
        try:
            gi.require_version("GtkLayerShell", "0.1")
            from gi.repository import GtkLayerShell as Layer
        except (ImportError, ValueError):
            return False
        if not Layer.is_supported():
            return False
        Layer.init_for_window(window)
        Layer.set_namespace(window, "arch-setup-settings")
        Layer.set_layer(window, Layer.Layer.OVERLAY)
        for edge in (Layer.Edge.TOP, Layer.Edge.RIGHT):
            Layer.set_anchor(window, edge, True)
        Layer.set_margin(window, Layer.Edge.TOP, 46)
        Layer.set_margin(window, Layer.Edge.RIGHT, 8)
        Layer.set_keyboard_mode(window, Layer.KeyboardMode.ON_DEMAND)
    else:
        window.set_wmclass("arch-setup-settings", "arch-setup-settings")
        window.set_type_hint(Gdk.WindowTypeHint.DIALOG)
        def position(*_args):
            display = window.get_display()
            pointer = display.get_default_seat().get_pointer()
            _, x, y = pointer.get_position()
            monitor = display.get_monitor_at_point(x, y)
            area = monitor.get_workarea()
            window.move(area.x + area.width - window.get_size()[0] - 8, area.y + 46)
            return False
        window.connect("map-event", position)
    return True


class Settings:
    def __init__(self, window):
        self.window = window
        self.timers = {}
        self.root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, margin=14)
        window.add(self.root)
        header = Gtk.Box(spacing=8)
        title = Gtk.Label(label="Быстрые настройки", xalign=0)
        title.get_style_context().add_class("heading")
        header.pack_start(title, True, True, 0)
        close = Gtk.Button(label="×")
        close.connect("clicked", lambda *_: window.destroy())
        header.pack_end(close, False, False, 0)
        self.root.pack_start(header, False, False, 0)
        self.mode = output("panel-mode.sh", "--get")
        self.add_row("󰓅  Панель", "Мониторинг" if self.mode == "monitoring" else "Работа",
                     lambda: self.open(BIN / "panel-mode.sh", "toggle"))
        self.add_network()
        self.add_audio()
        self.add_brightness()
        if sensor("asus-profile.sh"):
            self.add_row("󰓅  Профиль питания", sensor("asus-profile.sh"), lambda: self.open("asusctl", "profile", "next"))
        self.add_row("󰅶  Не засыпать", output("idle-inhibitor.sh", "--label").split(" ", 1)[-1],
                     lambda: self.open(BIN / "idle-inhibitor.sh", "--toggle"))
        metrics = self.add_row("󰍛  Мониторинг", "", lambda: self.open("kitty", "-e", "btop"))
        def refresh():
            import threading
            def load():
                cpu, temp = sensor("cpu-usage.sh"), sensor("cpu-info.sh")
                GLib.idle_add(metrics.set_text, "   ".join(filter(None, (cpu, temp))))
            threading.Thread(target=load, daemon=True).start()
            return False
        GLib.idle_add(refresh)
        self.add_row("󰐥  Питание", "Super+P", lambda: self.open(BIN / "logout-launch.sh"))

    def open(self, *command):
        action(*command)
        self.window.destroy()

    def add_row(self, title, status, callback):
        button = Gtk.Button()
        row = Gtk.Box(spacing=12)
        label = Gtk.Label(label=title, xalign=0)
        row.pack_start(label, True, True, 0)
        value = Gtk.Label(label=status, xalign=1)
        value.set_max_width_chars(17)
        value.set_ellipsize(Pango.EllipsizeMode.END)
        value.get_style_context().add_class("secondary")
        row.pack_end(value, False, False, 0)
        button.add(row)
        button.connect("clicked", lambda *_: callback())
        self.root.pack_start(button, False, False, 0)
        return value

    def add_slider(self, title, initial, command, minimum=0):
        section = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        header = Gtk.Box()
        header.pack_start(Gtk.Label(label=title, xalign=0), True, True, 0)
        label = Gtk.Label(label=f"{initial}%")
        label.get_style_context().add_class("secondary")
        header.pack_end(label, False, False, 0)
        section.pack_start(header, False, False, 0)
        scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, minimum, 100, 1)
        scale.set_value(max(minimum, min(100, initial)))
        scale.set_draw_value(False)
        def apply_value():
            self.timers.pop(title, None)
            action(*command, f"{int(scale.get_value())}%")
            return False
        def changed(widget):
            label.set_text(f"{int(widget.get_value())}%")
            if title in self.timers:
                GLib.source_remove(self.timers[title][0])
            self.timers[title] = (GLib.timeout_add(100, apply_value), apply_value)
        scale.connect("value-changed", changed)
        section.pack_start(scale, False, False, 0)
        self.root.pack_start(section, False, False, 0)

    def add_network(self):
        devices = query("nmcli", "-t", "-f", "DEVICE,TYPE", "device")
        if any(line.endswith(":wifi") for line in devices.splitlines()):
            self.add_row("󰖩  Wi-Fi", output("wifi-status.sh"), lambda: self.open(BIN / "wifi-menu.sh"))
        elif shutil.which("nm-connection-editor"):
            self.add_row("󰈀  Сеть", output("connection-status.sh"), lambda: self.open("nm-connection-editor"))
        bluetooth = query("bluetoothctl", "show")
        if "Controller " in bluetooth:
            self.add_row("󰂯  Bluetooth", "Вкл." if "Powered: yes" in bluetooth else "Выкл.",
                         lambda: self.open(BIN / "bluetooth-toggle.sh"))

    def add_audio(self):
        mic = query("pactl", "get-source-mute", "@DEFAULT_SOURCE@")
        if mic:
            self.add_row("󰍬  Микрофон", "Выкл." if mic.endswith("yes") else "Вкл.",
                         lambda: self.open(BIN / "mic-control.sh", "m"))
        volume = re.search(r"(\d+)%", query("pactl", "get-sink-volume", "@DEFAULT_SINK@"))
        if volume:
            self.add_slider("Звук", int(volume[1]), ("pactl", "set-sink-volume", "@DEFAULT_SINK@"))

    def add_brightness(self):
        level = re.search(r"(\d+)%", query("brightnessctl", "-c", "backlight", "-m"))
        if level:
            self.add_slider("Яркость", int(level[1]), ("brightnessctl", "-c", "backlight", "set"), 1)


def main():
    if not Gtk.init_check()[0]:
        return 2
    wayland = os.environ.get("XDG_SESSION_TYPE") == "wayland"
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR", Path.home() / ".cache"))
    key = re.sub(r"[^a-zA-Z0-9._-]", "_", os.environ.get("HYPRLAND_INSTANCE_SIGNATURE",
                 os.environ.get("DISPLAY", "unknown")))
    runtime.mkdir(parents=True, exist_ok=True)
    with (runtime / f"arch-setup-settings-{key}.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return 0
        window = Gtk.Window()
        if not configure_window(window, wayland):
            return 2
        colors = palette()
        css = """
            window { background-color: %(background)s; color: %(foreground)s; border-radius: 12px; }
            button { background: %(background)s; color: %(foreground)s; border: 0;
                     border-radius: 8px; padding: 8px; box-shadow: none; }
            button:hover, button:focus { background: %(selected)s; }
            .heading { font-size: 15pt; font-weight: bold; }
            .secondary { color: %(active)s; font-size: 10pt; }
            scale trough { min-height: 5px; background: %(selected)s; }
            scale highlight, scale slider { background: %(active)s; }
        """ % colors
        provider = Gtk.CssProvider()
        provider.load_from_data(css.encode())
        Gtk.StyleContext.add_provider_for_screen(window.get_screen(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        settings = Settings(window)
        window.connect("destroy", Gtk.main_quit)
        window.connect("key-press-event", lambda w, e: (w.destroy() or True) if e.keyval == Gdk.KEY_Escape else False)
        window.show_all()
        Gtk.main()
        # Flush a slider value if the panel was closed during debounce.
        for source, callback in list(settings.timers.values()):
            GLib.source_remove(source)
            callback()
    return 0


if __name__ == "__main__":
    sys.exit(main())
