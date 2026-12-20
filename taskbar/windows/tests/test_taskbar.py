"""Model and hover motion checks against the windows that are open now. Writes tests/hover.png.
Run: .venv\\Scripts\\python.exe -X utf8 -I tests\\test_taskbar.py"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "app"))

from PySide6.QtCore import QPoint, qInstallMessageHandler
from PySide6.QtGui import QColor, QImage, QPainter
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QAbstractItemModelTester, QTest
from PySide6.QtWidgets import QApplication

import main as m

W_NOTOPMOST = m.w.W.HWND(-2)

messages = []
qInstallMessageHandler(lambda _t, _c, text: messages.append(text))
QQuickWindow.setDefaultAlphaBuffer(True)
app = QApplication([])

# Model: rows are added, removed and changed without a reset
model = m.TaskModel()
tester = QAbstractItemModelTester(model, QAbstractItemModelTester.FailureReportingMode.Fatal)


def task(hwnd, title="t"):
    return {"hwnd": hwnd, "title": title, "appName": "a", "isActive": False, "isMinimized": False, "iconSource": ""}


for state in ([1, 2, 3], [2, 3], [1, 2, 3, 4], [4], [], [5, 6]):
    model.sync([task(h) for h in state])
    assert [t["hwnd"] for t in model.items] == state
changes = []
model.dataChanged.connect(lambda a, b, roles: changes.append((a.row(), len(roles))))
model.sync([task(5), task(6, "new")])
assert changes == [(1, 1)], changes

# Bars with the real windows; do not touch the work area
taskbar = m.Taskbar()
taskbar.config.update(autoHide=False, reserveScreenSpace=False, onlyCurrentScreen=True)
taskbar.show()
QTest.qWait(500)
bars = taskbar.bars
assert [b.screen for b in bars] == app.screens()
assert len({b.monitor for b in bars}) == len(bars), "two bars on one monitor"


def rows(b):
    return [t["hwnd"] for t in b.model.items]


for b in bars:
    print("screen", b.screen.name(), [t["title"][:40] for t in b.model.items])
    assert all(m.w.monitor_of(h) == b.monitor for h in rows(b)), "window of another screen"
    assert b.screen.geometry().contains(b.view.geometry().center()), "bar on a wrong screen"
assert sorted(sum(map(rows, bars), [])) == sorted(m.w.task_windows(os.getpid())), "window missing or doubled"

# A window of another process goes from screen to screen; full screen is recognized without focus
if len(bars) > 1:
    code = ("from PySide6.QtWidgets import QApplication, QLabel; from PySide6.QtCore import Qt; a = QApplication([]);"
            "q = QLabel('x'); q.setWindowTitle('Svec taskbar test'); q.setAttribute(Qt.WA_ShowWithoutActivating);"
            "q.resize(300, 200); q.show(); a.exec()")
    child = subprocess.Popen([sys.executable, "-I", "-c", code])
    try:
        hwnd = None
        for _ in range(100):
            QTest.qWait(100)
            hwnd = next((h for h in m.w.task_windows(os.getpid()) if m.w.window_text(h) == "Svec taskbar test"), None)
            if hwnd:
                break
        assert hwnd, "the test window did not open"
        for b in bars + bars[:1]:
            g, r = b.screen.geometry(), b.screen.devicePixelRatio()
            m.w.SetWindowPos(hwnd, None, g.x() + 200, g.y() + 200, 0, 0, 0x1 | 0x4 | 0x10)
            QTest.qWait(2500)
            assert [hwnd in rows(x) for x in bars] == [x is b for x in bars], "window on a wrong bar"
            m.w.SetWindowPos(hwnd, m.w.HWND_TOPMOST, g.x(), g.y(), round(g.width() * r), round(g.height() * r), 0x10)
            QTest.qWait(200)
            assert m.w.full_screen_on(b.monitor, os.getpid()), "full screen not recognized"
            m.w.SetWindowPos(hwnd, W_NOTOPMOST, g.x() + 200, g.y() + 200, 300, 200, 0x10)
            QTest.qWait(200)
        m.w.ShowWindowAsync(hwnd, 7)  # minimized without activating: stays on its bar
        QTest.qWait(2500)
        assert [hwnd in rows(x) for x in bars] == [x is bars[0] for x in bars], "minimized window moved"
    finally:
        child.kill()
    QTest.qWait(2500)
    assert all(hwnd not in rows(b) for b in bars), "closed window stayed"

bar = max(bars, key=lambda b: len(b.model.items))
items = bar.model.items
print("windows:", len(items), "without icon:",
      [i["appName"] for i in items if taskbar.tasks.images[str(i["hwnd"])].isNull()])
assert items, "no windows found"


def find_chips(item, found):
    for child in item.childItems():
        if child.objectName() == "chip":
            found.append(child)
        find_chips(child, found)
    return found


chips = sorted(find_chips(bar.view.rootObject(), []), key=lambda c: c.property("position"))
assert len(chips) == len(items), (len(chips), len(items))
middle = chips[len(chips) // 2]


def shot(name):
    image = bar.view.grabWindow()
    out = QImage(image.size(), QImage.Format.Format_ARGB32_Premultiplied)
    out.fill(QColor("#9a3412"))
    painter = QPainter(out)
    painter.drawImage(0, 0, image)
    painter.end()
    half = min(image.width(), 1000) // 2
    out.copy(image.width() // 2 - half, 0, 2 * half, image.height()).save(str(ROOT / "tests" / name))


rest = [c.property("x") for c in chips]
QTest.mouseMove(bar.view, QPoint(round(middle.property("slotCenter")), bar.view.height() // 2))
QTest.qWait(900)
shot("hover.png")
print("real cursor over the bar:", bar.view.geometry().contains(m.QCursor.pos()))
assert middle.property("expand") > 0.99, middle.property("expand")
assert all(c.property("expand") < 0.01 for c in chips if c is not middle)
for a, b in zip(chips, chips[1:]):
    assert a.property("x") + a.property("width") <= b.property("x") + 0.5, "chips overlap"
QTest.mouseMove(bar.view, QPoint(5, 5))
QTest.qWait(1500)
assert all(abs(c.property("x") - x) < 0.5 for c, x in zip(chips, rest)), "icons did not return"

# Unplugged screen: its bar ends, the others go on
last = bars[-1]
taskbar.remove_screen(last.screen)
assert last not in bars
taskbar.add_screen(last.screen)
assert rows(bars[-1]) == [h for h in rows(bars[-1]) if m.w.monitor_of(h) == bars[-1].monitor]
QTest.qWait(300)
taskbar.close()
QTest.qWait(300)
print("Qt messages:", messages)
print("OK")
