"""Capture the official Hyperbox release with isolated demo data on Windows."""
import ctypes
import ctypes.wintypes as wt
import json
import os
import shutil
import hashlib
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import winreg
from PIL import ImageGrab, ImageStat
import urllib.request
import zipfile

ROOT = Path("candidate-release-output").resolve()
CANDIDATE = Path(sys.argv[1]).resolve()
assert CANDIDATE.is_file()
ROOT.mkdir(exist_ok=True)
PATH = "https://github.com/daedlock/hyperbox/releases/download/v0.1.76/Hyperbox-0.1.76-windows-x86_64-Portable.zip"
user = ctypes.WinDLL("user32", use_last_error=True)
try:
    user.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))
except AttributeError:
    user.SetProcessDPIAware()
callback_type = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
user.EnumWindows.argtypes = [callback_type, wt.LPARAM]
user.GetWindowThreadProcessId.argtypes = [wt.HWND, ctypes.POINTER(wt.DWORD)]
user.GetWindowRect.argtypes = [wt.HWND, ctypes.POINTER(wt.RECT)]
user.IsWindowVisible.argtypes = [wt.HWND]
user.GetForegroundWindow.restype = wt.HWND
user.ShowWindow.argtypes = [wt.HWND, ctypes.c_int]
user.SetForegroundWindow.argtypes = [wt.HWND]
user.SetWindowPos.argtypes = [wt.HWND, wt.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_uint]
user.SystemParametersInfoW.argtypes = [wt.UINT, wt.UINT, ctypes.c_void_p, wt.UINT]
user.SystemParametersInfoW.restype = wt.BOOL

class DevMode(ctypes.Structure):
    _fields_ = [
        ("dmDeviceName", wt.WCHAR * 32), ("dmSpecVersion", wt.WORD),
        ("dmDriverVersion", wt.WORD), ("dmSize", wt.WORD), ("dmDriverExtra", wt.WORD),
        ("dmFields", wt.DWORD), ("dmPositionX", wt.LONG), ("dmPositionY", wt.LONG),
        ("dmDisplayOrientation", wt.DWORD), ("dmDisplayFixedOutput", wt.DWORD),
        ("dmColor", wt.SHORT), ("dmDuplex", wt.SHORT), ("dmYResolution", wt.SHORT),
        ("dmTTOption", wt.SHORT), ("dmCollate", wt.SHORT), ("dmFormName", wt.WCHAR*32),
        ("dmLogPixels", wt.WORD), ("dmBitsPerPel", wt.DWORD), ("dmPelsWidth", wt.DWORD),
        ("dmPelsHeight", wt.DWORD), ("dmDisplayFlags", wt.DWORD),
        ("dmDisplayFrequency", wt.DWORD), ("dmICMMethod", wt.DWORD),
        ("dmICMIntent", wt.DWORD), ("dmMediaType", wt.DWORD), ("dmDitherType", wt.DWORD),
        ("dmReserved1", wt.DWORD), ("dmReserved2", wt.DWORD), ("dmPanningWidth", wt.DWORD),
        ("dmPanningHeight", wt.DWORD),
    ]

# A disposable VM display sometimes starts at 1024x768; try a supported larger
# mode to fit the three-pane layout at 150% DPI, and record what actually happens.
mode = DevMode()
mode.dmSize = ctypes.sizeof(mode)
if user.EnumDisplaySettingsW(None, -1, ctypes.byref(mode)):
    mode.dmPelsWidth = 1920
    mode.dmPelsHeight = 1080
    mode.dmFields = 0x80000 | 0x100000
    result = user.ChangeDisplaySettingsW(ctypes.byref(mode), 0)
    print("Display resize status", result, flush=True)

assert user.SystemParametersInfoW(0x004B, 1, None, 3)
assert user.SystemParametersInfoW(0x200B, 0, ctypes.c_void_p(1), 3)
smoothing = ctypes.c_uint()
assert user.SystemParametersInfoW(0x200A, 0, ctypes.byref(smoothing), 0) and smoothing.value == 1
with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize") as key:
    winreg.SetValueEx(key, "AppsUseLightTheme", 0, winreg.REG_DWORD, 0)

def pid(hwnd):
    value = wt.DWORD()
    user.GetWindowThreadProcessId(hwnd, ctypes.byref(value))
    return value.value

def rect(hwnd):
    region = wt.RECT()
    assert user.GetWindowRect(hwnd, ctypes.byref(region))
    return (region.left, region.top, region.right, region.bottom)

def window_for(process):
    candidates = []
    @callback_type
    def visit(hwnd, _):
        if user.IsWindowVisible(hwnd) and pid(hwnd) == process:
            x, y, r, b = rect(hwnd)
            if r-x > 350 and b-y > 300:
                candidates.append(((r-x)*(b-y), hwnd))
        return True
    user.EnumWindows(visit, 0)
    return max(candidates)[1] if candidates else None

