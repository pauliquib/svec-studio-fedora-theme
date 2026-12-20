"""Windows API used by the taskbar: windows, icons, app bar. ctypes only."""
import ctypes as C
import os
import winreg
from ctypes import wintypes as W

from PySide6.QtGui import QImage

user32 = C.WinDLL("user32", use_last_error=True)
kernel32 = C.WinDLL("kernel32", use_last_error=True)
gdi32 = C.WinDLL("gdi32")
dwmapi = C.WinDLL("dwmapi")
shell32 = C.WinDLL("shell32")
ole32 = C.WinDLL("ole32")
version = C.WinDLL("version")

LRESULT = C.c_ssize_t
WNDENUMPROC = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
WINEVENTPROC = C.WINFUNCTYPE(None, W.HANDLE, W.DWORD, W.HWND, W.LONG, W.LONG, W.DWORD, W.DWORD)


def _sig(dll, name, res, *args):
    f = getattr(dll, name)
    f.restype, f.argtypes = res, args
    return f


class GUID(C.Structure):
    _fields_ = [("a", W.DWORD), ("b", W.WORD), ("c", W.WORD), ("d", C.c_ubyte * 8)]

    def __init__(self, text):
        super().__init__()
        ole32.CLSIDFromString(C.c_wchar_p(text), C.byref(self))


class PROPERTYKEY(C.Structure):
    _fields_ = [("fmtid", GUID), ("pid", W.DWORD)]


class PROPVARIANT(C.Structure):
    _fields_ = [("vt", W.WORD), ("r", W.WORD * 3), ("ptr", C.c_void_p), ("ptr2", C.c_void_p)]


class APPBARDATA(C.Structure):
    _fields_ = [("cbSize", W.DWORD), ("hWnd", W.HWND), ("uCallbackMessage", W.UINT),
                ("uEdge", W.UINT), ("rc", W.RECT), ("lParam", W.LPARAM)]


class MONITORINFO(C.Structure):
    _fields_ = [("cbSize", W.DWORD), ("rcMonitor", W.RECT), ("rcWork", W.RECT), ("dwFlags", W.DWORD)]


class BITMAP(C.Structure):
    _fields_ = [("bmType", W.LONG), ("bmWidth", W.LONG), ("bmHeight", W.LONG), ("bmWidthBytes", W.LONG),
                ("bmPlanes", W.WORD), ("bmBitsPixel", W.WORD), ("bmBits", C.c_void_p)]


class BITMAPINFOHEADER(C.Structure):
    _fields_ = [("biSize", W.DWORD), ("biWidth", W.LONG), ("biHeight", W.LONG), ("biPlanes", W.WORD),
                ("biBitCount", W.WORD), ("biCompression", W.DWORD), ("biSizeImage", W.DWORD),
                ("biXPelsPerMeter", W.LONG), ("biYPelsPerMeter", W.LONG),
                ("biClrUsed", W.DWORD), ("biClrImportant", W.DWORD)]


