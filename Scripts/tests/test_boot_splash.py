#!/usr/bin/env python3
"""Exercise the boot-splash transaction against temporary, synthetic boot files."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class BootSplashTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.fake = self.root / "system"
        self.fake.mkdir()
        self.repo = self.root / "repo"
        (self.repo / "Scripts").mkdir(parents=True)
        shutil.copytree(ROOT / "Configs/boot-splash", self.repo / "Configs/boot-splash")
        # Only the test copy targets the synthetic filesystem. No production
        # root override or privilege bypass is exposed by the installer.
        script = (ROOT / "Scripts/boot-splash.sh").read_text()
        prefixes = ("/etc/", "/boot/", "/usr/share/plymouth/", "/usr/share/pixmaps/",
                    "/usr/lib/initcpio/", "/var/lib/arch-setup/", "/var/lib/pacman/",
                    "/run/lock")
        for prefix in prefixes:
            script = script.replace(prefix, str(self.fake) + prefix)
        # df uses the boot directory without a trailing slash.
        script = script.replace("df -PB1 /boot", f"df -PB1 {self.fake}/boot")
        script = script.replace("if (( EUID != 0 )); then", "if false; then")
        self.script = self.repo / "Scripts/boot-splash.sh"
        self.script.write_text(script)
        self.script.chmod(0o700)

        def put(name, value):
            file = self.fake / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(value)
            return file

        self.image = put("boot/initramfs-linux.img", "old initramfs")
        self.grub = put("boot/grub/grub.cfg", "menuentry 'Arch Linux' {\n linux /vmlinuz-linux quiet\n}\n")
        self.original_grub = self.grub.read_bytes()
        self.plymouth_conf = put("etc/plymouth/plymouthd.conf", "[Daemon]\nTheme=bgrt\n")
        put("etc/mkinitcpio.conf", "HOOKS=(base systemd autodetect kms keyboard block filesystems fsck)\n")
        put("etc/mkinitcpio.d/linux.preset", f'PRESETS=(default)\ndefault_image="{self.image}"\n')
        put("usr/share/plymouth/themes/spinner/spinner.plymouth", "spinner")
        put("usr/share/plymouth/themes/spinner/throbber-0001.png", "spinner image")
        put("usr/share/plymouth/themes/spinner/watermark.png", "old logo")
        put("usr/share/plymouth/themes/bgrt/bgrt.plymouth", "bgrt")
        put("usr/share/pixmaps/archlinux-logo.png", "official logo")
        put("usr/lib/initcpio/install/plymouth", "hook")

        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.env = dict(PATH=f"{self.bin}:/usr/bin:/bin", LANG="C.UTF-8",
                        FAKE_ROOT=str(self.fake), HOME=str(self.root))
        self.stub("pacman", "exit 0")
        self.stub("findmnt", "exit 1")
        self.stub("mkinitcpio", '''
echo rebuilt >"$FAKE_ROOT/boot/initramfs-linux.img"
[ "${FAIL_BUILD:-0}" = 0 ]
''')
        self.stub("lsinitcpio", '''
printf '%s\n' usr/share/plymouth/themes/arch-setup/watermark.png usr/lib/plymouth/two-step.so
''')
        self.stub("grub-mkconfig", '''
[ "$1" = -o ] || exit 1
args="quiet"
[ ! -f "$FAKE_ROOT/etc/default/grub.d/99-arch-setup-plymouth.cfg" ] || args="$args splash"
if [ "${FAIL_MENU:-0}" = 1 ]; then title="Different"; else title="Arch Linux"; fi
printf "menuentry '%s' {\\n linux /vmlinuz-linux %s\\n}\\n" "$title" "$args" >"$2"
''')
        self.stub("grub-script-check", "exit 0")
        self.stub("plymouth-set-default-theme", '''
config="$FAKE_ROOT/etc/plymouth/plymouthd.conf"
case "${1:-}" in
    "") sed -n 's/^Theme=//p' "$config" ;;
    --reset) printf '[Daemon]\\nTheme=bgrt\\n' >"$config" ;;
    *) printf '[Daemon]\\nTheme=%s\\n' "$1" >"$config" ;;
esac
''')

    def stub(self, name, body):
        file = self.bin / name
        file.write_text("#!/bin/bash\n" + body + "\n")
        file.chmod(0o700)

    def invoke(self, action, **extra):
        result = subprocess.run([self.script, action], env=dict(self.env, **extra),
                                capture_output=True, text=True, timeout=30)
        return result

    def assert_original(self):
        self.assertEqual(self.image.read_text(), "old initramfs")
        self.assertEqual(self.grub.read_bytes(), self.original_grub)
        self.assertIn("Theme=bgrt", self.plymouth_conf.read_text())
        self.assertFalse((self.fake / "etc/mkinitcpio.conf.d/99-arch-setup-plymouth.conf").exists())
        self.assertFalse((self.fake / "etc/default/grub.d/99-arch-setup-plymouth.cfg").exists())
        self.assertFalse((self.fake / "usr/share/plymouth/themes/arch-setup").exists())

    def test_enable_and_disable(self):
        result = self.invoke("--enable")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Theme=arch-setup", self.plymouth_conf.read_text())
        self.assertIn("quiet splash", self.grub.read_text())
        self.assertEqual((self.fake / "usr/share/plymouth/themes/arch-setup/watermark.png").read_text(), "official logo")
        result = self.invoke("--enable")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        result = self.invoke("--disable")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Theme=bgrt", self.plymouth_conf.read_text())
        self.assertNotIn("splash", self.grub.read_text())

    def test_rollback_failed_initramfs(self):
        result = self.invoke("--enable", FAIL_BUILD="1")
        self.assertNotEqual(result.returncode, 0)
        self.assert_original()

    def test_rollback_changed_grub_menu(self):
        result = self.invoke("--enable", FAIL_MENU="1")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assert_original()

    def test_hooks_and_kernel_options(self):
        hook = ROOT / "Configs/boot-splash/mkinitcpio.conf"
        grub = ROOT / "Configs/boot-splash/grub.cfg"
        for hooks, expected in [
            ("base systemd kms keyboard block sd-encrypt filesystems fsck",
             "base systemd kms keyboard block plymouth sd-encrypt filesystems fsck"),
            ("base udev kms keyboard block encrypt filesystems fsck",
             "base udev kms keyboard block plymouth encrypt filesystems fsck"),
        ]:
            result = subprocess.check_output(
                ["bash", "-c", f'HOOKS=({hooks}); source "$1"; source "$1"; echo "${{HOOKS[*]}}"',
                 "_", str(hook)], text=True,
            ).strip()
            self.assertEqual(result, expected)
        result = subprocess.check_output(
            ["bash", "-c", 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 quiet rootwait"; '
             'source "$1"; source "$1"; echo "$GRUB_CMDLINE_LINUX_DEFAULT"',
             "_", str(grub)], text=True,
        ).strip()
        self.assertEqual(result, "loglevel=3 quiet rootwait splash")


if __name__ == "__main__":
    unittest.main()
