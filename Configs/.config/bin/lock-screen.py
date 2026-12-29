#!/usr/bin/env python3
#
# Экран блокировки X11 в стиле hyprlock: размытые обои, время и дата, поле пароля,
# кнопки питания (сон, выключение, перезагрузка) и заряд батареи.
#
# Аутентификация — PAM (pam_unix, без faillock). Запускается из lock.sh; если GTK
# или PAM недоступны, lock.sh откатывается на i3lock.
#
import ctypes
import ctypes.util
import os
import subprocess
import sys
import threading
from datetime import datetime

try:
    import gi
    gi.require_version("Gtk", "3.0")
    gi.require_version("Gdk", "3.0")
    gi.require_version("GdkPixbuf", "2.0")
    gi.require_version("Pango", "1.0")
    from gi.repository import Gdk, GdkPixbuf, GLib, Gtk, Pango
except (ImportError, ValueError):
    sys.exit(2)

USER = os.environ.get("LOCK_USER") or os.environ.get("USER", "")
BACKGROUND = os.environ.get("LOCK_BACKGROUND", "")
PAM_SERVICE = os.environ.get("LOCK_PAM_SERVICE", "arch-setup-lock")
DRY_RUN = os.environ.get("ARCH_SETUP_LOCK_DRY_RUN") == "1"

# ───────────────────────── PAM ─────────────────────────
PAM_PROMPT_ECHO_OFF = 1
PAM_PROMPT_ECHO_ON = 2
PAM_SUCCESS = 0

try:
    libpam = ctypes.CDLL(ctypes.util.find_library("pam") or "libpam.so.0")
    libc = ctypes.CDLL(None)
except OSError:
    sys.exit(2)


class PamMessage(ctypes.Structure):
    _fields_ = [("msg_style", ctypes.c_int), ("msg", ctypes.c_char_p)]


class PamResponse(ctypes.Structure):
    _fields_ = [("resp", ctypes.c_char_p), ("resp_retcode", ctypes.c_int)]


PamConvFunc = ctypes.CFUNCTYPE(
    ctypes.c_int,
    ctypes.c_int,
    ctypes.POINTER(ctypes.POINTER(PamMessage)),
    ctypes.POINTER(ctypes.POINTER(PamResponse)),
    ctypes.c_void_p,
)


class PamConv(ctypes.Structure):
    _fields_ = [("conv", PamConvFunc), ("appdata_ptr", ctypes.c_void_p)]


libpam.pam_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.POINTER(PamConv), ctypes.POINTER(ctypes.c_void_p)]
libpam.pam_authenticate.argtypes = [ctypes.c_void_p, ctypes.c_int]
libpam.pam_end.argtypes = [ctypes.c_void_p, ctypes.c_int]
libc.calloc.restype = ctypes.c_void_p
libc.calloc.argtypes = [ctypes.c_size_t, ctypes.c_size_t]
libc.strdup.restype = ctypes.c_void_p
libc.strdup.argtypes = [ctypes.c_char_p]


def authenticate(password: str) -> bool:
    """Проверить пароль через PAM. Пароль не покидает процесс и не логируется."""
    secret = password.encode()
    keep = {}

    def conversation(num_msg, msg, resp, _data):
        responses = libc.calloc(num_msg, ctypes.sizeof(PamResponse))
        for i in range(num_msg):
            style = msg[i].contents.msg_style
            if style == PAM_PROMPT_ECHO_OFF:
                text = secret
            elif style == PAM_PROMPT_ECHO_ON:
                text = USER.encode()
            else:
                text = b""
            ctypes.cast(responses, ctypes.POINTER(PamResponse))[i].resp = ctypes.cast(libc.strdup(text), ctypes.c_char_p)
            ctypes.cast(responses, ctypes.POINTER(PamResponse))[i].resp_retcode = 0
        keep["responses"] = responses
        resp[0] = ctypes.cast(responses, ctypes.POINTER(PamResponse))
        return 0

    callback = PamConvFunc(conversation)
    conv = PamConv(callback, None)
    handle = ctypes.c_void_p()
    if libpam.pam_start(PAM_SERVICE.encode(), USER.encode(), ctypes.byref(conv), ctypes.byref(handle)) != PAM_SUCCESS:
        return False
    try:
        return libpam.pam_authenticate(handle, 0) == PAM_SUCCESS
    finally:
        libpam.pam_end(handle, PAM_SUCCESS)


