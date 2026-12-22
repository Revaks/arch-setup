#!/usr/bin/env python3
#
# Перетаскивание края окна мышью, как resize_on_border в Hyprland.
#
# i3 не умеет менять размер окна перетаскиванием за край. Демон берёт Button1
# без модификаторов и смотрит, куда пришёлся клик:
#   * в пределах 3 px от края окна — тянет размер (grow/shrink через i3-msg);
#   * в любом другом месте — XAllowEvents(ReplayPointer), клик уходит приложению
#     ровно как обычно (кнопки, выделение текста, ссылки).
# Плавающие окна меняют размер и позицию напрямую, тайловые — через соседа,
# чтобы двигался именно тот край, который тянут.
#
import ctypes
import ctypes.util
import json
import os
import subprocess
import sys
import time

EDGE = 3          # зона захвата у края, px
STEP = 8          # минимум движения до команды i3, px
MIN_SIZE = 80     # не даём схлопнуть окно
CACHE_TTL = 0.25  # сколько секунд можно использовать дерево i3 без обновления

X11 = ctypes.CDLL(ctypes.util.find_library("X11") or "libX11.so.6")
X11.XOpenDisplay.restype = ctypes.c_void_p
X11.XOpenDisplay.argtypes = [ctypes.c_char_p]
X11.XDefaultRootWindow.restype = ctypes.c_ulong
X11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X11.XGrabButton.restype = ctypes.c_int
X11.XGrabButton.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong,
                            ctypes.c_int, ctypes.c_uint, ctypes.c_int, ctypes.c_int,
                            ctypes.c_ulong, ctypes.c_ulong]
X11.XAllowEvents.restype = ctypes.c_int
X11.XAllowEvents.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_ulong]
X11.XNextEvent.restype = ctypes.c_int
X11.XNextEvent.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
X11.XSync.restype = ctypes.c_int
X11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]

# Ошибку BadAccess при повторном захвате (второй экземпляр) гасим сами,
# иначе Xlib печатает стек и завершает процесс.
XErrorHandler = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
X11.XSetErrorHandler.restype = ctypes.c_void_p
X11.XSetErrorHandler.argtypes = [XErrorHandler]
_grab_failed = {"v": False}


def _on_x_error(_dpy, _ev):
    _grab_failed["v"] = True
    return 0


_error_handler = XErrorHandler(_on_x_error)

BUTTON_PRESS = 4
BUTTON_RELEASE = 5
MOTION = 6
REPLAY_POINTER = 2
ASYNC_POINTER = 0
GRAB_MODE_SYNC = 0
GRAB_MODE_ASYNC = 1
BUTTON_PRESS_MASK = 1 << 2
BUTTON_RELEASE_MASK = 1 << 3
BUTTON1_MOTION_MASK = 1 << 8


class XButtonEvent(ctypes.Structure):
    _fields_ = [
        ("type", ctypes.c_int),
        ("serial", ctypes.c_ulong),
        ("send_event", ctypes.c_int),
        ("display", ctypes.c_void_p),
        ("window", ctypes.c_ulong),
        ("root", ctypes.c_ulong),
        ("subwindow", ctypes.c_ulong),
        ("time", ctypes.c_ulong),
        ("x", ctypes.c_int),
        ("y", ctypes.c_int),
        ("x_root", ctypes.c_int),
        ("y_root", ctypes.c_int),
        ("state", ctypes.c_uint),
        ("button", ctypes.c_uint),
        ("same_screen", ctypes.c_int),
    ]


def log(msg):
    if os.environ.get("EDGE_RESIZE_DEBUG"):
        print(msg, file=sys.stderr, flush=True)


def i3_json(*args):
    # timeout: если i3 не отвечает, лучше вернуть клик приложению, чем заморозить
    # указатель (захват синхронный)
    out = subprocess.run(["i3-msg", "-t", *args], capture_output=True, text=True, timeout=1)
    return json.loads(out.stdout)


_cache = {"at": 0.0, "wins": []}


