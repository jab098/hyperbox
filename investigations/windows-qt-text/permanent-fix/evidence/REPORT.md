# Permanent Windows font rendering fix — research and verification

Issue: [Hyperbox #564](https://github.com/daedlock/hyperbox/issues/564). Upstream's issue had not yet been accepted when the investigation began. This work uses a standalone Qt candidate and synthetic diagnostic code. It does not change Hyperbox production source or its packaging.

## Proposed patch

[qtquick-windows-grayscale.patch](../qtquick-windows-grayscale.patch) applies to Qt Declarative v6.12.0. In `QSGDefaultGlyphNode::update()`, for the default native antialiasing mode, select `QFontEngine::Format_A8` only when the OS is Windows, the actual font engine is DirectWrite, its default mask format is unspecified, and Qt's existing `QRasterPaintEngine::clearTypeFontsEnabled()` returns false. The color-font branch and explicitly selected antialiasing modes are separate and retain their existing behavior. The helper uses the existing cached Windows font-smoothing preference, matching Qt's raster paint engine. A complete application restart is required to pick up a changed Windows smoothing preference, as already applies to Qt's cached setting.

This keeps the same DirectWrite fonts, fallback, glyph shaping, hinting, metrics and positioning. Qt creates its existing native single-channel glyph texture and uses its existing grayscale blend shader. DirectWrite already has an implementation of `alphaMapForGlyph` that converts its coverages into a grayscale mask. Native glyph atlas caching and GPU batching remain enabled. Grayscale cached texture storage uses an 8-bit coverage channel instead of a four-byte texture for the subpixel mask. Cold misses still invoke the rasterizer and grayscale conversion.

The Windows guard is compiled out on macOS and Linux. Windows systems with ClearType enabled, explicit antialiasing modes, existing nondefault glyph formats and color glyphs take the original path. Other Qt text rendering modes, including Curve and distance-field rendering, are outside this native mask selection. Hyperbox uses distance-field rendering for some fit-scaled mail pages; that renderer has its own antialiasing mode and the proposed patch does not alter it.

## Why this choice

- Switching the Windows font engine globally to FreeType removes the symptom but changes font metrics and fallback, including text widths seen in the release demo. Keep DirectWrite to retain Windows font behavior.
- Curve rendering removes RGB fringes but Hyperbox ADR 0004 documents a 4–6 ms render-thread cost during motion, whereas native glyph rendering and distance fields cost under 1 ms in its original benchmark. Keep the native atlas.
- Qt distance-field rendering defaults to its own subpixel shader and its rendering quality, cache and metrics differ from native bitmaps. A global render-type switch is unnecessarily broad.
- Removing the QML label's baseline transform, changing hinting or switching interface fonts does not remove the original RGB mask.

## Production integration

The preferred permanent destination is Qt Quick upstream, so future Qt upgrades carry the correction. Qt 6.12.0 is the version pinned by Hyperbox v0.1.76. While an upstream correction is pending, the same source patch can be backported to the pinned Windows Qt build. Hyperbox's release workflow currently downloads Qt's Windows x86_64 and ARM64 SDKs on a Linux runner. A backport would need reproducible, architecture-matched Qt Quick builds keyed by the Qt tag, patch and architecture. Only the Windows packaging inputs would select the corresponding patched DLL before `packaging/windows/deploy.py` and the normal package signing and updater steps. Both architectures would require release-package verification before distribution.

The change is in a private implementation of Qt Quick. It introduces no new public API or settings, and Qt already keys its texture glyph caches by mask format, transform and color. It also already uses A8 in native outlined, raised and sunken text materials. The `QFont::NoAntialias` DirectWrite strategy still uses the existing aliased raster path before grayscale conversion. Other QtQuick rendering APIs and the platform font database are outside the change.

Hyperbox's development benchmark (`hyperbox-bench`) on a real display, including scroll, list resizing, opening threads, tooltip and theme switching, remains a release acceptance check for an actual integration. The hosted-runner renderer benchmark below isolates the changed path. Physical Windows high-refresh/mixed-DPI acceptance and the normal architecture-specific packaged release tests are additional verification before shipping. Upstream issue #564 remains open and unaccepted as of this investigation, so these diagnostics are maintained separately from the production branch.

## Native graphics policy verification

[Windows and Linux diagnostic run](https://github.com/jab098/hyperbox/actions/runs/51170158662) passed. The diagnostic creates the same Qt Quick native QSGGlyphNode using shaped QTextLayout runs, and uses Qt's existing GrayAntialiasing branch under precisely the proposed Windows condition. The C++ font layout metrics (30 cases) record font family, style, glyph IDs and positions, width, ascent/descent and text cursor positions. QGlyphRun enumeration varies unordered between processes; runs were sorted by their complete JSON representation before comparison.

Inputs include bundled Geist, Segoe UI, Arial, Times New Roman, Consolas and Segoe UI Emoji, Latin ligatures and accented characters, Arabic, Hebrew, Hindi, Japanese, Chinese, Korean, emoji and mixed fallback. Both dark and light backgrounds were rendered.

| Native policy comparison | Pixel result | Layout result |
| --- | --- | --- |
| Windows standard smoothing, 100% DPR | 529 colored pixels → 0 in first sample | 30/30 identical |
| Windows standard smoothing, 150% DPR | 751 → 0 | 30/30 identical |
| Windows standard smoothing, 200% DPR | 970 → 0 | 30/30 identical |
| Windows ClearType enabled, 150% | Entire 1200×705 screenshot identical | 30/30 identical |
| Windows ARM64 standard smoothing, 100%, 150% and 200% DPR | 529, 751 and 970 colored pixels → 0, respectively | 90/90 identical (30/scale) |
| Windows ARM64 ClearType enabled, 150% | Entire 1200×705 screenshot identical | 30/30 identical |
| macOS 200% DPR (local native Qt) | Entire 1600×940 screenshot identical | 30/30 identical |
| Linux 150% DPR (Xvfb, Qt Quick) | Entire 1200×705 screenshot identical | 30/30 identical |

The Windows color-emoji-only row was pixel-identical at all three tested scales. The diagnostic recorded 28 grayscale DirectWrite runs and four untouched color runs with standard smoothing, zero grayscale overrides with ClearType enabled, and zero grayscale overrides on both macOS and Linux.

[Windows ARM64 diagnostic run](https://github.com/jab098/hyperbox/actions/runs/51172626725) passed using the same ARM64 Qt 6.12.0 SDK used for Hyperbox's ARM64 distribution. The probe PE header was verified as `AA64 machine (ARM64)`. Its native Direct3D 11 results reproduced the x64 measurements, including identical color emoji at all three scales and identical ClearType-on output. The original artifacts are in `windows-arm64-policy/`.

## Performance

Three repetitions of a native Qt Quick 10,000-row reused delegate list, animated over 100,000 logical pixels on each platform. The medians of per-run 95th-percentile frame interval and native glyph-node update times are reported below. This is a focused renderer benchmark, not Hyperbox's full release performance suite. Virtualized GPU/desktop results do not characterize a high-refresh physical Windows display precisely.

| Platform | Frame interval p95 original | Frame interval p95 candidate | Native glyph node p95 original | Native glyph node p95 candidate |
| --- | ---: | ---: | ---: | ---: |
| Windows | 33.336 ms | 32.547 ms | 0.00990 ms | 0.01040 ms |
| Windows ARM64 | 32.021 ms | 31.917 ms | 0.00360 ms | 0.00380 ms |
| macOS | 10.358 ms | 10.445 ms | 0.00613 ms | 0.00508 ms |
| Linux | 16.664 ms | 16.696 ms | 0.00140 ms | 0.00141 ms |

Windows p95 frame intervals for original runs: 32.603, 33.336, 33.721 ms. Candidate runs: 32.547, 33.059, 32.544 ms. Native glyph-node update time differs by approximately half a microsecond at the p95, with no observed practical scrolling/frame-time penalty. The small fluctuation on macOS/Linux occurred without any policy branch being executed. The patch does not compile a platform check or alter any code path on those systems.

Windows ARM64 p95 frame intervals for original runs: 31.996, 32.060, 32.021 ms. Candidate runs: 32.008, 31.917, 31.826 ms. Native glyph-node p95 difference was 0.2 microseconds.

## Compiled Qt Quick verification (Windows x64)

The actual patched Qt Quick v6.12.0 DLL was built successfully in [run 51174330474](https://github.com/jab098/hyperbox/actions/runs/51174330474) and its SHA-256 checksum (`677d3cccc9ab3f6bcfabe78a21996349e250b5053f104a0620e4fe2b839a8693`) was verified before [the compiled-candidate test](https://github.com/jab098/hyperbox/actions/runs/51174496342). The first build attempt exposed a missing Vulkan SDK header dependency. The retry added the official Vulkan headers and retained the Qt SDK's enabled graphics features. Both the rebuilt library and its application verification job completed successfully.

The compiled library was tested with ordinary QML `Text`, `TextInput` with selected text, and rich `TextEdit`, all using native rendering. In the table, colored pixels are pixels with a maximum RGB channel difference greater than 10 in fixed neutral text regions. The first sample was Geist at 12 logical pixels.

| Effective scale, ClearType off | Dark first sample, original → patched | Light first sample, original → patched | TextInput unselected text, original → patched | Rich TextEdit text, original → patched |
| --- | ---: | ---: | ---: | ---: |
| 100% | 529 → 0 | 529 → 0 | 840 → 0 | 794 → 0 |
| 150% | 751 → 0 | 759 → 0 | 1150 → 0 | 1096 → 0 |
| 200% | 970 → 0 | 970 → 0 | 1416 → 0 | 1389 → 0 |

The 30 font layout cases were identical at every scale and with ClearType enabled. The color emoji row was exactly identical at every scale. With ClearType enabled at 150%, the entire standard-QML screenshot (1200×705 pixels) was identical. Selection highlighting, mixed scripts, editable text, font differences and rich formatting were visible with both DLLs.

The actual compiled candidate's standard-QML 10,000-row benchmark was repeated three times per DLL. The median of the per-run frame p95 was **33.431 ms original and 33.133 ms patched**; median frame mean was 23.092 ms original and 22.643 ms patched. The three stock p95 runs were 33.076, 33.431 and 43.782 ms. The three patched runs were 33.133, 34.212 and 32.816 ms. Median per-run maximum was 47.083 ms stock and 48.082 ms patched, within the spread of the six runs. These hosted-runner comparisons observed no practical scrolling regression.

## Official release smoke test

The same compiled DLL was substituted for `Qt6Quick.dll` in the unmodified official Hyperbox 0.1.76 Windows x86_64 portable package. Each of the eight launches used a fresh demo-only profile, a 1920×1080 Windows desktop, a verified effective 150% scale and Windows standard smoothing or ClearType. All captured windows belonged to the running Hyperbox process. The original and patched binary loaded successfully with the rest of the release DLLs unchanged.

| Fixed text region | Original RGB-fringe pixels | Patched RGB-fringe pixels |
| --- | ---: | ---: |
| Sidebar Drafts | 308 | 0 |
| Sidebar Starred | 321 | 0 |
| Mail list sender | 559 | 0 |
| Archive toolbar action | 318 | 0 |
| Move toolbar action | 229 | 0 |
| Reader subject | 1890 | 0 |
| Plain-text demo reader first line | 3564 | 0 |

These counts were identical in both the light and dark themes. Text wrapping and placement visually matched. The native reader title and plain-text content honor the smoothing preference under the same condition as the list and sidebar. The HTML fit-scaled renderer remains outside the source change.

For ClearType enabled, the entire 1920×1040 app screenshot was pixel-identical in each theme (zero changed pixels in each comparison). Both DLLs displayed the 16-thread sample inbox, returned one result after typing `flight`, and opened the compose dialog with the expected account, recipient field and formatting controls. The smoke test stops at the compose dialog and uses no real accounts. Mouse-hover tooltips and cursor blink naturally varied in some of the ClearType-off captures, so fixed text regions were used for the numeric comparison.

Visual and raw evidence is saved in `compiled-verification/`. The [pixel-magnified comparison](compiled-150-percent-comparison.png) uses only the original and patched synthetic Windows demo frames, with integer nearest-neighbor enlargement. The full screenshots are [dark original](compiled-verification/candidate-release-output/stock-off-dark.png), [dark patched](compiled-verification/candidate-release-output/patched-off-dark.png), [light original](compiled-verification/candidate-release-output/stock-off-light.png) and [light patched](compiled-verification/candidate-release-output/patched-off-light.png).

## References

- [Qt Quick default glyph selection](https://github.com/qt/qtdeclarative/blob/v6.12.0/src/quick/scenegraph/qsgdefaultglyphnode.cpp#L99-L132)
- [Qt raster engine's existing ClearType preference](https://github.com/qt/qtbase/blob/v6.12.0/src/gui/painting/qpaintengine_raster.cpp#L125-L145)
- [DirectWrite's existing grayscale coverage implementation](https://github.com/qt/qtbase/blob/v6.12.0/src/gui/text/windows/qwindowsfontenginedirectwrite.cpp#L800-L823)
- [Hyperbox native text and performance ADR](https://github.com/daedlock/hyperbox/blob/v0.1.76/docs/adr/0004-native-text-and-threaded-render-loop.md)
- [Qt 6.12.1 DirectWrite source](https://github.com/qt/qtbase/blob/v6.12.1/src/gui/text/windows/qwindowsfontenginedirectwrite.cpp) still explicitly requests ClearType glyph analysis, and [Qt Quick glyph selection](https://github.com/qt/qtdeclarative/blob/v6.12.1/src/quick/scenegraph/qsgdefaultglyphnode.cpp) still defaults to the engine's mask format without checking Windows smoothing. A minor Qt upgrade alone is not established to fix this.
