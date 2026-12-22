"""Capture the shipped Label.qml with Qt 6.12 on a Windows runner.
Only synthetic labels are drawn. Each invocation runs in a fresh Qt process.
"""
import argparse
import ctypes
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--scale", default="1.5")
parser.add_argument("--engine", choices=["native", "freetype", "gdi"], default="native")
parser.add_argument("--smoothing", choices=["standard", "cleartype"], default="standard")
parser.add_argument("--output", type=Path, required=True)
args = parser.parse_args()
args.output.mkdir(parents=True, exist_ok=True)
os.environ["QT_SCALE_FACTOR"] = args.scale
os.environ["QSG_RENDER_LOOP"] = "threaded"
os.environ["QSG_INFO"] = "1"
if args.engine != "native":
    os.environ["QT_QPA_PLATFORM"] = "windows:fontengine=" + args.engine

# By design this is only run on a disposable Windows Actions runner.
user32 = ctypes.WinDLL("user32", use_last_error=True)
spi = user32.SystemParametersInfoW
spi.argtypes = [ctypes.c_uint, ctypes.c_uint, ctypes.c_void_p, ctypes.c_uint]
spi.restype = ctypes.c_bool
wanted = 1 if args.smoothing == "standard" else 2
assert spi(0x004B, 1, None, 3), ctypes.get_last_error()
assert spi(0x200B, 0, ctypes.c_void_p(wanted), 3), ctypes.get_last_error()
smoothing_type = ctypes.c_uint()
smoothing = ctypes.c_int()
assert spi(0x200A, 0, ctypes.byref(smoothing_type), 0)
assert spi(0x004A, 0, ctypes.byref(smoothing), 0)
assert smoothing_type.value == wanted and smoothing.value != 0

from PySide6.QtCore import QTimer, QUrl, qVersion
from PySide6.QtGui import QFontDatabase, QGuiApplication
from PySide6.QtQuick import QQuickView
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
app = QGuiApplication([])
for font in sorted((ROOT / "crates/ui/fonts").glob("Geist-*.ttf")):
    assert QFontDatabase.addApplicationFont(str(font)) >= 0

SIZES = [12, 13, 14, 16, 17, 20]
MODES = ["native-default", "native-no-hinting", "native-untranslated", "qt", "curve"]
CELL_W, CELL_H, TOP = 100, 38, 25
QML = """import QtQuick
import Hyperbox.Ui
Rectangle {
    width: 500
    height: 253
    color: "#222222"
    property var modes: ["native-default", "native-no-hinting", "native-untranslated", "qt", "curve"]
    property var sizes: [12, 13, 14, 16, 17, 20]
    Repeater {
        model: 5
        Text {
            x: index * 100 + 7; y: 5
            font.pixelSize: 10; color: "#aaaaaa"
            renderType: Text.CurveRendering
            text: modes[index]
        }
    }
    Repeater {
        model: 30
        Item {
            id: cell
            required property int index
            readonly property int col: index % 5
            readonly property int row: Math.floor(index / 5)
            x: col * 100
            y: 25 + row * 38
            width: 100; height: 38
            QtObject {
                id: sampleStyle
                property font font: Qt.font({family: "Geist", pixelSize: sizes[cell.row], weight: 400})
                property real lineHeight: Math.round(sizes[cell.row] * 1.3)
            }
            Label {
                visible: parent.col !== 2
                x: 7; anchors.verticalCenter: parent.verticalCenter
                style: sampleStyle
                text: "Drafts"
                font.hintingPreference: parent.col === 1 ? Font.PreferNoHinting : Font.PreferDefaultHinting
                renderType: parent.col === 3 ? Text.QtRendering : parent.col === 4 ? Text.CurveRendering : Text.NativeRendering
            }
            Text {
                visible: parent.col === 2
                x: 7; anchors.verticalCenter: parent.verticalCenter
                text: "Drafts"
                font: sampleStyle.font
                lineHeight: sampleStyle.lineHeight
                lineHeightMode: Text.FixedHeight
                color: "#f3f3f3"
                renderType: Text.NativeRendering
            }
        }
    }
}
"""
THEME = """pragma Singleton
import QtQuick
QtObject {
    readonly property color fg: "#f3f3f3"
    readonly property QtObject text: QtObject {
        readonly property QtObject body: QtObject {
            property font font: Qt.font({family:"Geist",pixelSize:14})
            readonly property real lineHeight: 22
        }
    }
}
"""

with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    module = root / "Hyperbox/Ui"
    module.mkdir(parents=True)
    shutil.copyfile(ROOT / "crates/ui/qml/foundation/Label.qml", module / "Label.qml")
    (module / "qmldir").write_text("module Hyperbox.Ui\nsingleton Theme 1.0 Theme.qml\nLabel 1.0 Label.qml\n", encoding="utf-8")
    (module / "Theme.qml").write_text(THEME, encoding="utf-8")
    scene = root / "probe.qml"
    (scene).write_text(QML, encoding="utf-8")
    view = QQuickView()
    view.engine().addImportPath(str(root))
    view.setSource(QUrl.fromLocalFile(str(scene)))
    if not view.rootObject():
        raise RuntimeError([error.toString() for error in view.errors()])
    view.show()
    key = f"{args.engine}-{args.smoothing}-{args.scale}"
    path = args.output / (key + ".png")
    def capture():
        image = view.grabWindow()
        if image.isNull() or not image.save(str(path)):
            app.exit(1)
        else:
            app.exit(0)
    QTimer.singleShot(1900, capture)
    code = app.exec()
    if code != 0:
        sys.exit(code)
    meta = {"qt": qVersion(), "smoothing_enabled": bool(smoothing.value),
            "smoothing_type": smoothing_type.value, "engine": args.engine,
            "requested_scale": args.scale, "window_dpr": view.devicePixelRatio(),
            "graphics_api": str(view.rendererInterface().graphicsApi())}
    view_dpr = view.devicePixelRatio()
    view.close()
    del view

im = Image.open(path).convert("RGB")
ratio = im.width / 500
if abs(ratio - view_dpr) > 0.02:
    raise RuntimeError(f"Capture clipped: {im.size}, expected DPR {view_dpr}")
meta["image_size"] = list(im.size)
meta["pixel_ratio_from_capture"] = ratio
metrics = []
for row, size in enumerate(SIZES):
    for col, mode in enumerate(MODES):
        box = tuple(round(x * ratio) for x in (CELL_W * col, TOP + CELL_H * row,
                    CELL_W * (col + 1), TOP + CELL_H * (row + 1)))
        pixels = list(im.crop(box).get_flattened_data())
        ink = [px for px in pixels if max(abs(v - 34) for v in px) > 15]
        if len(ink) < 50:
            raise RuntimeError(f"No reliable text in {size=} {mode=} {box=}")
        chromatic = [px for px in ink if max(px) - min(px) > 10]
        metrics.append({"size": size, "mode": mode, "ink": len(ink),
                        "fraction_chromatic": round(len(chromatic) / len(ink), 3),
                        "maximum_chroma": max(max(px) - min(px) for px in ink)})
meta["metrics"] = metrics
(args.output / (key + ".json")).write_text(json.dumps(meta, indent=2))
print(json.dumps(meta, indent=2))
