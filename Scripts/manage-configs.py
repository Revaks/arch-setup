#!/usr/bin/env python3
"""Install and restore individual managed user configuration files."""
import argparse
import contextlib
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile
from datetime import datetime

ROOT = Path(__file__).resolve().parents[1]
CONFIGS = ROOT / "Configs"
# Revision before the per-file installer. Recognize untouched legacy files on migration.
LEGACY_REVISIONS = ("09762355f40c4a851f0031efdadafa89d0815f03",
                    "03c3ae672244a8f9650c20d9cfb093a03f8a9dcb")
USER_FILES = (".config", ".Xresources.d", ".Xresources", ".zshrc", ".p10k.zsh",
              ".nanorc", ".local/share/nwg-look/gsettings")


def exists(path):
    return path.exists() or path.is_symlink()


def fingerprint(path):
    if path.is_symlink():
        return {"link": os.readlink(path)}
    if not exists(path):
        return None
    if not path.is_file():
        return {"unsupported": True}
    return {"sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "mode": stat.S_IMODE(path.stat().st_mode)}


def safe_path(root, relative):
    relative = Path(relative)
    if relative.is_absolute() or ".." in relative.parts or not relative.parts:
        raise ValueError(f"Недопустимый путь: {relative}")
    for parent in relative.parents:
        directory = root / parent
        if directory.is_symlink() or (directory.exists() and not directory.is_dir()):
            raise ValueError(f"Каталог не является обычным каталогом: {directory}")
    return root / relative


def atomic_copy(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        copy = Path(temp) / "file"
        shutil.copy2(source, copy, follow_symlinks=False)
        if not copy.is_symlink():
            with copy.open("rb") as stream:
                os.fsync(stream.fileno())
        os.replace(copy, destination)


def read_json(path, default):
    return json.loads(path.read_text()) if path.exists() else default


def write_json(path, value):
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as stream:
        temp = Path(stream.name)
        try:
            json.dump(value, stream, ensure_ascii=False, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)


def config_paths():
    for name in USER_FILES:
        source = CONFIGS / name
        paths = sorted(source.rglob("*")) if source.is_dir() else [source]
        for path in paths:
            if path.is_file() or path.is_symlink():
                yield path.relative_to(CONFIGS)


def legacy_matches(relative, current):
    if not current or "sha256" not in current:
        return False
    if not shutil.which("git"):
        return False
    for revision in LEGACY_REVISIONS:
        result = subprocess.run(
            ["git", "-C", str(ROOT), "show", f"{revision}:Configs/{relative}"],
            capture_output=True, check=False,
        )
        if result.returncode == 0 and hashlib.sha256(result.stdout).hexdigest() == current["sha256"]:
            return True
    return False


def install(home, backup_root, state, dry_run, replace):
    managed = read_json(state, {})
    changes = []
    for relative in config_paths():
        name = str(relative)
        source = CONFIGS / relative
        try:
            destination = safe_path(home, relative)
        except ValueError as exc:
            print(f"Пропущено: {exc}")
            continue
        before, after = fingerprint(destination), fingerprint(source)
        previous = managed.get(name)
        if before == after:
            managed[name] = after
            continue
        if before and ("unsupported" in before or
                       (before != previous and not replace and not legacy_matches(relative, before))):
            print(f"Конфликт, сохранён локальный файл: ~/{name}")
            continue
        print(f"{'Создать' if before is None else 'Обновить'} ~/{name}")
        changes.append({"path": name, "before": before, "after": after,
                        "previous": previous})
    if dry_run:
        return
    write_json(state, managed)
    if not changes:
        return

    backup_root.mkdir(parents=True, exist_ok=True, mode=0o700)
    backup = Path(tempfile.mkdtemp(prefix=datetime.now().strftime("%Y-%m-%d_%H-%M-%S_"),
                                    dir=backup_root))
    journal = backup / "manifest.json"
    entries = []
    write_json(journal, entries)
    print(f"Резервная копия: {backup}", flush=True)
    for entry in changes:
        name = entry["path"]
        destination = safe_path(home, name)
        if fingerprint(destination) != entry["before"]:
            print(f"Файл изменился во время установки, пропущен: ~/{name}")
            continue
        if entry["before"] is not None:
            atomic_copy(destination, safe_path(backup, name))
        entries.append(entry)
        # Persist the intent and old file before replacing the destination.
        write_json(journal, entries)
        atomic_copy(CONFIGS / name, destination)
        managed[name] = entry["after"]
        write_json(state, managed)


def restore(home, backup, state):
    managed = read_json(state, {})
    journal = backup / "manifest.json"
    if not journal.is_file():
        # Legacy copies had no list of newly created files. Restore missing
        # files and preserve differing current files for manual resolution.
        paths = [p for p in backup.rglob("*") if p.is_file() or p.is_symlink()]
        for source in paths:
            name = source.relative_to(backup)
            try:
                destination = safe_path(home, name)
            except ValueError as exc:
                print(f"Пропущено: {exc}")
                continue
            if not exists(destination):
                atomic_copy(source, destination)
                print(f"Восстановлен ~/{name}")
            elif fingerprint(source) != fingerprint(destination):
                print(f"Конфликт: ~/{name}, копия в {source}")
        return
    conflicts = 0
    for entry in reversed(read_json(journal, [])):
        name = entry["path"]
        try:
            destination = safe_path(home, name)
        except ValueError as exc:
            print(f"Пропущено: {exc}")
            conflicts += 1
            continue
        before, after = entry["before"], entry["after"]
        current = fingerprint(destination)
        if current == after:
            if before is None:
                destination.unlink()
            else:
                source = safe_path(backup, name)
                if fingerprint(source) != before:
                    print(f"Копия повреждена: {source}")
                    conflicts += 1
                    continue
                atomic_copy(source, destination)
            print(f"Восстановлен ~/{name}")
        elif current != before:
            print(f"Конфликт, сохранён текущий файл: ~/{name}")
            conflicts += 1
            continue
        if managed.get(name) == after:
            if entry["previous"] is None:
                managed.pop(name, None)
            else:
                managed[name] = entry["previous"]
            write_json(state, managed)
    if conflicts:
        print(f"Конфликтов: {conflicts}. Копия сохранена в {backup}.")
        return 1


@contextlib.contextmanager
def lock_state(state, dry_run):
    if dry_run:
        yield
        return
    state.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (state.parent / "configs.lock").open("a") as stream:
        fcntl.flock(stream, fcntl.LOCK_EX)
        yield


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["install", "restore"])
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--replace", action="store_true")
    parser.add_argument("--backup", type=Path)
    args = parser.parse_args()
    home = Path.home()
    state = home / ".local/state/arch-setup/managed.json"
    backup_root = Path(os.environ.get("BACKUP_DIR", home / ".config-backups"))
    if args.action == "restore" and (not args.backup or not args.backup.is_dir() or args.dry_run):
        parser.error("restore требует существующий --backup")
    with lock_state(state, args.dry_run):
        if args.action == "install":
            return install(home, backup_root, state, args.dry_run, args.replace)
        return restore(home, args.backup, state)


if __name__ == "__main__":
    raise SystemExit(main())
