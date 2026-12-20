"""Checks the running bar (autoHide on) from the outside with windows of its own: real mouse moves and clicks.
Run while the bar runs: .venv\\Scripts\\python.exe -X utf8 -I tests\\live_check.py [--quit]
Takes over the mouse for a few seconds and returns the cursor. Writes tests/live-*.png."""
import ctypes as C
import sys
from ctypes import wintypes as W
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "app"))

from PySide6.QtCore import Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QLabel

import win32 as w

u = w.user32
u.WindowFromPoint.restype, u.WindowFromPoint.argtypes = W.HWND, [W.POINT]

app = QApplication([])
u.FindWindowExW.restype, u.FindWindowExW.argtypes = W.HWND, [W.HWND, W.HWND, W.LPCWSTR, W.LPCWSTR]
primary = w.MonitorFromPoint(W.POINT(1, 1), 2)
bar = u.FindWindowExW(None, None, None, "Svec Studio Taskbar")
while bar and w.monitor_of(bar) != primary:  # there is a bar on every screen
    bar = u.FindWindowExW(None, bar, None, "Svec Studio Taskbar")
assert bar, "the bar is not running"
old = W.POINT()
u.GetCursorPos(C.byref(old))


def work_area():
    info = w.MONITORINFO(cbSize=C.sizeof(w.MONITORINFO))
    w.GetMonitorInfo(w.MonitorFromWindow(bar, 2), C.byref(info))
    return info.rcWork.top, info.rcWork.bottom


def rect():
    r = W.RECT()
    w.GetWindowRect(bar, C.byref(r))
    return r


def move(x, y, wait):
    u.SetCursorPos(x, y)
    QTest.qWait(wait)
    if w.cursor_position() != (x, y):
        sys.exit(f"somebody else moves the mouse: {w.cursor_position()} instead of {(x, y)}")


def visible():
    return bool(w.IsWindowVisible(bar))


def last_icon():
    """Same geometry as Main.qml at 100% scale, thickness 48, label width 240."""
    r = rect()
    return r.right - 128 - 41 // 2, (r.top + r.bottom) // 2, r


def reveal():
    x, y, r = last_icon()
    move(x, r.bottom - 1, 500)
    move(x, y, 500)
    return x, y, r


def click():
    x, y, _ = reveal()
    assert u.WindowFromPoint(W.POINT(x, y)) == bar, "something covers the bar"
    u.mouse_event(0x0002, 0, 0, 0, 0)
    u.mouse_event(0x0004, 0, 0, 0, 0)
    QTest.qWait(900)


def state(hwnd):
    return ("minimized" if w.IsIconic(hwnd) else "open") + \
        (", active" if w.GetForegroundWindow() == hwnd else ", not active")


def shot(name):
    r = rect()
    QGuiApplication.primaryScreen().grabWindow(0, r.left, r.top - 40, r.right - r.left, r.bottom - r.top + 40) \
        .save(str(ROOT / "tests" / name))


try:
    print("work area:", work_area())
    move(900, 500, 1000)
    print("away from the edge, visible:", visible())
    for name, color in (("light", "#fafafa"), ("dark", "#101010")):
        window = QLabel("Zkouška lišty")
        window.setWindowTitle("Zkouška lišty s delším názvem okna")
        window.setStyleSheet(f"background: {color}")
        window.showMaximized()
        QTest.qWait(1000)
        hwnd = int(window.winId())
        print(name, "maximized window bottom:", window.frameGeometry().bottom() + 1)
        reveal()
        print("  at the edge, visible:", visible(), "| window under it still active:", state(hwnd))
        shot(f"live-{name}.png")
        if name == "light":
            window.close()
            QTest.qWait(500)
    click()
    print("click minimizes:", state(hwnd))
    click()
    print("click restores: ", state(hwnd))
    other = QLabel("druhé okno")
    other.setWindowFlag(Qt.WindowType.Tool)
    other.show()
    other.activateWindow()
    QTest.qWait(600)
    print("other window:   ", state(hwnd))
    click()
    print("click activates:", state(hwnd))
    other.close()
    move(900, 500, 1000)
    print("pointer left, visible:", visible())
    window.showFullScreen()
    QTest.qWait(800)
    x, y, r = last_icon()
    move(x, r.bottom - 1, 800)
    print("full screen, at the edge, visible:", visible())
    window.showMaximized()
    QTest.qWait(800)
    if "--quit" in sys.argv:  # last item of the context menu
        reveal()
        u.mouse_event(0x0008, 0, 0, 0, 0)
        u.mouse_event(0x0010, 0, 0, 0, 0)
        QTest.qWait(700)
        assert w.window_pid(w.GetForegroundWindow()) == w.window_pid(bar), "the menu did not open"
        for key in (0x26, 0x0D):  # Up, Enter
            u.keybd_event(key, 0, 0, 0)
            u.keybd_event(key, 0, 2, 0)
            QTest.qWait(200)
        QTest.qWait(1500)
        print("after quit, bar exists:", bool(w.IsWindow(bar)))
    window.close()
finally:
    u.SetCursorPos(old.x, old.y)
