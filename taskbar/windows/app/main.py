"""Svec Studio Taskbar for Windows: icon-only task bar with expanding labels."""
import json
import logging
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "app"))
# Render in the main thread: a separate one can deadlock with Python's global lock
os.environ["QSG_RENDER_LOOP"] = "basic"

from PySide6.QtCore import (Property, QAbstractListModel, QModelIndex, QObject, Qt, QTimer, QUrl, Signal, Slot,
                            qInstallMessageHandler)
from PySide6.QtGui import QCursor, QGuiApplication, QImage
from PySide6.QtQuick import QQuickImageProvider, QQuickView, QQuickWindow
from PySide6.QtWidgets import QApplication, QMenu

import win32 as w

log = logging.getLogger("taskbar")
CONFIG_FILE = ROOT / "config.json"

# Names and meaning follow main.xml of the Plasma widget
DEFAULTS = {
    "thickness": 48, "autoHide": True, "reserveScreenSpace": True, "onlyCurrentScreen": True,
    "showLabels": True, "labelSource": 0, "maxLabelWidth": 240, "showHoverPill": True,
    "accentLabels": False, "labelFontWeight": 2, "labelFontSize": 0,
    "legibilityMode": 2, "outlineWidth": 1.4, "outlineSoftness": 1.9, "outlineOpacity": 82,
    "outlineColorMode": 0, "outlineCustomColor": "#000000", "backdropOpacity": 90,
    "showIndicators": True, "indicatorColorMode": 0, "indicatorCustomColor": "#3daee9", "indicatorOutline": True,
    "iconSize": 0, "iconSpacing": 1, "alignment": 1, "minimizeActive": True, "reverseMode": False,
    "equalHoverZones": True, "hoverTransition": True, "hoverTransitionWidth": 40, "hoverAnimationSpeed": 100,
}


def load_config():
    config = dict(DEFAULTS)
    try:
        user = json.loads(CONFIG_FILE.read_text(encoding="utf-8-sig"))
        for key, value in user.items():
            default = DEFAULTS.get(key)
            number = isinstance(default, (int, float)) and not isinstance(default, bool)
            if default is None:
                log.warning("config.json: unknown option %s", key)
            elif (number and isinstance(value, (int, float)) and not isinstance(value, bool)
                    or type(value) is type(default)):
                config[key] = value
            else:
                log.warning("config.json: wrong type of %s, using %r", key, default)
    except FileNotFoundError:
        pass
    except (ValueError, AttributeError) as e:
        log.warning("config.json is not valid, using defaults: %s", e)
    return config


class TaskModel(QAbstractListModel):
    FIELDS = ("title", "appName", "isActive", "isMinimized", "iconSource")
    ROLES = {int(Qt.ItemDataRole.UserRole) + 1 + i: name for i, name in enumerate(FIELDS)}

    def __init__(self, parent=None):
        super().__init__(parent)
        self.items = []

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self.items)

    def roleNames(self):
        return {role: name.encode() for role, name in self.ROLES.items()}

    def data(self, index, role=0):
        name = self.ROLES.get(int(role))
        return self.items[index.row()][name] if name and index.isValid() else None

    def sync(self, new):
        """Apply a new list (same relative order) as minimal changes, so chips keep their animation."""
        keep = {t["hwnd"] for t in new}
        for row in range(len(self.items) - 1, -1, -1):
            if self.items[row]["hwnd"] not in keep:
                self.beginRemoveRows(QModelIndex(), row, row)
                del self.items[row]
                self.endRemoveRows()
        for row, task in enumerate(new):
            if row >= len(self.items) or self.items[row]["hwnd"] != task["hwnd"]:
                self.beginInsertRows(QModelIndex(), row, row)
                self.items.insert(row, task)
                self.endInsertRows()
                continue
            roles = [r for r, name in self.ROLES.items() if self.items[row][name] != task[name]]
            if roles:
                self.items[row] = task
                index = self.index(row)
                self.dataChanged.emit(index, index, roles)


class IconProvider(QQuickImageProvider):
    """One per bar (its QML engine owns it), all over the same images."""

    def __init__(self, images):
        super().__init__(QQuickImageProvider.ImageType.Image)
        self.images = images

    def requestImage(self, key, size, requested):
        image = self.images.get(key.split("/")[0])
        if image is None or image.isNull():
            image = QImage(1, 1, QImage.Format.Format_ARGB32_Premultiplied)
            image.fill(0)
        return image