EnumWindows = _sig(user32, "EnumWindows", W.BOOL, WNDENUMPROC, W.LPARAM)
IsWindow = _sig(user32, "IsWindow", W.BOOL, W.HWND)
IsWindowVisible = _sig(user32, "IsWindowVisible", W.BOOL, W.HWND)
IsIconic = _sig(user32, "IsIconic", W.BOOL, W.HWND)
IsZoomed = _sig(user32, "IsZoomed", W.BOOL, W.HWND)
GetCursorPos = _sig(user32, "GetCursorPos", W.BOOL, C.POINTER(W.POINT))
GetAsyncKeyState = _sig(user32, "GetAsyncKeyState", C.c_short, C.c_int)
GetWindow = _sig(user32, "GetWindow", W.HWND, W.HWND, W.UINT)
GetAncestor = _sig(user32, "GetAncestor", W.HWND, W.HWND, W.UINT)
GetWindowLongPtr = _sig(user32, "GetWindowLongPtrW", LRESULT, W.HWND, C.c_int)
GetClassLongPtr = _sig(user32, "GetClassLongPtrW", C.c_size_t, W.HWND, C.c_int)
GetWindowTextLength = _sig(user32, "GetWindowTextLengthW", C.c_int, W.HWND)
GetWindowText = _sig(user32, "GetWindowTextW", C.c_int, W.HWND, W.LPWSTR, C.c_int)
GetClassName = _sig(user32, "GetClassNameW", C.c_int, W.HWND, W.LPWSTR, C.c_int)
GetProp = _sig(user32, "GetPropW", W.HANDLE, W.HWND, W.LPCWSTR)
GetWindowRect = _sig(user32, "GetWindowRect", W.BOOL, W.HWND, C.POINTER(W.RECT))
GetWindowThreadProcessId = _sig(user32, "GetWindowThreadProcessId", W.DWORD, W.HWND, C.POINTER(W.DWORD))
GetForegroundWindow = _sig(user32, "GetForegroundWindow", W.HWND)
SetForegroundWindow = _sig(user32, "SetForegroundWindow", W.BOOL, W.HWND)
BringWindowToTop = _sig(user32, "BringWindowToTop", W.BOOL, W.HWND)
GetLastActivePopup = _sig(user32, "GetLastActivePopup", W.HWND, W.HWND)
AttachThreadInput = _sig(user32, "AttachThreadInput", W.BOOL, W.DWORD, W.DWORD, W.BOOL)
ShowWindowAsync = _sig(user32, "ShowWindowAsync", W.BOOL, W.HWND, C.c_int)
SetWindowPos = _sig(user32, "SetWindowPos", W.BOOL, W.HWND, W.HWND, C.c_int, C.c_int, C.c_int, C.c_int, W.UINT)
MonitorFromWindow = _sig(user32, "MonitorFromWindow", W.HANDLE, W.HWND, W.DWORD)
MonitorFromPoint = _sig(user32, "MonitorFromPoint", W.HANDLE, W.POINT, W.DWORD)
GetMonitorInfo = _sig(user32, "GetMonitorInfoW", W.BOOL, W.HANDLE, C.POINTER(MONITORINFO))
SendMessageTimeout = _sig(user32, "SendMessageTimeoutW", LRESULT, W.HWND, W.UINT, W.WPARAM, W.LPARAM,
                          W.UINT, W.UINT, C.POINTER(C.c_size_t))
SetWinEventHook = _sig(user32, "SetWinEventHook", W.HANDLE, W.DWORD, W.DWORD, W.HMODULE, WINEVENTPROC,
                       W.DWORD, W.DWORD, W.UINT)
UnhookWinEvent = _sig(user32, "UnhookWinEvent", W.BOOL, W.HANDLE)
SystemParametersInfo = _sig(user32, "SystemParametersInfoW", W.BOOL, W.UINT, W.UINT, C.c_void_p, W.UINT)
GetDC = _sig(user32, "GetDC", W.HDC, W.HWND)
ReleaseDC = _sig(user32, "ReleaseDC", C.c_int, W.HWND, W.HDC)
OpenProcess = _sig(kernel32, "OpenProcess", W.HANDLE, W.DWORD, W.BOOL, W.DWORD)
CloseHandle = _sig(kernel32, "CloseHandle", W.BOOL, W.HANDLE)
GetCurrentThreadId = _sig(kernel32, "GetCurrentThreadId", W.DWORD)
QueryFullProcessImageName = _sig(kernel32, "QueryFullProcessImageNameW", W.BOOL, W.HANDLE, W.DWORD,
                                 W.LPWSTR, C.POINTER(W.DWORD))
GetApplicationUserModelId = _sig(kernel32, "GetApplicationUserModelId", W.LONG, W.HANDLE,
                                 C.POINTER(C.c_uint32), W.LPWSTR)
CreateMutex = _sig(kernel32, "CreateMutexW", W.HANDLE, C.c_void_p, W.BOOL, W.LPCWSTR)
GetObject = _sig(gdi32, "GetObjectW", C.c_int, W.HANDLE, C.c_int, C.c_void_p)
GetDIBits = _sig(gdi32, "GetDIBits", C.c_int, W.HDC, W.HANDLE, W.UINT, W.UINT, C.c_void_p, C.c_void_p, W.UINT)
DeleteObject = _sig(gdi32, "DeleteObject", W.BOOL, W.HANDLE)
DwmGetWindowAttribute = _sig(dwmapi, "DwmGetWindowAttribute", C.c_long, W.HWND, W.DWORD, C.c_void_p, W.DWORD)
SHAppBarMessage = _sig(shell32, "SHAppBarMessage", C.c_size_t, W.DWORD, C.POINTER(APPBARDATA))
SHGetPropertyStoreForWindow = _sig(shell32, "SHGetPropertyStoreForWindow", C.c_long, W.HWND,
                                   C.POINTER(GUID), C.POINTER(C.c_void_p))
