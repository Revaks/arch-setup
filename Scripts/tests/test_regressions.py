#!/usr/bin/env python3
"""Installer and desktop regressions; no package, service or session changes."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
BIN = ROOT / "Configs/.config/bin"


class IsolatedTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / "home"
        self.home.mkdir()
        self.stubs = self.root / "bin"
        self.stubs.mkdir()
        self.trace = self.root / "trace"
        self.trace.touch()
        self.env = {
            "PATH": f"{self.stubs}:/usr/bin:/bin",
            "HOME": str(self.home),
            "USER": "test",
            "LANG": "C.UTF-8",
            "TRACE": str(self.trace),
            "XDG_SESSION_TYPE": "x11",
            "DISPLAY": ":arch-setup-test",
            "XDG_RUNTIME_DIR": str(self.root / "runtime"),
        }
        Path(self.env["XDG_RUNTIME_DIR"]).mkdir()
        for cmd in ("sudo", "pacman", "yay", "curl", "git", "gsettings", "nwg-look",
                    "notify-send", "feh", "awww", "hyprctl", "dunstctl", "swaync-client",
                    "xrdb", "i3-msg", "polybar-msg", "vicinae", "pkill", "pgrep"):
            self.stub(cmd, f'printf "{cmd} %s\\n" "$*" >>"$TRACE"\nexit 1')
        self.stub("sudo", 'printf "sudo %s\\n" "$*" >>"$TRACE"')
        self.stub("lspci", 'echo "NVIDIA test hardware"')
        self.stub("systemctl", '''
printf "systemctl %s\\n" "$*" >>"$TRACE"
case "$*" in
    "--user show-environment"|"--user daemon-reload") exit 0 ;;
    "--user enable --now "*) test -f "$HOME/.config/systemd/user/$4" ;;
    *) exit 1 ;;
esac
''')

    def stub(self, name, body):
        path = self.stubs / name
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o700)

    def invoke(self, script, *args, check=True, input=None, env=None):
        result = subprocess.run([str(script), *args], env=env or self.env,
                                input=input, capture_output=True, text=True,
                                cwd=self.home, timeout=30)
        if check:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def installer(self, *args, **kwargs):
        return self.invoke(ROOT / "Scripts/install.sh", "--profile", "desktop",
                           "--yes", *args, **kwargs)

    def test_configs_and_restore(self):
        config = self.home / ".config"
        for name in ("bin/.env", "arch-setup/backup.env", "kitty/local.conf",
                     "gtk-3.0/bookmarks", "systemd/user/local.service"):
            path = config / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("test data")
        local = config / "kitty/kitty.conf"
        local.write_text("local version")
        output = self.installer("--only", "configs").stdout
        self.assertIn("Конфликт", output)
        self.assertEqual(local.read_text(), "local version")
        self.installer("--only", "configs", "--replace-configs")
        self.assertIn("window_padding_width 8", local.read_text())
        backup = max((self.home / ".config-backups").iterdir(), key=lambda p: p.stat().st_mtime_ns)
        self.installer("--only", "configs")
        self.assertEqual(len(list((self.home / ".config-backups").iterdir())), 2)
        after = config / "kitty/after.conf"
        after.touch()
        self.invoke(ROOT / "Scripts/restore.sh", str(backup), input="y\n")
        self.assertEqual(local.read_text(), "local version")
        self.assertTrue(after.exists())
        self.assertTrue((config / "bin/.env").exists())
        self.assertTrue((config / "arch-setup/backup.env").exists())
        older = min((self.home / ".config-backups").iterdir(), key=lambda p: p.stat().st_mtime_ns)
        self.invoke(ROOT / "Scripts/restore.sh", str(older), input="y\n")
        self.assertFalse((config / "waybar/config.jsonc").exists())
        self.assertTrue(after.exists())

    def test_restore_keeps_modified_file(self):
        self.installer("--only", "configs")
        backup = next((self.home / ".config-backups").iterdir())
        path = self.home / ".config/kitty/kitty.conf"
        path.write_text("edited after install")
        result = self.invoke(ROOT / "Scripts/restore.sh", str(backup), input="y\n", check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(path.read_text(), "edited after install")

    def test_user_units_installed_before_activation(self):
        self.installer("--only", "services,configs")
        trace = self.trace.read_text()
        self.assertIn("systemctl --user daemon-reload", trace)
        self.assertIn("systemctl --user enable --now arch-setup-update-check.timer", trace)
        self.assertNotIn("enable --now sshd", trace)
        self.assertNotIn("usermod", trace)

    def test_package_plan_and_dry_run(self):
        output = self.installer("--dry-run", "--only", "packages,configs,theme,yay",
                                "--with", "devops-aur", "--skip-group", "hardware-nvidia").stdout
        self.assertIn("AUR · devops-aur", output)
        self.assertNotIn("репозитории · devops-aur", output)
        self.assertNotIn("репозитории · hardware-nvidia", output)
        self.assertIn("yay -S", output)
        self.assertEqual(list(self.home.iterdir()), [])
        self.assertNotIn("sudo ", self.trace.read_text())
        self.assertNotIn("curl ", self.trace.read_text())
        result = self.invoke(ROOT / "install.sh", "--dry-run", "--profile", "desktop")
        self.assertIn("План загрузки", result.stdout)
        self.assertNotIn("git ", self.trace.read_text().split("curl ")[0].replace("git show", ""))
        server = self.invoke(ROOT / "Scripts/install.sh", "--profile", "server-core",
                             "--yes", "--only", "packages", "--dry-run").stdout
        self.assertNotIn("репозитории · x11", server)
        remote = self.invoke(ROOT / "Scripts/install.sh", "--profile", "server-core", "--with",
                             "remote-x11", "--yes", "--only", "packages", "--dry-run").stdout
        self.assertIn("kitty", remote)
        self.assertIn("matugen-bin", remote)
        self.assertIn("xrdp", remote)
        splash = self.installer("--with", "boot-splash", "--only", "packages", "--dry-run").stdout
        self.assertIn("репозитории · boot-splash", splash)
        self.assertIn("plymouth", splash)

    def test_missing_sensors(self):
        for command in ("sensors", "asusctl", "brightnessctl"):
            self.stub(command, "exit 1")
        for script in ("cpu-info.sh", "asus-profile.sh", "brightness-control.sh"):
            output = self.invoke(BIN / script).stdout
            self.assertEqual(json.loads(output)["text"], "")
        self.stub("brightnessctl", 'echo "panel,backlight,155,62%,250"')
        self.assertIn("62%", json.loads(self.invoke(BIN / "brightness-control.sh").stdout)["text"])

    def test_panel_modes_and_narrow_output(self):
        config = self.home / ".config"
        shutil.copytree(ROOT / "Configs/.config", config)
        self.stub("hyprctl", '''echo '[{"width":1366,"scale":1}]' ''')
        self.stub("waybar", 'printf "%s\\n" "$*" >>"$TRACE"')
        env = dict(self.env, XDG_SESSION_TYPE="wayland", WAYLAND_DISPLAY="wayland-test")
        env.pop("DISPLAY", None)
        self.invoke(config / "bin/panel-mode.sh", "monitoring", env=env)
        self.assertEqual(self.invoke(config / "bin/panel-mode.sh", "--get", env=env).stdout.strip(), "monitoring")
        self.invoke(config / "bin/waybar-launch.sh", env=env)
        generated = next(Path(env["XDG_RUNTIME_DIR"]).glob("arch-setup-*/waybar.json"))
        bar = json.loads(generated.read_text())
        self.assertIn("custom/cpu", bar["modules-center"])
        self.assertEqual(bar["hyprland/workspaces"]["format"], "{name}")
        self.assertIn("custom/notifications", bar["modules-right"])
        self.assertNotIn("network", bar["modules-center"])
        self.assertNotIn("hyprland/window", bar["modules-left"])
        self.assertIn("privacy", bar["modules-right"])
        self.assertIn("custom/record", bar["modules-right"])
        self.stub("hyprctl", '''echo '[{"width":2560,"scale":1.25}]' ''')
        self.invoke(config / "bin/waybar-launch.sh", env=env)
        wide = json.loads(generated.read_text())
        self.assertIn("network", wide["modules-center"])
        self.assertIn("{windows}", wide["hyprland/workspaces"]["format"])
        self.invoke(config / "bin/panel-mode.sh", "work", env=env)
        self.invoke(config / "bin/waybar-launch.sh", env=env)
        bar = json.loads(generated.read_text())
        self.assertEqual(bar["modules-center"], ["clock#date", "clock#time"])

    def test_theme_transaction(self):
        config = self.home / ".config"
        shutil.copytree(ROOT / "Configs/.config", config)
        (self.home / ".cache").mkdir()
        wallpaper = ROOT / "docs/wallpapers/arch-setup-dark.png"
        original = self.home / ".cache/current_wallpaper"
        original.write_text(str(wallpaper) + "\n")
        lock = self.home / ".cache/lock_background"
        lock.write_text("previous lock")
        palette = config / "polybar/colors.ini"
        previous = palette.read_bytes()
        self.stub("matugen", "exit 1")
        self.invoke(config / "bin/theme-apply.py", str(wallpaper), check=False)
        self.assertEqual(palette.read_bytes(), previous)
        self.assertEqual(lock.read_text(), "previous lock")
        if Path("/usr/bin/matugen").exists():
            (self.stubs / "matugen").unlink()
            # Generation succeeds but setting the wallpaper fails: roll back.
            result = self.invoke(config / "bin/theme-apply.py", str(wallpaper), check=False)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(palette.read_bytes(), previous)
            self.assertEqual(lock.read_text(), "previous lock")
            self.stub("feh", "exit 0")
            self.invoke(config / "bin/theme-apply.py", str(wallpaper))
            self.assertIn("active-text", palette.read_text())
            self.assertIn("wl-button-hover", (config / "wlogout/colors.css").read_text())
            self.assertIn("background:", (config / "rofi/colors.rasi").read_text())
            self.assertEqual(lock.read_bytes(), wallpaper.read_bytes())
            # Mode/accent updates reuse the selected wallpaper and render real Matugen outputs.
            self.invoke(config / "bin/theme-apply.py", "--mode", "light", "--accent", "arch")
            preferences = json.loads(self.invoke(config / "bin/theme-apply.py", "--preferences").stdout)
            self.assertEqual(preferences, {"mode": "light", "accent": "arch"})
            self.assertIn("gtk-application-prefer-dark-theme=0", (config / "gtk-3.0/settings.ini").read_text())
            self.assertEqual(original.read_text().strip(), str(wallpaper))
            self.stub("matugen", "exit 1")
            result = self.invoke(config / "bin/theme-apply.py", "--mode", "dark", check=False)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(json.loads(self.invoke(config / "bin/theme-apply.py", "--preferences").stdout), preferences)


if __name__ == "__main__":
    unittest.main()