# ───────────────────────── Интерфейс ─────────────────────────
CSS = b"""
window, #root { background-color: #141314; }
label.clock { font-family: "Inter Display"; font-size: 112px; font-weight: 700; color: #f5f5f5; }
label.brand { font-family: "JetBrainsMono Nerd Font"; font-size: 48px; color: #1793d1; }
label.date { font-family: "Inter Display"; font-size: 21px; color: rgba(240,240,240,0.85); }
box.userbox { background-color: rgba(255,255,255,0.10); border-radius: 16px; }
label.user { font-family: "JetBrainsMono Nerd Font"; font-size: 18px; color: rgba(231,231,231,0.85); }
entry.password {
    background-color: rgba(255,255,255,0.10);
    border: 2px solid rgba(255,255,255,0.22);
    border-radius: 16px;
    color: #e6e1e3;
    caret-color: #ffffff;
    font-family: "Inter Display"; font-size: 18px;
    padding: 0 22px;
}
entry.password:focus { border-color: rgba(255,255,255,0.55); }
label.placeholder { color: rgba(230,225,227,0.48); font-family: "Inter Display"; font-size: 18px; }
label.error { color: #ffb4ab; font-family: "Inter Display"; font-size: 15px; }
button.power {
    background: transparent; border: none; box-shadow: none;
    color: rgba(255,255,255,0.6); font-family: "JetBrainsMono Nerd Font"; font-size: 42px;
    padding: 0 18px;
}
button.power:hover { color: #ffffff; }
label.battery { color: rgba(227,227,227,0.7); font-family: "JetBrainsMono Nerd Font"; font-size: 16px; }
"""


