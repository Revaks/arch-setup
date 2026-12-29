"""Shared GTK surfaces and Matugen palette for the two desktop sessions."""
import configparser
import os
from pathlib import Path
import re
import subprocess

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gtk

BIN = Path(__file__).resolve().parent


def query(*command):
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=2,
                              check=True).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def action(*command):
    try:
        subprocess.Popen(command, start_new_session=True)
    except OSError:
        pass


def palette():
    colors = configparser.ConfigParser(interpolation=None)
    colors.read(Path.home() / ".config/polybar/colors.ini")
    defaults = {"background": "#211f21", "foreground": "#e6e1e3",
                "selected": "#3a393a", "active": "#cec3d4", "active-text": "#352e3b",
                "dim": "#a39da4", "critical": "#ffb4ab"}
    for key, fallback in defaults.items():
        value = colors.get("colors", key, fallback=fallback)
        if re.fullmatch(r"#[a-fA-F0-9]{6}", value):
            defaults[key] = value
    return defaults


def style():
    css = """
        window { background: transparent; color: %(foreground)s; font-family: Inter, sans-serif; font-size: 13px; }
        .surface { background-color: alpha(%(background)s, 0.97); border: 1px solid %(selected)s;
                   border-radius: 16px; padding: 14px; color: %(foreground)s; }
        .heading { font-size: 18px; font-weight: 700; }
        .secondary { color: %(foreground)s; font-size: 11px; opacity: 0.8; }
        .section { font-size: 11px; font-weight: 700; color: %(foreground)s; }
        .card, button { background: %(selected)s; color: %(foreground)s; border-radius: 12px;
                        border: none; padding: 9px; box-shadow: none; text-shadow: none; }
        button:hover, button:focus { background: alpha(%(active)s, 0.28); }
        button.active { background: %(active)s; color: %(active-text)s; }
        button.active label { color: %(active-text)s; }
        .tile-icon { font-family: 'JetBrainsMono Nerd Font'; font-size: 17px; }
        scale trough { min-height: 7px; border-radius: 6px; background: %(selected)s; }
        scale highlight, scale slider { background: %(active)s; border: 0; box-shadow: none; }
        progressbar trough { min-height: 8px; border-radius: 6px; background: %(selected)s; }
        progressbar progress { min-height: 8px; border-radius: 6px; background: %(active)s; border: 0; }
        calendar { color: %(foreground)s; background: %(background)s; border: 0; padding: 6px; }
        calendar:selected { color: %(active-text)s; background: %(active)s; border-radius: 8px; }
        calendar.header { font-weight: 700; }
        combobox button { padding: 5px 8px; }
    """ % palette()
    provider = Gtk.CssProvider()
    provider.load_from_data(css.encode())
    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), provider,
                                            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)


def surface(spacing=10):
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=spacing)
    box.get_style_context().add_class("surface")
    return box


def label(text, css=None, xalign=0):
    widget = Gtk.Label(label=text, xalign=xalign)
    if css:
        widget.get_style_context().add_class(css)
    return widget


def popup(title, namespace, width, position="right", interactive=True):
    window = Gtk.Window(title=title)
    window.set_decorated(False)
    window.set_resizable(False)
    window.set_keep_above(True)
    window.set_skip_taskbar_hint(True)
    window.set_skip_pager_hint(True)
    window.set_default_size(width, -1)
    window.set_accept_focus(interactive)
    window.set_focus_on_map(interactive)
    screen = window.get_screen()
    if screen.get_rgba_visual():
        window.set_visual(screen.get_rgba_visual())
    if os.environ.get("XDG_SESSION_TYPE") == "wayland" or os.environ.get("WAYLAND_DISPLAY"):
        try:
            gi.require_version("GtkLayerShell", "0.1")
            from gi.repository import GtkLayerShell as Layer
        except (ImportError, ValueError):
            return None
        if not Layer.is_supported():
            return None
        Layer.init_for_window(window)
        Layer.set_namespace(window, namespace)
        Layer.set_layer(window, Layer.Layer.OVERLAY)
        edge = Layer.Edge.BOTTOM if position == "bottom" else Layer.Edge.TOP
        Layer.set_anchor(window, edge, True)
        Layer.set_margin(window, edge, 48 if position == "bottom" else 8)
        if position == "right":
            Layer.set_anchor(window, Layer.Edge.RIGHT, True)
            Layer.set_margin(window, Layer.Edge.RIGHT, 8)
        Layer.set_keyboard_mode(window, Layer.KeyboardMode.ON_DEMAND if interactive else Layer.KeyboardMode.NONE)
    else:
        window.set_wmclass(namespace, namespace)
        window.set_type_hint(Gdk.WindowTypeHint.DIALOG if interactive else Gdk.WindowTypeHint.NOTIFICATION)

        def place(*_args):
            display = window.get_display()
            _, x, y = display.get_default_seat().get_pointer().get_position()
            monitor = display.get_monitor_at_point(x, y)
            area = monitor.get_workarea()
            geo = monitor.get_geometry()
            w, h = window.get_size()
            xpos = area.x + (area.width - w) // 2
            if position == "right":
                xpos = area.x + area.width - w - 8
            ypos = area.y + area.height - h - 48 if position == "bottom" else max(area.y + 8, geo.y + 49)
            window.move(xpos, ypos)
            return False
        window.connect("map-event", place)
    if interactive:
        def keypress(widget, event):
            if event.keyval == Gdk.KEY_Escape:
                widget.destroy()
                return True
            return False
        window.connect("key-press-event", keypress)
    window.connect("destroy", Gtk.main_quit)
    style()
    return window