class Tasks(QObject):
    """Keeps the models of all bars in step with the open windows."""
    # Foreground, end of move, minimize start/end, destroy/show/hide, name change, cloaked/uncloaked
    EVENTS = ((0x0003, 0x0003), (0x000B, 0x000B), (0x0016, 0x0017), (0x8001, 0x8003), (0x800C, 0x800C), (0x8017, 0x8018))

    def __init__(self, config):
        super().__init__()
        self.config, self.images, self.bars = config, {}, []
        self.apps, self.order, self.handles, self.revision = {}, {}, {}, {}
        self.active = None
        # Events only start the timer, so a burst causes a single refresh
        self.timer = QTimer(self)
        self.timer.setSingleShot(True)
        self.timer.setInterval(60)
        self.timer.timeout.connect(self.refresh)
        self.callback = w.WINEVENTPROC(self.on_event)
        self.hooks = [w.SetWinEventHook(a, b, None, self.callback, 0, 0, 0x2) for a, b in self.EVENTS]

    def stop(self):
        for hook in self.hooks:
            w.UnhookWinEvent(hook)
        self.hooks = []

    def on_event(self, _hook, event, hwnd, obj, child, _thread, _time):
        if obj != 0 or child != 0 or self.timer.isActive():
            return
        if event == 0x8001 and hwnd not in self.order:  # some other window is gone
            return
        self.timer.start()

    def app_of(self, hwnd):
        if hwnd not in self.apps:
            path, aumid = w.process_info(w.window_pid(hwnd))
            aumid = w.window_aumid(hwnd) or aumid
            hosted = os.path.basename(path).lower() == "applicationframehost.exe"
            self.apps[hwnd] = {"path": path, "aumid": aumid, "name": "" if hosted else w.file_description(path)}
        return self.apps[hwnd]

    def load_icon(self, hwnd):
        app, handle = self.app_of(hwnd), 0
        packaged = "!" in app["aumid"]
        if not packaged:
            handle = w.window_icon_handle(hwnd)
        if self.handles.get(hwnd) == handle:
            return
        image = w.shell_image("shell:AppsFolder\\" + app["aumid"], 64) if packaged else w.icon_image(handle)
        if image.isNull():
            image = w.icon_image(w.window_icon_handle(hwnd))
        if image.isNull() and app["path"]:
            image = w.shell_image(app["path"], 64)
        self.handles[hwnd] = handle
        self.revision[hwnd] = self.revision.get(hwnd, 0) + 1
        self.images[str(hwnd)] = image

    def refresh(self, icons=False):
        windows = w.task_windows(os.getpid())
        # EnumWindows goes from the top of the z-order; the oldest windows tend to be last.
        # The order outlives a window hidden on another virtual desktop, so it returns to its place.
        for hwnd in reversed(windows):
            if hwnd not in self.order:
                self.order[hwnd] = max(self.order.values(), default=0) + 1
        for hwnd in [h for h in self.order if not w.IsWindow(h)]:
            for store in (self.order, self.apps, self.handles, self.revision):
                store.pop(hwnd, None)
            self.images.pop(str(hwnd), None)

        foreground = w.foreground_task()
        if foreground and w.window_pid(foreground) != os.getpid():  # our own menu keeps the last one
            self.active = foreground
        tasks = []
        for hwnd in sorted((h for h in windows if h in self.order), key=self.order.get):
            if icons or hwnd not in self.handles:
                self.load_icon(hwnd)
            title = w.window_text(hwnd)
            minimized = bool(w.IsIconic(hwnd))
            tasks.append({"hwnd": hwnd, "monitor": w.monitor_of(hwnd), "title": title, "appName": self.app_of(hwnd)["name"] or title,
                          "isActive": hwnd == self.active and not minimized, "isMinimized": minimized,
                          "iconSource": f"image://task/{hwnd}/{self.revision[hwnd]}"})
        for bar in self.bars:
            everything = not self.config["onlyCurrentScreen"]
            bar.model.sync([t for t in tasks if everything or t["monitor"] == bar.monitor])