SHCreateItemFromParsingName = _sig(shell32, "SHCreateItemFromParsingName", C.c_long, W.LPCWSTR, C.c_void_p,
                                   C.POINTER(GUID), C.POINTER(C.c_void_p))
PropVariantClear = _sig(ole32, "PropVariantClear", C.c_long, C.POINTER(PROPVARIANT))
GetFileVersionInfoSize = _sig(version, "GetFileVersionInfoSizeW", W.DWORD, W.LPCWSTR, C.POINTER(W.DWORD))
GetFileVersionInfo = _sig(version, "GetFileVersionInfoW", W.BOOL, W.LPCWSTR, W.DWORD, W.DWORD, C.c_void_p)
VerQueryValue = _sig(version, "VerQueryValueW", W.BOOL, C.c_void_p, W.LPCWSTR, C.POINTER(C.c_void_p),
                     C.POINTER(W.UINT))

GWL_STYLE, GWL_EXSTYLE = -16, -20
WS_CAPTION = 0xC00000
WS_EX_TOOLWINDOW, WS_EX_APPWINDOW, WS_EX_NOACTIVATE = 0x80, 0x40000, 0x08000000
SW_MINIMIZE, SW_RESTORE = 6, 9
HWND_TOPMOST = W.HWND(-1)
SWP_KEEP = 0x1 | 0x2 | 0x10  # NOSIZE | NOMOVE | NOACTIVATE
SHELL_CLASSES = {"Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd"}

IID_IPropertyStore = GUID("{886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99}")
IID_IShellItemImageFactory = GUID("{BCC18B79-BA16-442F-80C4-8A59C30C463B}")
PKEY_AUMID = PROPERTYKEY(GUID("{9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3}"), 5)


def _com(ptr, index, res, *argtypes):
    """Method `index` of a COM object's vtable, bound to the object."""
    vtable = C.cast(ptr, C.POINTER(C.POINTER(C.c_void_p)))[0]
    method = C.WINFUNCTYPE(res, C.c_void_p, *argtypes)(vtable[index])
    return lambda *args: method(ptr, *args)


# ---- windows ---------------------------------------------------------------------

def window_text(hwnd):
    n = GetWindowTextLength(hwnd)
    if n <= 0:
        return ""
    buf = C.create_unicode_buffer(n + 1)
    GetWindowText(hwnd, buf, n + 1)
    return buf.value


def class_name(hwnd):
    buf = C.create_unicode_buffer(256)
    GetClassName(hwnd, buf, 256)
    return buf.value


def window_pid(hwnd):
    pid = W.DWORD()
    GetWindowThreadProcessId(hwnd, C.byref(pid))
    return pid.value


def is_task_window(hwnd):
    """Same rules as the stock taskbar: top-level, visible, not cloaked, not a tool window."""
    if not IsWindowVisible(hwnd):
        return False
    ex = GetWindowLongPtr(hwnd, GWL_EXSTYLE)
    if not ex & WS_EX_APPWINDOW:
        if ex & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE) or GetWindow(hwnd, 4):  # GW_OWNER
            return False
    # Cloaked: suspended store apps and windows on other virtual desktops
    cloaked = W.DWORD()
    DwmGetWindowAttribute(hwnd, 14, C.byref(cloaked), 4)
    if cloaked.value:
        return False
    if GetProp(hwnd, "ITaskList_Deleted"):
        return False
    return class_name(hwnd) not in SHELL_CLASSES and GetWindowTextLength(hwnd) > 0


def task_windows(own_pid):
    found = []

    @WNDENUMPROC
    def visit(hwnd, _):
        if is_task_window(hwnd) and window_pid(hwnd) != own_pid:
            found.append(hwnd)
        return True

    EnumWindows(visit, 0)
    return found


def foreground_task():
    """Foreground window resolved to the task window that owns it (dialogs, popups)."""
    hwnd = GetForegroundWindow()
    return (GetAncestor(hwnd, 3) or hwnd) if hwnd else None  # GA_ROOTOWNER


