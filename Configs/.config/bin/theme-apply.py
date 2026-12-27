#!/usr/bin/env python3
"""Stage all Matugen outputs before changing the desktop theme."""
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


def apply(image, position):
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
        subprocess.run(["matugen", "image", str(image), "-t", "scheme-neutral",
                        "--prefer", "value", "-c", str(staged_config)],
                       cwd=config.parent, check=True)
        for output in outputs.values():
            if not output.is_file() or not output.stat().st_size:
                raise RuntimeError(f"Matugen не создал {output.name}")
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
            wallpaper(image, position)
            replace(staged_state, state)
        except (OSError, RuntimeError, subprocess.SubprocessError):
            for target in reversed(applied):
                if target in originals:
                    replace(originals[target], target)
                else:
                    target.unlink(missing_ok=True)
            if previous and previous.is_file():
                try:
                    wallpaper(previous, position)
                except (OSError, RuntimeError, subprocess.SubprocessError):
                    pass
            raise


if __name__ == "__main__":
    cache.mkdir(parents=True, exist_ok=True)
    try:
        with (cache / "arch-setup-theme.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            apply(Path(sys.argv[1]).expanduser().resolve(), sys.argv[2] if len(sys.argv) > 2 else "0.50,0.50")
    except (OSError, RuntimeError, subprocess.SubprocessError, ValueError) as error:
        print(f"Тема не применена: {error}", file=sys.stderr)
        raise SystemExit(1)
    subprocess.run([str(Path(__file__).with_name("theme-reload.sh"))], check=False)