class Bar(QObject):
    """Bar of one screen."""
    configChanged = Signal()
    themeChanged = Signal()
    shownChanged = Signal()

    # Auto-hide, in steps of POLL ms: rest at the edge before showing, absence before hiding, slide time
    POLL, SHOW_AFTER, HIDE_AFTER, SLIDE = 50, 2, 8, 180

    def __init__(self, tasks, screen, config, theme):
        super().__init__()
        self.tasks, self.screen, self._config, self._theme = tasks, screen, config, theme
        self.model, self.icons = TaskModel(self), IconProvider(tasks.images)
        self.appbar, self.view, self.monitor = None, None, None
        self._shown, self.menu_open, self.steps = False, False, 0

        view = QQuickView()
        view.setFlags(Qt.WindowType.Tool | Qt.WindowType.FramelessWindowHint
                           | Qt.WindowType.WindowStaysOnTopHint | Qt.WindowType.WindowDoesNotAcceptFocus
                           | Qt.WindowType.NoDropShadowWindowHint)
        view.setTitle("Svec Studio Taskbar")
        view.setColor(Qt.GlobalColor.transparent)
        view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
        view.engine().addImageProvider("task", self.icons)
        view.setInitialProperties({"backend": self, "tasks": self.model})
        view.setSource(QUrl.fromLocalFile(str(ROOT / "ui" / "Main.qml")))
        if view.status() != QQuickView.Status.Ready:
            raise RuntimeError("Main.qml: " + "; ".join(e.toString() for e in view.errors()))
        self.view = view

        self.hwnd = int(self.view.winId())
        self.edge = QTimer(self)
        self.edge.setInterval(self.POLL)
        self.edge.timeout.connect(self.watch_edge)
        self.hider = QTimer(self)
        self.hider.setSingleShot(True)
        self.hider.setInterval(self.SLIDE + 60)
        self.hider.timeout.connect(self.view.hide)
        self.view.setScreen(screen)
        screen.geometryChanged.connect(self.place)
        self.place()

    @Slot()
    def place(self, *_):
        if self.view is None:  # still loading
            return
        g, ratio = self.screen.geometry(), self.screen.devicePixelRatio()
        self.monitor = w.MonitorFromPoint(w.W.POINT(g.x() + 1, g.y() + 1), 2)
        height = max(24, int(self._config["thickness"]))
        bottom = g.y() + g.height()
        auto_hide = self._config["autoHide"]
        if self._config["reserveScreenSpace"] and not auto_hide:
            self.appbar = self.appbar or w.AppBar(self.hwnd)
            # Native coordinates: the screen origin is not scaled, its size is
            rect = self.appbar.place(g.x(), g.x() + round(g.width() * ratio),
                                     g.y() + round(g.height() * ratio), round(height * ratio))
            bottom = g.y() + round((rect[3] - g.y()) / ratio)
        elif self.appbar:
            self.appbar.remove()
            self.appbar = None
        # Only as wide as the icons with room for a label: the rest of the edge belongs to the windows below
        width = min(g.width(), max(1, round(self.view.rootObject().property("mainLength"))))
        align = {0: 0, 2: 1}.get(self._config["alignment"], 0.5)
        self.view.setGeometry(g.x() + round((g.width() - width) * align), bottom - height, width, height)
        if auto_hide:
            self.edge.start()
        else:
            self.edge.stop()
            self.set_shown(True)

    def set_shown(self, shown):
        self.steps = 0
        if shown == self._shown:
            return
        self._shown = shown
        if shown:
            self.hider.stop()
            self.view.show()
            w.SetWindowPos(self.hwnd, w.HWND_TOPMOST, 0, 0, 0, 0, w.SWP_KEEP)
        else:
            self.hider.start()  # after the slide-out
        self.shownChanged.emit()

    def watch_edge(self):
        """Auto-hide: show on resting at the screen edge, hide after the pointer has left."""
        x, y = w.cursor_position()
        r = w.W.RECT()
        w.GetWindowRect(self.hwnd, w.C.byref(r))
        inside = r.left <= x < r.right and y < r.bottom
        if self._shown:
            wanted = self.menu_open or inside and y >= r.top - 6
            self.steps = 0 if wanted else self.steps + 1
            if self.steps >= self.HIDE_AFTER:
                self.set_shown(False)
        elif inside and y >= r.bottom - 2 and not w.mouse_pressed():
            self.steps += 1
            if self.steps >= self.SHOW_AFTER:
                if w.full_screen_on(self.monitor, os.getpid()):  # video, game
                    self.steps = 0
                else:
                    self.set_shown(True)
        else:
            self.steps = 0

    def set_config(self, config):
        self._config = config
        self.configChanged.emit()
        self.place()

    def set_theme(self, theme):
        self._theme = theme
        self.themeChanged.emit()

    def make_way(self):
        """Always visible bar: hide under a full-screen window."""
        if self._shown and not self._config["autoHide"]:
            self.view.setVisible(not w.full_screen_on(self.monitor, os.getpid()))

    def close(self):
        self.edge.stop()
        self.hider.stop()
        if self.appbar:
            self.appbar.remove()
            self.appbar = None
        try:
            self.screen.geometryChanged.disconnect(self.place)
        except RuntimeError:
            pass  # the screen is gone
        self.view.hide()
        self.view.deleteLater()
        self.deleteLater()

    @Property("QVariantMap", notify=configChanged)
    def config(self):
        return self._config

    @Property("QVariantMap", notify=themeChanged)
    def theme(self):
        return self._theme

    @Property(bool, notify=shownChanged)
    def shown(self):
        return self._shown

    @Slot(int)
    def activate(self, row):
        if not 0 <= row < len(self.model.items):
            return
        task = self.model.items[row]
        if task["isActive"] and self._config["minimizeActive"]:
            w.minimize(task["hwnd"])
        else:
            w.activate(task["hwnd"])
        self.tasks.timer.start()

    @Slot()
    def showMenu(self):
        previous = w.GetForegroundWindow()
        menu = QMenu()
        menu.addAction("Upravit nastavení", lambda: os.startfile("notepad.exe", arguments=f'"{CONFIG_FILE}"'))
        menu.addSeparator()
        menu.addAction("Ukončit lištu", QApplication.quit)
        # A menu closes on an outside click only when its application is in the foreground
        w.SetForegroundWindow(self.hwnd)
        self.menu_open = True
        chosen = menu.exec(QCursor.pos())
        self.menu_open = False
        if chosen is None and previous and w.GetForegroundWindow() in (self.hwnd, None):
            w.SetForegroundWindow(previous)