with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    archive = tmp / "release.zip"
    urllib.request.urlretrieve(PATH, archive)
    with zipfile.ZipFile(archive) as package:
        package.extractall(tmp / "release")
    executables = list((tmp / "release").rglob("hyperbox.exe"))
    print("Release executable candidates", [str(p.relative_to(tmp)) for p in executables])
    exe = next(p for p in executables if (p.parent / "Qt6Core.dll").is_file())
    stock = exe.parent / "Qt6Quick.dll"
    backup = tmp / "Qt6Quick.stock.dll"
    shutil.copyfile(stock, backup)
    for patched in (False, True):
        shutil.copyfile(CANDIDATE if patched else backup, stock)
        print("Qt6Quick.dll", "candidate" if patched else "stock", hashlib.sha256(stock.read_bytes()).hexdigest(), flush=True)
        for desired in (1, 2):
            assert user.SystemParametersInfoW(0x200B, 0, ctypes.c_void_p(desired), 3)
            assert user.SystemParametersInfoW(0x200A, 0, ctypes.byref(smoothing), 0) and smoothing.value == desired
            for theme in ("dark", "light"):
                with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize") as key:
                    winreg.SetValueEx(key, "AppsUseLightTheme", 0, winreg.REG_DWORD, 0 if theme == "dark" else 1)
                name = ("patched" if patched else "stock") + ("-off" if desired == 1 else "-on") + "-" + theme
                platform = "windows"
                home = tmp / (name + "-profile")
                home.mkdir()
                (home / "imports").mkdir()
                env = dict(os.environ, QT_SCALE_FACTOR="1.5", QT_QPA_PLATFORM=platform,
                           HYPERBOX_HOME=str(home), HYPERBOX_IMPORT_HOME=str(home/"imports"),
                           HYPERBOX_NO_ANALYTICS="1", QT_LOGGING_RULES="qt.qpa.fonts.debug=true")
                with (ROOT / (name + ".log")).open("w") as log:
                    proc = subprocess.Popen([str(exe), "--demo"], cwd=str(exe.parent),
                                            env=env, stdout=log, stderr=subprocess.STDOUT)
                    try:
                        deadline = time.monotonic() + 35
                        hwnd = None
                        while time.monotonic() < deadline:
                            hwnd = window_for(proc.pid)
                            if hwnd:
                                break
                            if proc.poll() is not None:
                                raise RuntimeError(f"Hyperbox exited with {proc.returncode}")
                            time.sleep(.2)
                        if not hwnd:
                            raise RuntimeError("No visible Hyperbox demo window")
                        user.ShowWindow(hwnd, 3)
                        user.SetForegroundWindow(hwnd)
                        time.sleep(4)
                        screen = ImageGrab.grab().convert("RGB")
                        box = rect(hwnd)
                        x,y,r,b = box
                        image = screen.crop((max(x,0), max(y,0), min(r,screen.width), min(b,screen.height)))
                        if max(ImageStat.Stat(image).stddev) < 5:
                            raise RuntimeError("Blank window")
                        image.save(ROOT / (name + ".png"))
                        if desired == 1 and theme == "dark":
                            # Search and open Compose with real native input. Never send mail.
                            user.SetCursorPos(650, 98)
                            user.mouse_event(0x0002,0,0,0,0); user.mouse_event(0x0004,0,0,0,0)
                            for ch in "FLIGHT":
                                user.keybd_event(ord(ch),0,0,0); user.keybd_event(ord(ch),0,2,0)
                            time.sleep(2)
                            ImageGrab.grab().convert("RGB").crop((max(x,0),max(y,0),min(r,screen.width),min(b,screen.height))).save(ROOT/(name+"-search.png"))
                            user.SetCursorPos(235, 118)
                            user.mouse_event(0x0002,0,0,0,0); user.mouse_event(0x0004,0,0,0,0)
                            time.sleep(2)
                            ImageGrab.grab().convert("RGB").crop((max(x,0),max(y,0),min(r,screen.width),min(b,screen.height))).save(ROOT/(name+"-compose.png"))
                            assert proc.poll() is None
                        data = {"font_engine_requested": platform, "qt_scale_factor":1.5,
                                "qtquick_sha256":hashlib.sha256(stock.read_bytes()).hexdigest(), "patched":patched, "theme":theme,
                                "windows_smoothing_type":smoothing.value, "desktop_size":screen.size,
                                "window_rect":box, "window_foreground":pid(user.GetForegroundWindow())==proc.pid}
                        (ROOT / (name + ".json")).write_text(json.dumps(data,indent=2))
                        print(name,data,flush=True)
                        assert data["window_foreground"], "Foreground capture is not the demo"
                    finally:
                        if proc.poll() is None:
                            subprocess.run(["taskkill", "/PID",str(proc.pid),"/T","/F"],capture_output=True)
                            proc.wait(timeout=10)
                        time.sleep(1)
