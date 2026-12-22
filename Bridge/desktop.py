import ctypes
import io
import psutil
import win32gui as gui
import win32process
import win32ui
from PIL import Image

user = ctypes.windll.user32
user.SetProcessDPIAware()


ALLOWED_APPS = {
    "auto": {"antigravity.exe", "antigravity ide.exe"},
    "antigravity": {"antigravity.exe"},
    "ide": {"antigravity ide.exe"},
}
target_mode = "auto"


def set_target_mode(mode):
    global target_mode, selected, preview
    if mode not in ALLOWED_APPS:
        mode = "auto"
    if mode != target_mode:
        target_mode = mode
        selected = None
        preview = None


def active():
    return window(gui.GetForegroundWindow())


def check_owner(hwnd):
    pid=win32process.GetWindowThreadProcessId(hwnd)[1]
    if psutil.Process(pid).name().lower() not in ALLOWED_APPS.get(target_mode, ALLOWED_APPS["auto"]):
        raise RuntimeError
    return pid


def restore_behind(hwnd):
    # Only called on authenticated frame requests, never by idle polling.
    import win32con as wc
    if not gui.IsIconic(hwnd):
        return
    pid=check_owner(hwnd)
    gui.ShowWindow(hwnd,wc.SW_SHOWNOACTIVATE)
    if check_owner(hwnd)!=pid or gui.IsIconic(hwnd):
        raise RuntimeError
    gui.SetWindowPos(hwnd,wc.HWND_BOTTOM,0,0,0,0,
                     wc.SWP_NOACTIVATE|wc.SWP_NOMOVE|wc.SWP_NOSIZE)


def window(hwnd):
    if not hwnd or not gui.IsWindowVisible(hwnd) or gui.IsIconic(hwnd):
        raise RuntimeError
    check_owner(hwnd)
    _, _, width, height = gui.GetClientRect(hwnd)
    if min(width, height) < 80:
        raise RuntimeError
    return hwnd, width, height


selected = None
background = False
preview = None

def accept_preview(hwnd,data):
    global preview
    import time
    target=window(hwnd)
    if hwnd != selected:
        return
    x,y=gui.ClientToScreen(hwnd,(0,0))
    l,t,r,b=gui.GetWindowRect(hwnd)
    image=Image.open(io.BytesIO(data))
    sx,sy=image.width/(r-l),image.height/(b-t)
    if abs(sx-sy)>0.1:
        return
    image=image.crop((round((x-l)*sx),round((y-t)*sy),round((x-l+target[1])*sx),round((y-t+target[2])*sy)))
    if max(v-u for u,v in image.getextrema())<8:
        return
    out=io.BytesIO()
    image.convert("RGB").save(out,"JPEG",quality=90)
    preview=(target,time.monotonic(),out.getvalue())

def valid(target):
    try:
        return (background and selected==target[0] and window(target[0])==target) or foreground(target)
    except Exception:
        return False



def _find_dialog(pid=None):
    dialogs = []
    def collect(hwnd, _):
        try:
            if gui.IsWindowVisible(hwnd) and not gui.IsIconic(hwnd) and gui.GetClassName(hwnd) == "#32770":
                owner_pid = check_owner(hwnd)
                if pid is None or owner_pid == pid:
                    dialogs.append(window(hwnd))
        except Exception:
            pass
        return True
    gui.EnumWindows(collect, None)
    return max(dialogs, key=lambda t: t[1]*t[2]) if dialogs else None


def source_window(restore=False):
    global selected
    try:
        current = active()
        selected = current[0]
        return current
    except Exception:
        pass
    if selected and gui.IsWindow(selected):
        try:
            pid = check_owner(selected)
            if gui.GetClassName(selected) != "#32770":
                dlg = _find_dialog(pid)
                if dlg:
                    selected = dlg[0]
                    return dlg
        except Exception:
            pass
        if restore:
            restore_behind(selected)
        return window(selected)
    dlg = _find_dialog()
    if dlg:
        selected = dlg[0]
        return dlg
    choices = []
    minimized = []
    def collect(hwnd, _):
        try:
            if gui.GetWindowTextLength(hwnd):
                if restore and gui.IsWindowVisible(hwnd) and gui.IsIconic(hwnd):
                    check_owner(hwnd)
                    minimized.append(hwnd)
                else:
                    choices.append(window(hwnd))
        except Exception:
            pass
        return True
    gui.EnumWindows(collect, None)
    if not choices and minimized:
        restore_behind(minimized[0])
        choices.append(window(minimized[0]))
    chosen = max(choices, key=lambda t: t[1]*t[2])
    selected = chosen[0]
    return chosen


