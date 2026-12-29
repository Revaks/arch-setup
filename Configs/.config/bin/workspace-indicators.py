#!/usr/bin/env python3
"""Clickable Polybar workspace labels with a compact set of application icons."""
import configparser
from pathlib import Path
import json
import os
import re
import subprocess
import sys

# The same glyphs are used by Waybar's window-rewrite configuration.
APPS = ((r"firefox|chromium|chrome|brave|vivaldi|edge", "󰖟"),
        (r"kitty|alacritty|foot|terminal|konsole|xterm", "󰆍"),
        (r"code|codium|idea|pycharm|nvim|zed|emacs", "󰨞"),
        (r"telegram|discord|element|slack", "󰭹"),
        (r"thunar|nautilus|dolphin|pcmanfm", "󰉋"),
        (r"steam|lutris|heroic", "󰊴"), (r"spotify|vlc|mpv", "󰎆"))


def ipc(kind):
    return json.loads(subprocess.check_output(["i3-msg", "-t", kind], text=True, timeout=2))


def children(node):
    for child in node.get("nodes", []) + node.get("floating_nodes", []):
        yield child
        yield from children(child)


def icon(window):
    name = window.get("window_properties", {}).get("class", "") or ""
    return next((glyph for pattern, glyph in APPS if re.search(pattern, name, re.I)), "󰘔")


def render(workspaces, tree, monitor, compact):
    nodes = {item["id"]: item for item in children(tree) if item.get("type") == "workspace"}
    palette = configparser.ConfigParser(interpolation=None)
    palette.read(Path.home() / ".config/polybar/colors.ini")
    active = palette.get("colors", "active", fallback="#cec3d4")
    foreground = palette.get("colors", "active-text", fallback="#352e3b")
    if not re.fullmatch(r"#[a-fA-F0-9]{6}", active):
        active = "#cec3d4"
    if not re.fullmatch(r"#[a-fA-F0-9]{6}", foreground):
        foreground = "#352e3b"
    groups = []
    for workspace in workspaces:
        if monitor and workspace["output"] != monitor:
            continue
        ident = workspace["id"]
        name = workspace["name"].replace("%", "%%").replace("\n", " ")[:12]
        windows = [window for window in children(nodes.get(ident, {})) if window.get("window")]
        icons = list(dict.fromkeys(icon(window) for window in windows))
        suffix = " " + "".join(icons[:2]) if icons and not compact else ""
        text = f" {name}{suffix} "
        if workspace.get("urgent"):
            text = "%{B#b3261e}%{F#ffffff}" + text + "%{B-}%{F-}"
        elif workspace.get("focused") or workspace.get("visible"):
            text = "%{B" + active + "}%{F" + foreground + "}" + text + "%{B-}%{F-}"
        groups.append(f"%{{A1:~/.config/bin/workspace-indicators.py --focus {ident}:}}{text}%{{A}}")
    return " ".join(groups)


def main():
    try:
        workspaces = ipc("get_workspaces")
        if len(sys.argv) == 3 and sys.argv[1] == "--focus" and sys.argv[2].isdecimal():
            target = next((w["name"] for w in workspaces if w["id"] == int(sys.argv[2])), None)
            if target is not None:
                subprocess.run(["i3-msg", "workspace " + json.dumps(target)], check=True)
            return 0
        print(render(workspaces, ipc("get_tree"), os.environ.get("MONITOR"), os.environ.get("POLY_COMPACT") == "1"))
    except (OSError, subprocess.SubprocessError, ValueError, KeyError):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
