#!/usr/bin/env python3
"""Stage all Matugen outputs before changing the desktop theme."""
import argparse
from datetime import datetime
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib

user_home = Path.home()
cache = user_home / ".cache"
config = user_home / ".config/matugen/config.toml"
preferences_path = user_home / ".config/arch-setup/theme.json"
effective_path = cache / "arch-setup-theme.json"
ACCENTS = {"wallpaper": None, "arch": "#1793d1", "teal": "#178f83", "violet": "#9067d9", "amber": "#cb8733"}
MODES = ("auto", "light", "dark")


def preferences():
    try:
        data = json.loads(preferences_path.read_text())
    except (OSError, ValueError):
        data = {}
    if not isinstance(data, dict):
        data = {}
    mode, accent = data.get("mode"), data.get("accent")
    return {"mode": mode if mode in MODES else "auto",
            "accent": accent if isinstance(accent, str) and accent in ACCENTS else "wallpaper"}


def effective_mode(settings):
    return ("light" if 8 <= datetime.now().hour < 19 else "dark") if settings["mode"] == "auto" else settings["mode"]


def desktop_settings(stage, outputs, mode):
    # Keep user-specific settings (cursor, DPI, etc.) while changing theme and font.
    dark = mode == "dark"
    theme = "adw-gtk3-dark" if dark else "adw-gtk3"
    icons = "Papirus-Dark" if dark else "Papirus"
    values = {"gtk-theme-name": theme, "gtk-icon-theme-name": icons,
              "gtk-font-name": "Inter 12", "gtk-application-prefer-dark-theme": "1" if dark else "0"}
    for toolkit in ("gtk-3.0", "gtk-4.0"):
        target = user_home / f".config/{toolkit}/settings.ini"
        data = target.read_text() if target.is_file() else "[Settings]\n"
        for key, value in values.items():
            pattern = rf"(?m)^\s*{re.escape(key)}\s*=.*$"
            line = f"{key}={value}"
            if re.search(pattern, data):
                data = re.sub(pattern, line, data)
            else:
                data = data.rstrip() + "\n" + line + "\n"
        output = stage / f"{toolkit}-settings"
        output.write_text(data)
        outputs[target] = output
    target = user_home / ".config/xsettingsd/xsettingsd.conf"
    if target.is_file():
        data = target.read_text()
        for key, value in {"Net/ThemeName": theme, "Net/IconThemeName": icons, "Net/FontName": "Inter 12"}.items():
            line = f'{key} "{value}"'
            pattern = rf"(?m)^{re.escape(key)} .*$"
            data = re.sub(pattern, line, data) if re.search(pattern, data) else data.rstrip() + "\n" + line + "\n"
        output = stage / "xsettings"
        output.write_text(data)
        outputs[target] = output

    for toolkit in ("qt5ct", "qt6ct"):
        target = user_home / f".config/{toolkit}/{toolkit}.conf"
        if target.is_file():
            data = target.read_text()
            data = re.sub(r"(?m)^icon_theme=.*$", f"icon_theme={icons}", data)
            data = re.sub(r'(?m)^general="[^,]+,', 'general="Inter,', data)
            data = re.sub(r'(?m)^fixed="[^,]+,', 'fixed="JetBrainsMono Nerd Font,', data)
            output = stage / f"{toolkit}-settings"
            output.write_text(data)
            outputs[target] = output