def activate(hwnd):
    if IsIconic(hwnd):
        ShowWindowAsync(hwnd, SW_RESTORE)
    target = GetLastActivePopup(hwnd) or hwnd
    if SetForegroundWindow(target) and GetForegroundWindow() == target:
        return
    # Foreground lock: borrow the input queue of the current foreground window
    fg = GetForegroundWindow()
    other = GetWindowThreadProcessId(fg, None) if fg else 0
    mine = GetCurrentThreadId()
    attached = other and other != mine and AttachThreadInput(mine, other, True)
    BringWindowToTop(target)
    SetForegroundWindow(target)
    if attached:
        AttachThreadInput(mine, other, False)


def minimize(hwnd):
    ShowWindowAsync(hwnd, SW_MINIMIZE)


def monitor_of(hwnd):
    """Monitor of a window; of a minimized one, where it was before."""
    return MonitorFromWindow(hwnd, 2)


def full_screen_on(monitor, own_pid):
    """True when a full-screen window is on top on the monitor, also when the focus is on another one."""
    if covers_monitor(GetForegroundWindow(), monitor):
        return True
    for hwnd in task_windows(own_pid):  # from the top of the z-order
        if not IsIconic(hwnd) and monitor_of(hwnd) == monitor:
            return covers_monitor(hwnd, monitor)
    return False


def covers_monitor(hwnd, monitor):
    """True when hwnd is a full-screen window on the monitor."""
    if not hwnd or class_name(hwnd) in SHELL_CLASSES:
        return False
    if IsZoomed(hwnd) and GetWindowLongPtr(hwnd, GWL_STYLE) & WS_CAPTION == WS_CAPTION:
        return False  # only maximized
    if monitor_of(hwnd) != monitor:
        return False
    info, r = MONITORINFO(cbSize=C.sizeof(MONITORINFO)), W.RECT()
    GetMonitorInfo(monitor, C.byref(info))
    GetWindowRect(hwnd, C.byref(r))
    m = info.rcMonitor
    return r.left <= m.left and r.top <= m.top and r.right >= m.right and r.bottom >= m.bottom


def cursor_position():
    p = W.POINT()
    GetCursorPos(C.byref(p))
    return p.x, p.y


def mouse_pressed():
    return any(GetAsyncKeyState(key) & 0x8000 for key in (1, 2, 4))


# ---- applications ----------------------------------------------------------------

def process_info(pid):
    """(exe path, AppUserModelID of a packaged app)"""
    h = OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
    if not h:
        return "", ""
    try:
        buf, n = C.create_unicode_buffer(1024), W.DWORD(1024)
        path = buf.value if QueryFullProcessImageName(h, 0, buf, C.byref(n)) else ""
        buf2, n2 = C.create_unicode_buffer(512), C.c_uint32(512)
        aumid = buf2.value if GetApplicationUserModelId(h, C.byref(n2), buf2) == 0 else ""
        return path, aumid
    finally:
        CloseHandle(h)


def window_aumid(hwnd):
    store = C.c_void_p()
    if SHGetPropertyStoreForWindow(hwnd, C.byref(IID_IPropertyStore), C.byref(store)) != 0 or not store:
        return ""
    value = PROPVARIANT()
    try:
        get = _com(store, 5, C.c_long, C.POINTER(PROPERTYKEY), C.POINTER(PROPVARIANT))
        if get(C.byref(PKEY_AUMID), C.byref(value)) == 0 and value.vt == 31 and value.ptr:  # VT_LPWSTR
            return C.wstring_at(value.ptr)
        return ""
    finally:
        PropVariantClear(C.byref(value))
        _com(store, 2, W.ULONG)()


def file_description(path):
    size = GetFileVersionInfoSize(path, None) if path else 0
    if size:
        data, ptr, n = C.create_string_buffer(size), C.c_void_p(), W.UINT()
        if GetFileVersionInfo(path, 0, size, data):
            langs = []
            if VerQueryValue(data, "\\VarFileInfo\\Translation", C.byref(ptr), C.byref(n)) and n.value >= 4:
                lang, page = (W.WORD * 2).from_address(ptr.value)
                langs.append(f"{lang:04x}{page:04x}")
            for lp in langs + ["040904b0", "040904e4"]:
                if VerQueryValue(data, f"\\StringFileInfo\\{lp}\\FileDescription", C.byref(ptr), C.byref(n)) \
                        and n.value > 1:
                    return C.wstring_at(ptr.value).strip()
    return os.path.splitext(os.path.basename(path))[0]


