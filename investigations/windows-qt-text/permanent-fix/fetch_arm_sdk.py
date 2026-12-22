"""Fetch the same Qt Windows ARM64 cross SDK that Hyperbox distributes."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import subprocess
import sys
import urllib.request

root = Path(sys.argv[1]).resolve()
root.mkdir(parents=True, exist_ok=True)
pkg = "win64_msvc2022_arm64_cross_compiled"
base = "https://download.qt.io/online/qtsdkrepository/windows_x86/desktop/qt6_6120/qt6_6120_msvc2022_arm64_cross_compiled/"
desktop = base + "qt.qt6.6120." + pkg + "/"
shaders = base + "qt.qt6.6120.addons.qtshadertools." + pkg + "/"
parts = [(desktop, "qtbase-"), (desktop, "qtdeclarative-"), (desktop, "qtsvg-"),
         (shaders, "qtshadertools-")]
download = root.parent / "qt-arm-download"
download.mkdir(exist_ok=True)

def fetch(part):
    url, needle = part
    page = urllib.request.urlopen(url, timeout=30).read().decode()
    name = next(n for n in re.findall(r'href="([^"?]*\.7z)"', page) if needle in n)
    archive = download / name
    if not archive.exists():
        urllib.request.urlretrieve(url + name, archive)
    return archive

with ThreadPoolExecutor(max_workers=4) as workers:
    archives = list(workers.map(fetch, parts))
for archive in archives:
    subprocess.run(["7z", "x", "-y", f"-o{root}", str(archive)], check=True,
                   stdout=subprocess.DEVNULL)
assert (root / "bin" / "Qt6Quick.dll").exists()