def foreground(target):
    try:
        return active() == target
    except Exception:
        return False


def capture():
    import win32con as wc
    hwnd, width, height = source_window(restore=background)
    import time
    sample=preview
    if sample and sample[0]==(hwnd,width,height) and time.monotonic()-sample[1]<1.8 and not foreground(sample[0]):
        return sample[2],sample[0]
    is_dialog = gui.GetClassName(hwnd) == "#32770"
    is_fg = foreground((hwnd, width, height))
    handle = gui.GetDC(0 if (is_dialog and is_fg) else hwnd)
    source = win32ui.CreateDCFromHandle(handle)
    dest = source.CreateCompatibleDC()
    bitmap = win32ui.CreateBitmap()
    try:
        bitmap.CreateCompatibleBitmap(source, width, height)
        old = dest.SelectObject(bitmap)
        if is_dialog and is_fg:
            sx, sy = gui.ClientToScreen(hwnd, (0, 0))
            dest.BitBlt((0, 0), (width, height), source, (sx, sy), wc.SRCCOPY)
            if window(hwnd) != (hwnd, width, height):
                raise RuntimeError
        else:
            ok = user.PrintWindow(hwnd, dest.GetSafeHdc(), 3)
            if not ok and is_dialog:
                ok = user.PrintWindow(hwnd, dest.GetSafeHdc(), 1) or user.PrintWindow(hwnd, dest.GetSafeHdc(), 0)
            if not ok or window(hwnd) != (hwnd, width, height):
                raise RuntimeError
        dest.SelectObject(old)
        image = Image.frombuffer("RGB", (width, height), bitmap.GetBitmapBits(True),
                                 "raw", "BGRX", 0, 1)
        image.thumbnail((3200, 2200))
        out = io.BytesIO()
        image.save(out, "JPEG", quality=91, subsampling=0)
        return out.getvalue(), (hwnd, width, height)
    finally:
        dest.DeleteDC()
        source.DeleteDC()
        gui.ReleaseDC(0 if (is_dialog and is_fg) else hwnd, handle)
        gui.DeleteObject(bitmap.GetHandle())


def control(target, action, x, y, text):
    if not valid(target):
        raise RuntimeError
    hwnd, w, h = target
    if action == "tap":
        point = gui.ClientToScreen(hwnd, (int(x*(w-1)), int(y*(h-1))))
        if background and not foreground(target):
            child=hwnd
            for _ in range(10):
                inside=gui.ChildWindowFromPointEx(child,gui.ScreenToClient(child,point),7)
                if not inside or inside==child:
                    break
                child=inside
        else:
            child = gui.WindowFromPoint(point)
        if child != hwnd and not gui.IsChild(hwnd, child):
            raise RuntimeError
        a, b = gui.ScreenToClient(child, point)
        pos = (a & 65535) | ((b & 65535) << 16)
        for msg, flag in [(512, 0), (513, 1), (514, 0)]:
            gui.PostMessage(child, msg, flag, pos)
        return
    # Send only to the focused control inside the verified window.
    thread = win32process.GetWindowThreadProcessId(hwnd)[0]
    class Info(ctypes.Structure):
        _fields_ = [("size", ctypes.c_uint), ("flags", ctypes.c_uint),
                    ("handles", ctypes.c_void_p * 6), ("rect", ctypes.c_int * 4)]
    info = Info()
    info.size = ctypes.sizeof(info)
    if not user.GetGUIThreadInfo(thread, ctypes.byref(info)):
        raise RuntimeError
    focus = info.handles[1]
    if not focus and background:
        focus=hwnd
    if not focus or (focus != hwnd and not gui.IsChild(hwnd, focus)):
        raise RuntimeError
    if action == "text":
        text = text.replace("\r\n", "\n").replace("\r", "\n")
        if not text.replace("\n", "").isprintable():
            raise ValueError
        for unit in memoryview(text.encode("utf-16-le")).cast("H"):
            if not valid(target):
                raise RuntimeError
            gui.PostMessage(focus, 258, 13 if unit == 10 else unit, 1)
    else:
        key = {"enter":13, "back":8, "up":33, "down":34, "esc":27}[action]
        scan = user.MapVirtualKeyW(key, 0) << 16
        gui.PostMessage(focus, 256, key, scan | 1)
        gui.PostMessage(focus, 257, key, scan | 1 | -1073741824)