def replace(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as temp:
        copy = Path(temp) / "file"
        shutil.copy2(source, copy)
        os.replace(copy, target)


def wallpaper(image, pos):
    if os.environ.get("XDG_SESSION_TYPE") == "wayland" or os.environ.get("WAYLAND_DISPLAY"):
        subprocess.run(["awww", "img", "-t", "grow", "--transition-pos", pos,
                        "--transition-duration", "1.8", str(image)], check=True)
    elif os.environ.get("DISPLAY"):
        subprocess.run(["feh", "--no-fehbg", "--bg-fill", str(image)], check=True)
    else:
        raise RuntimeError("Графическая сессия недоступна")


def apply(image, position, settings, change_wallpaper=True):
    if not image.is_file():
        raise ValueError(f"Файл обоев недоступен: {image}")
    state = cache / "current_wallpaper"
    previous = Path(state.read_text().strip()) if state.is_file() else None
    data = config.read_text()
    templates = tomllib.loads(data)["templates"]
    with tempfile.TemporaryDirectory(prefix="arch-theme-", dir=cache) as directory:
        stage = Path(directory)
        outputs = {}
        # Remove hooks from the staged configuration. Reload apps once the
        # complete set of files and the wallpaper have been committed.
        data = re.sub(r"^\s*post_hook\s*=.*$", "", data, flags=re.M)
        data = re.sub(r"^\s*reload_apps\s*=.*$", "reload_apps = false", data, flags=re.M)

        def redirect(match):
            original = tomllib.loads(match.group(0))["output_path"]
            target = Path(original).expanduser()
            if not target.is_absolute():
                target = config.parent / target
            if not target.resolve().is_relative_to(user_home):
                raise ValueError(f"Выходной путь вне HOME: {target}")
            output = stage / f"theme-{len(outputs)}"
            if target in outputs:
                raise ValueError(f"Повтор выходного пути: {target}")
            outputs[target] = output
            return "output_path = " + json.dumps(str(output))

        data = re.sub(r"^\s*output_path\s*=.*$", redirect, data, flags=re.M)
        if len(outputs) != len(templates):
            raise ValueError("Не все шаблоны перенаправлены")
        staged_config = stage / "config.toml"
        staged_config.write_text(data)
        mode = effective_mode(settings)
        accent = ACCENTS[settings["accent"]]
        source = ["color", "hex", accent] if accent else ["image", str(image), "--prefer", "value"]
        scheme = "scheme-tonal-spot" if accent else "scheme-neutral"
        subprocess.run(["matugen", *source, "-t", scheme, "-m", mode, "-c", str(staged_config)],
                       cwd=config.parent, check=True)
        for output in outputs.values():
            if not output.is_file() or not output.stat().st_size:
                raise RuntimeError(f"Matugen не создал {output.name}")
        desktop_settings(stage, outputs, mode)
        # Darken bright wallpapers more strongly so lock-screen text stays readable.
        try:
            mean = float(subprocess.check_output(["magick", str(image), "-resize", "32x32!", "-colorspace", "gray", "-format", "%[fx:mean]", "info:"], text=True, timeout=5))
        except (OSError, ValueError, subprocess.SubprocessError):
            mean = 0.5
        brightness = max(0.38, min(0.72, 0.78 - mean * 0.4))
        appearance = stage / "lock-appearance.conf"
        appearance.write_text(f"$lockBrightness = {brightness:.2f}\n$lockBlur = {8 if mean > 0.5 else 6}\n")
        outputs[user_home / ".config/hypr/hyprlock-appearance.conf"] = appearance
        for target, content in ((preferences_path, settings), (effective_path, {**settings, "effective": mode})):
            output = stage / target.name
            output.write_text(json.dumps(content) + "\n")
            # Both targets have a different filename in the stage.
            outputs[target] = output
        outputs[cache / "lock_background"] = image
        staged_state = stage / "wallpaper-path"
        staged_state.write_text(str(image) + "\n")
        originals = {}
        applied = []
        try:
            for index, (target, generated) in enumerate(outputs.items()):
                if target.is_symlink():
                    raise RuntimeError(f"Выходной файл является ссылкой: {target}")
                saved = stage / f"original-{index}"
                if target.exists():
                    shutil.copy2(target, saved)
                    originals[target] = saved
                replace(generated, target)
                applied.append(target)
            if change_wallpaper:
                wallpaper(image, position)
            replace(staged_state, state)
        except (OSError, RuntimeError, subprocess.SubprocessError):
            for target in reversed(applied):
                if target in originals:
                    replace(originals[target], target)
                else:
                    target.unlink(missing_ok=True)
            if change_wallpaper and previous and previous.is_file():
                try:
                    wallpaper(previous, position)
                except (OSError, RuntimeError, subprocess.SubprocessError):
                    pass
            raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", nargs="?")
    parser.add_argument("position", nargs="?", default="0.50,0.50")
    parser.add_argument("--preferences", action="store_true")
    parser.add_argument("--refresh", action="store_true")
    parser.add_argument("--mode", choices=MODES)
    parser.add_argument("--accent", choices=ACCENTS)
    args = parser.parse_args()
    if args.preferences:
        print(json.dumps(preferences()))
        return 0
    cache.mkdir(parents=True, exist_ok=True)
    try:
        with (cache / "arch-setup-theme.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            settings = preferences()
            if args.mode:
                settings["mode"] = args.mode
            if args.accent:
                settings["accent"] = args.accent
            if args.refresh:
                try:
                    applied = json.loads(effective_path.read_text())
                except (OSError, ValueError):
                    applied = None
                if applied == {**settings, "effective": effective_mode(settings)}:
                    return 0
            state = cache / "current_wallpaper"
            image = args.image or (state.read_text().strip() if state.is_file() else None)
            if not image:
                raise ValueError("Не выбраны обои")
            apply(Path(image).expanduser().resolve(), args.position, settings, bool(args.image))
    except (OSError, RuntimeError, subprocess.SubprocessError, ValueError) as error:
        print(f"Тема не применена: {error}", file=sys.stderr)
        return 1
    subprocess.run([str(Path(__file__).with_name("theme-reload.sh"))], check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