# ---- icons -----------------------------------------------------------------------

def window_icon_handle(hwnd):
    result = C.c_size_t()
    for kind in (1, 2, 0):  # ICON_BIG, ICON_SMALL2, ICON_SMALL
        if not SendMessageTimeout(hwnd, 0x7F, kind, 0, 0x2, 50, C.byref(result)):
            break  # hung window
        if result.value:
            return result.value
    return GetClassLongPtr(hwnd, -14) or GetClassLongPtr(hwnd, -34)  # GCLP_HICON, GCLP_HICONSM


def icon_image(hicon):
    return QImage.fromHICON(hicon) if hicon else QImage()


def shell_image(name, size):
    """Icon the shell shows for a file or for shell:AppsFolder\\<AppUserModelID>."""
    factory, bitmap = C.c_void_p(), W.HANDLE()
    if SHCreateItemFromParsingName(name, None, C.byref(IID_IShellItemImageFactory), C.byref(factory)) != 0:
        return QImage()
    try:
        get = _com(factory, 3, C.c_long, W.SIZE, C.c_int, C.POINTER(W.HANDLE))
        if get(W.SIZE(size, size), 0x4, C.byref(bitmap)) != 0:  # SIIGBF_ICONONLY
            return QImage()
    finally:
        _com(factory, 2, W.ULONG)()
    bm = BITMAP()
    GetObject(bitmap, C.sizeof(bm), C.byref(bm))
    w, h = bm.bmWidth, abs(bm.bmHeight)
    header = BITMAPINFOHEADER(biSize=C.sizeof(BITMAPINFOHEADER), biWidth=w, biHeight=-h, biPlanes=1, biBitCount=32)
    pixels = C.create_string_buffer(w * h * 4)
    dc = GetDC(None)
    GetDIBits(dc, bitmap, 0, h, pixels, C.byref(header), 0)
    ReleaseDC(None, dc)
    DeleteObject(bitmap)
    return QImage(pixels.raw, w, h, w * 4, QImage.Format.Format_ARGB32_Premultiplied).copy()


# ---- app bar, theme --------------------------------------------------------------

class AppBar:
    """Reserves a strip at the bottom edge so maximized windows end above the bar."""

    def __init__(self, hwnd):
        self.data = APPBARDATA(cbSize=C.sizeof(APPBARDATA), hWnd=hwnd, uCallbackMessage=0x8000 + 77, uEdge=3)
        SHAppBarMessage(0, C.byref(self.data))  # ABM_NEW

    def place(self, left, right, bottom, height):
        d = self.data
        d.rc = W.RECT(left, bottom - height, right, bottom)
        SHAppBarMessage(2, C.byref(d))  # ABM_QUERYPOS: moves the edge above other bars
        d.rc.top = d.rc.bottom - height
        SHAppBarMessage(3, C.byref(d))  # ABM_SETPOS
        return d.rc.left, d.rc.top, d.rc.right, d.rc.bottom

    def remove(self):
        SHAppBarMessage(1, C.byref(self.data))  # ABM_REMOVE


def _registry(path, name, default):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, path) as key:
            return winreg.QueryValueEx(key, name)[0]
    except OSError:
        return default


def theme():
    light = _registry(r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "SystemUsesLightTheme", 0)
    abgr = _registry(r"Software\Microsoft\Windows\DWM", "AccentColor", 0xFFD47800)
    animations = W.BOOL(True)
    SystemParametersInfo(0x1042, 0, C.byref(animations), 0)  # SPI_GETCLIENTAREAANIMATION
    return {
        "textColor": "#1b1b1b" if light else "#ffffff",
        "backgroundColor": "#f3f3f3" if light else "#202020",
        "accentColor": f"#{abgr & 0xFF:02x}{abgr >> 8 & 0xFF:02x}{abgr >> 16 & 0xFF:02x}",
        "reducedMotion": not animations.value,
    }