def visible_windows():
    """Окна с геометрией на видимых рабочих столах (для ресайза и соседей)."""
    now = time.monotonic()
    if now - _cache["at"] < CACHE_TTL:
        return _cache["wins"]

    visible = {w["name"] for w in i3_json("get_workspaces") if w.get("visible")}
    wins = []

    def walk(node, ws=None):
        if node.get("type") == "workspace":
            ws = node.get("name")
        if node.get("type") == "con" and node.get("window") and ws in visible:
            wins.append(node)
        for child in node.get("nodes", []) + node.get("floating_nodes", []):
            walk(child, ws)

    walk(i3_json("get_tree"))
    _cache.update(at=now, wins=wins)
    return wins


def session_locked():
    """Экран заблокирован? lock.sh пишет свой PID в файл на время блокировки."""
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "arch-setup-lock.pid")
    try:
        pid = int(open(path, encoding="utf-8").read().strip())
        os.kill(pid, 0)
        return True
    except Exception:
        return False


def i3(cmd):
    subprocess.run(["i3-msg", cmd], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                   timeout=1)


def overlaps(a0, a1, b0, b1):
    return min(a1, b1) - max(a0, b0)


def is_floating(win):
    # Значения i3: auto_on / user_on — плавающее, auto_off / user_off — тайловое.
    # «!= auto_off» ошибочно считал бы user_off (явный тайлинг) плавающим.
    return win.get("floating") in ("auto_on", "user_on")


class Drag:
    def __init__(self, win, edges, px, py):
        # con_id — идентификатор контейнера i3, а не X-окно: критерии i3 понимают
        # только его, поэтому команды resize идут по node["id"].
        self.id = win["id"]
        self.win = win["window"]
        self.rect = win["rect"]
        self.floating = is_floating(win)
        self.edges = edges          # множество из left/right/top/bottom
        self.w0, self.h0 = self.rect["width"], self.rect["height"]
        self.rx0, self.ry0 = self.rect["x"], self.rect["y"]
        self.last_x, self.last_y = px, py
        self.neighbor_left = None
        self.neighbor_top = None
        if not self.floating:
            self._find_neighbors()

    def _find_neighbors(self):
        r = self.rect
        for win in visible_windows():
            if win["window"] == self.win or is_floating(win):
                continue
            q = win["rect"]
            # сосед слева: его правый край у нашего левого (с учётом внутреннего отступа)
            if (abs((q["x"] + q["width"]) - (r["x"] - 4)) <= 8
                    and overlaps(q["y"], q["y"] + q["height"], r["y"], r["y"] + r["height"]) > r["height"] / 2):
                self.neighbor_left = win["id"]
            # сосед сверху: его нижний край у нашего верхнего
            if (abs((q["y"] + q["height"]) - (r["y"] - 4)) <= 8
                    and overlaps(q["x"], q["x"] + q["width"], r["x"], r["x"] + r["width"]) > r["width"] / 2):
                self.neighbor_top = win["id"]

    def apply(self, px, py):
        dx = px - self.last_x
        dy = py - self.last_y
        if abs(dx) < STEP and abs(dy) < STEP:
            return
        self.last_x += dx if abs(dx) >= STEP else 0
        self.last_y += dy if abs(dy) >= STEP else 0

        if self.floating:
            x, y, w, h = self.rx0, self.ry0, self.w0, self.h0
            if "left" in self.edges:
                x += dx
                w -= dx
            if "right" in self.edges:
                w += dx
            if "top" in self.edges:
                y += dy
                h -= dy
            if "bottom" in self.edges:
                h += dy
            if w < MIN_SIZE or h < MIN_SIZE:
                return
            i3(f'[con_id={self.id}] resize set width {w} px height {h} px, '
               f'move position {x} px {y} px')
            self.rx0, self.ry0 = x, y
            self.w0, self.h0 = w, h
            return

        # Тайловые окна: правый/нижний край — само окно, левый/верхний — сосед,
        # иначе i3 двигал бы противоположную границу.
        if "right" in self.edges and abs(dx) >= STEP:
            i3(f'[con_id={self.id}] resize {"grow" if dx > 0 else "shrink"} width {abs(dx)} px')
            self.w0 += dx
        if "bottom" in self.edges and abs(dy) >= STEP:
            i3(f'[con_id={self.id}] resize {"grow" if dy > 0 else "shrink"} height {abs(dy)} px')
            self.h0 += dy
        if "left" in self.edges and abs(dx) >= STEP and self.neighbor_left:
            # тянем левый край влево — сосед слева сужается, вправо — расширяется
            i3(f'[con_id={self.neighbor_left}] resize {"shrink" if dx < 0 else "grow"} width {abs(dx)} px')
            self.w0 -= dx
        if "top" in self.edges and abs(dy) >= STEP and self.neighbor_top:
            i3(f'[con_id={self.neighbor_top}] resize {"shrink" if dy < 0 else "grow"} height {abs(dy)} px')
            self.h0 -= dy


