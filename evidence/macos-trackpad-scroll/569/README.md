# Hyperbox #569 — Stop at the end of system momentum

Native Cocoa demo capture on macOS 27.0.1, MacBook Pro M5 Pro, Qt 6.12.0, DPR 2. Debug build on upstream `5b286488f6108649e619ee43e7052bf2b4d7d22f`. The fixed build uses only `07707ef8`. The physical trackpad check used a local preview with all three fixes.

The test opened Settings → Appearance with full motion. The native capture host sent four updates totaling 32 points, then eight momentum packets totaling 46 points, at 25 ms intervals. Both builds used the existing factor of 2.5. Both reached 195 points at ScrollEnd. The test measured the travel between 50 and 350 ms after ScrollEnd. In the stationary test a zero-distance ScrollBegin and ScrollUpdate arrived at 50 ms. A one-point movement was a separate control.

Theme | Input after ScrollEnd | Before (pt) | Fixed (pt)
--- | --- | ---: | ---:
dark | no contact | 58.1 | 0.0
dark | touch | 46.4 | 0.0
dark | touch stationary | 45.0 | 0.0
dark | touch move | 2.5 | 2.5
dark | reduced touch | 0.0 | 0.0
light | no contact | 57.1 | 0.0
light | touch | 45.8 | 0.0
light | touch stationary | 57.1 | 0.0
light | touch move | 2.5 | 2.5
light | reduced touch | 0.0 | 0.0


[Stationary touch replay](hold.mp4)

The video shows upstream above the fix. The dark screenshots show the held touch during a separate capture run. The light screenshots show Settings after the final reduced-motion control. Use the measurement logs for timing.

Use `SettingsTiming.qml` with `HYPERBOX_DEMO_COPIES=4` and `1280 832`. The `SettingsFilm.qml` driver captures frames for the clip.

## Reproduction

Copy the drivers into `evidence/macos-trackpad-scroll/569/` in the source checkout. Build the capture host with `python3 tools/hb.py build capture`. Set `HYPERBOX_CAPTURE_PLATFORM=cocoa` and `RUST_LOG=info,qt=debug`. Use a fresh TMPDIR and a separate output folder per run. Run `python3 tools/hb.py capture <driver> <output.png> <width> <height> dark` and repeat with light. The baseline used the QML embedded in the original build. The fixed run used the source QML. The demo inputs went through WheelInput and QWindowSystemInterface.

| Theme | Before | After |
| --- | --- | --- |
| Dark | [Screenshot](before-dark.png) · [Measurements](before-dark.txt) | [Screenshot](after-dark.png) · [Measurements](after-dark.txt) |
| Light | [Screenshot](before-light.png) · [Measurements](before-light.txt) | [Screenshot](after-light.png) · [Measurements](after-light.txt) |

[Regression failures before the fix](before-tests.txt) · [Focused tests](focused.txt) · [Gate comparison](gate-comparison.txt)