class Taskbar(QObject):
    """A bar on every screen; settings, theme and the window list are shared."""

    def __init__(self):
        super().__init__()
        self.config, self.theme = load_config(), w.theme()
        self.config_time = self.config_mtime()
        self.tasks = Tasks(self.config)
        self.slow = QTimer(self)
        self.slow.setInterval(2000)
        self.slow.timeout.connect(self.check)

    @property
    def bars(self):
        return self.tasks.bars

    def show(self):
        app = QGuiApplication.instance()
        app.screenAdded.connect(self.add_screen)
        app.screenRemoved.connect(self.remove_screen)
        for screen in app.screens():
            self.add_screen(screen)
        self.slow.start()

    def add_screen(self, screen):
        self.bars.append(Bar(self.tasks, screen, self.config, self.theme))
        self.tasks.refresh()

    def remove_screen(self, screen):
        for bar in [b for b in self.bars if b.screen is screen]:
            self.bars.remove(bar)
            bar.close()
        self.tasks.timer.start()  # its windows move to another screen

    @staticmethod
    def config_mtime():
        try:
            return CONFIG_FILE.stat().st_mtime_ns
        except OSError:
            return 0

    def check(self):
        """Slow check of what has no event: settings, theme, icon changes, windows moved by keyboard."""
        mtime = self.config_mtime()
        if mtime != self.config_time:
            self.config_time = mtime
            self.config = self.tasks.config = load_config()
            for bar in self.bars:
                bar.set_config(self.config)
        theme = w.theme()
        if theme != self.theme:
            self.theme = theme
            for bar in self.bars:
                bar.set_theme(theme)
        self.tasks.refresh(icons=True)
        for bar in self.bars:
            bar.make_way()

    def close(self):
        self.slow.stop()
        self.tasks.stop()
        while self.bars:
            self.bars.pop().close()


def main():
    mutex = w.CreateMutex(None, False, "Local\\svec-studio-taskbar")
    if w.C.get_last_error() == 183:  # ERROR_ALREADY_EXISTS
        return 0
    logging.basicConfig(filename=ROOT / "taskbar.log", filemode="w", encoding="utf-8", level=logging.INFO,
                        format="%(asctime)s %(levelname)s %(message)s")
    sys.excepthook = lambda *e: log.error("unhandled exception", exc_info=e)
    qInstallMessageHandler(lambda _type, _context, text: log.warning("Qt: %s", text))
    QQuickWindow.setDefaultAlphaBuffer(True)
    app = QApplication(sys.argv[:1])
    app.setQuitOnLastWindowClosed(False)
    taskbar = Taskbar()
    app.aboutToQuit.connect(taskbar.close)
    taskbar.show()
    log.info("started, windows per screen: %s", [len(b.model.items) for b in taskbar.bars])
    code = app.exec()
    log.info("finished")
    w.CloseHandle(mutex)
    return code


if __name__ == "__main__":
    sys.exit(main())