def pick(px, py):
    best = None
    for win in visible_windows():
        r = win["rect"]
        if not (r["x"] - EDGE <= px <= r["x"] + r["width"] + EDGE - 1 and
                r["y"] - EDGE <= py <= r["y"] + r["height"] + EDGE - 1):
            continue
        area = r["width"] * r["height"]
        if best is None or area < best[0]:
            best = (area, win)
    if best is None:
        return None
    win = best[1]
    r = win["rect"]
    edges = set()
    if abs(px - r["x"]) <= EDGE:
        edges.add("left")
    if abs(px - (r["x"] + r["width"] - 1)) <= EDGE:
        edges.add("right")
    if abs(py - r["y"]) <= EDGE:
        edges.add("top")
    if abs(py - (r["y"] + r["height"] - 1)) <= EDGE:
        edges.add("bottom")
    return (win, edges) if edges else None


def main():
    display = os.environ.get("DISPLAY", ":0")
    dpy = X11.XOpenDisplay(display.encode())
    if not dpy:
        sys.exit(1)
    root = X11.XDefaultRootWindow(dpy)

    X11.XSetErrorHandler(_error_handler)
    rc = X11.XGrabButton(dpy, 1, 0, root, 0,
                         BUTTON_PRESS_MASK | BUTTON_RELEASE_MASK | BUTTON1_MOTION_MASK,
                         # pointer_mode = sync: только так XAllowEvents(ReplayPointer)
                         # может вернуть клик приложению; после начала ресайза
                         # отпускаем указатель в AsyncPointer.
                         GRAB_MODE_SYNC, GRAB_MODE_ASYNC, 0, 0)
    X11.XSync(dpy, 0)
    if rc != 1 or _grab_failed["v"]:
        log("Button1 уже занят — похоже, работает другой экземпляр")
        sys.exit(0)
    log("готов")

    buf = ctypes.create_string_buffer(192)
    drag = None
    while True:
        X11.XNextEvent(dpy, buf)
        ev = XButtonEvent.from_buffer(buf)
        if ev.type == BUTTON_PRESS:
            # перед каждым нажатием читаем дерево заново: окно могли только что
            # сделать плавающим или закрыть
            _cache["at"] = 0.0
            hit = None
            try:
                hit = pick(ev.x_root, ev.y_root)
            except Exception as exc:  # любая ошибка — не мешаем клику
                log(f"pick: {exc}")
            if hit is None or session_locked():
                log(f"replay {ev.x_root},{ev.y_root}")
                X11.XAllowEvents(dpy, REPLAY_POINTER, 0)
                X11.XSync(dpy, 0)
                drag = None
                continue
            win, edges = hit
            drag = Drag(win, edges, ev.x_root, ev.y_root)
            X11.XAllowEvents(dpy, ASYNC_POINTER, 0)
            log(f"drag con={win['id']} win={win['window']} {sorted(edges)} float={drag.floating}")
        elif ev.type == MOTION and drag is not None:
            try:
                drag.apply(ev.x_root, ev.y_root)
            except Exception as exc:
                log(f"apply: {exc}")
        elif ev.type == BUTTON_RELEASE:
            if drag is not None:
                log("release")
            drag = None


if __name__ == "__main__":
    main()