class LockScreen(Gtk.Window):
    def __init__(self):
        super().__init__(type=Gtk.WindowType.TOPLEVEL)
        self.set_wmclass("arch-setup-lock", "arch-setup-lock")
        self.set_decorated(False)
        self.set_keep_above(True)
        self.set_skip_taskbar_hint(True)
        self.set_skip_pager_hint(True)
        self.set_resizable(False)
        self.connect("delete-event", lambda *_: True)  # закрыть можно только паролем
        self.connect("realize", self._on_realize)

        display = Gdk.Display.get_default()
        monitor = display.get_primary_monitor() or display.get_monitor(0)
        geo = monitor.get_geometry()
        self.set_default_size(geo.width, geo.height)
        self.move(geo.x, geo.y)

        root = Gtk.Overlay()
        root.set_name("root")
        self.add(root)

        if BACKGROUND and os.path.isfile(BACKGROUND):
            try:
                pixbuf = GdkPixbuf.Pixbuf.new_from_file_at_scale(BACKGROUND, geo.width, geo.height, False)
                root.add(Gtk.Image.new_from_pixbuf(pixbuf))
            except GLib.Error:
                pass

        center = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        center.set_halign(Gtk.Align.CENTER)
        center.set_valign(Gtk.Align.CENTER)

        brand = Gtk.Label(label="󰣇")
        brand.get_style_context().add_class("brand")
        center.pack_start(brand, False, False, 8)

        self.date = Gtk.Label()
        self.date.get_style_context().add_class("date")
        center.pack_start(self.date, False, False, 0)

        self.clock = Gtk.Label()
        self.clock.get_style_context().add_class("clock")
        center.pack_start(self.clock, False, False, 8)

        spacer = Gtk.Box()
        spacer.set_size_request(1, 44)
        center.pack_start(spacer, False, False, 0)

        userbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        userbox.get_style_context().add_class("userbox")
        userbox.set_size_request(300, 60)
        userbox.set_halign(Gtk.Align.CENTER)
        user = Gtk.Label(label="󰑓    " + USER)
        user.get_style_context().add_class("user")
        userbox.pack_start(user, True, True, 0)
        center.pack_start(userbox, False, False, 6)

        self.entry = Gtk.Entry()
        self.entry.get_style_context().add_class("password")
        self.entry.set_size_request(300, 60)
        self.entry.set_alignment(0.5)
        self.entry.set_visibility(False)
        self.entry.set_invisible_char("●")
        self.entry.set_input_purpose(Gtk.InputPurpose.PASSWORD)
        self.entry.connect("activate", self._submit)

        # GTK скрывает свой placeholder при фокусе. Рисуем подпись отдельным слоем:
        # она видна, пока поле пустое, и исчезает при первом символе.
        field = Gtk.Overlay()
        field.set_size_request(300, 60)
        field.set_halign(Gtk.Align.CENTER)
        field.add(self.entry)
        self.placeholder = Gtk.Label(label="Пароль")
        self.placeholder.get_style_context().add_class("placeholder")
        self.placeholder.set_size_request(300, 60)
        self.placeholder.set_xalign(0.5)
        self.placeholder.set_ellipsize(Pango.EllipsizeMode.NONE)
        self.placeholder.set_halign(Gtk.Align.CENTER)
        self.placeholder.set_valign(Gtk.Align.CENTER)
        self.placeholder.set_can_focus(False)
        field.add_overlay(self.placeholder)
        self.entry.connect("changed", self._update_placeholder)
        center.pack_start(field, False, False, 8)

        self.error = Gtk.Label(label="")
        self.error.get_style_context().add_class("error")
        self.error.set_size_request(300, 24)
        center.pack_start(self.error, False, False, 4)

        self.layout = Gtk.Label()
        self.layout.get_style_context().add_class("battery")
        self.layout.set_halign(Gtk.Align.END)
        self.layout.set_valign(Gtk.Align.START)
        self.layout.set_margin_end(30)
        self.layout.set_margin_top(22)
        root.add_overlay(self.layout)
        root.add_overlay(center)

        # Кнопки питания внизу: сон, выключение, перезагрузка
        power = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=26)
        power.set_halign(Gtk.Align.CENTER)
        power.set_valign(Gtk.Align.END)
        power.set_margin_bottom(56)
        for icon, tip, action in (
            ("󰤄", "Сон", ("systemctl", "suspend")),
            ("󰐥", "Выключить", ("systemctl", "poweroff")),
            ("󰜉", "Перезагрузить", ("systemctl", "reboot")),
        ):
            button = Gtk.Button(label=icon)
            button.get_style_context().add_class("power")
            button.set_tooltip_text(tip)
            button.set_relief(Gtk.ReliefStyle.NONE)
            button.set_focus_on_click(False)
            button.connect("clicked", self._power, action)
            power.pack_start(button, False, False, 0)
        root.add_overlay(power)

        battery = Gtk.Label(label="")
        battery.get_style_context().add_class("battery")
        battery.set_halign(Gtk.Align.END)
        battery.set_valign(Gtk.Align.END)
        battery.set_margin_end(30)
        battery.set_margin_bottom(22)
        root.add_overlay(battery)
        self.battery = battery

        provider = Gtk.CssProvider()
        provider.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        self._update_clock()
        GLib.timeout_add_seconds(1, self._update_clock)
        GLib.timeout_add_seconds(30, self._update_battery)

    # окно не должно попадать под управление WM и обязано быть поверх панели
    def _on_realize(self, widget):
        window = widget.get_window()
        if window is not None:
            window.set_override_redirect(True)

    def _update_clock(self):
        now = datetime.now()
        self.clock.set_text(now.strftime("%H:%M"))
        try:
            layout = subprocess.check_output(["xkb-switch"], text=True).strip().upper()
            layout = "EN" if layout == "US" else layout
        except (OSError, subprocess.SubprocessError):
            layout = ""
        keymap = Gdk.Keymap.get_for_display(Gdk.Display.get_default())
        self.layout.set_text(layout + ("  CAPS" if keymap.get_caps_lock_state() else ""))
        self.date.set_text(now.strftime("%A, %d %B"))
        self._update_battery()
        return True

    def _update_battery(self):
        for name in ("BAT0", "BAT1", "BAT2"):
            path = f"/sys/class/power_supply/{name}/capacity"
            try:
                capacity = int(open(path, encoding="utf-8").read().strip())
            except (OSError, ValueError):
                continue
            self.battery.set_text(f"󰁹 {capacity}%")
            return
        self.battery.set_text("")

    def _update_placeholder(self, *_args):
        self.placeholder.set_visible(not self.entry.get_text())

    def _submit(self, _entry):
        password = self.entry.get_text()
        if not password:
            return
        self.entry.set_sensitive(False)
        self.error.set_text("")
        threading.Thread(target=self._authenticate, args=(password,), daemon=True).start()

    def _authenticate(self, password):
        ok = authenticate(password)
        GLib.idle_add(self._auth_done, ok)

    def _auth_done(self, ok):
        if ok:
            self._unlock()
        else:
            self.error.set_text("Неверный пароль")
            self.entry.set_text("")
            self.entry.set_sensitive(True)
            self.entry.grab_focus()
        return False

    def _unlock(self):
        seat = Gdk.Display.get_default().get_default_seat()
        seat.ungrab()
        Gtk.main_quit()

    def _power(self, _button, command):
        if DRY_RUN:
            self.error.set_text(" ".join(command) + " (dry run)")
            return
        try:
            subprocess.Popen(command)
        except OSError as exc:
            self.error.set_text(str(exc))

    def run(self):
        # The GTK surface is intended for a single monitor. Use i3lock on
        # multi-monitor setups; it covers the complete X screen.
        display = Gdk.Display.get_default()
        if display.get_n_monitors() != 1:
            sys.exit(3)
        geometry = display.get_monitor(0).get_geometry()
        screen = display.get_default_screen()
        if not DRY_RUN and (geometry.x != 0 or geometry.y != 0
                            or geometry.width != screen.get_width()
                            or geometry.height != screen.get_height()):
            sys.exit(3)
        self.show_all()
        self.entry.grab_focus()
        seat = Gdk.Display.get_default().get_default_seat()
        status = seat.grab(self.get_window(), Gdk.SeatCapabilities.ALL, False, None, None, None)
        if status != Gdk.GrabStatus.SUCCESS:
            self.destroy()
            sys.exit(3)
        Gtk.main()


if __name__ == "__main__":
    LockScreen().run()
