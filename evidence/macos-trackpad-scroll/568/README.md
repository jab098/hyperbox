# Hyperbox #568 — Return from the edge during momentum

Native Cocoa demo capture on macOS 27.0.1, MacBook Pro M5 Pro, Qt 6.12.0, DPR 2. Debug build on upstream `5b286488f6108649e619ee43e7052bf2b4d7d22f`. The fixed build uses only `186810b0`. The physical trackpad check used a local preview with all three fixes.

The native capture host loaded 2,000 demo threads. It waited for the last page and its footer before measuring the bottom edge. The test sent six outward updates totaling 108 points and a 40-packet momentum tail totaling 123 points. The interval was 25 ms. The first momentum packet used ScrollUpdate, as Cocoa does, followed by ScrollMomentum. The bottom replay reversed the direction. The arrival case started 120 points inside the list.

The first ScrollMomentum should release a held stretch. In the light run the top and bottom returned in about 201 ms. The original view took about 1,242 ms. The reader returned in 217 ms. Both builds used the same 2.5 multiplier. The table measures the time from the first ScrollMomentum to the first frame less than 0.5 points from rest. The video runs have separate frame capture overhead.

Theme | Surface | Before (ms) | Fixed (ms) | Final offset (pt)
--- | --- | ---: | ---: | ---:
dark | Inbox-top | 1125.8 | 216.5 | 0
dark | Inbox-bottom | 1141.4 | 217.6 | 0
dark | Inbox-arrival | 1191.0 | 176.2 | 0
dark | Reader-top | 1240.7 | 216.5 | 0
dark | Reader-bottom | 1241.8 | 217.6 | 0
light | Inbox-top | 1241.6 | 200.9 | 0
light | Inbox-bottom | 1241.4 | 200.9 | 0
light | Inbox-arrival | 1216.7 | 174.8 | 0
light | Reader-top | 1241.6 | 216.7 | 0
light | Reader-bottom | 1239.1 | 216.6 | 0


[Top of the Inbox](Inbox-top.mp4) · [Bottom of the Inbox](Inbox-bottom.mp4)

The videos show upstream above the fix. The dark screenshots show the Inbox during momentum. The light screenshots show the reader after the return. Use the measurement logs for timing.

Use `TimingSolo.qml` with `HYPERBOX_DEMO_COPIES=125` and `1280 700`. The `EdgeSolo.qml` driver captures frames for the clips.

## Reproduction

Copy the drivers into `evidence/macos-trackpad-scroll/568/` in the source checkout. Build the capture host with `python3 tools/hb.py build capture`. Set `HYPERBOX_CAPTURE_PLATFORM=cocoa` and `RUST_LOG=info,qt=debug`. Use a fresh TMPDIR and a separate output folder per run. Run `python3 tools/hb.py capture <driver> <output.png> <width> <height> dark` and repeat with light. The baseline used the QML embedded in the original build. The fixed run used the source QML. The demo inputs went through WheelInput and QWindowSystemInterface.

| Theme | Before | After |
| --- | --- | --- |
| Dark | [Screenshot](before-dark.png) · [Measurements](before-dark.txt) | [Screenshot](after-dark.png) · [Measurements](after-dark.txt) |
| Light | [Screenshot](before-light.png) · [Measurements](before-light.txt) | [Screenshot](after-light.png) · [Measurements](after-light.txt) |

[Regression failures before the fix](before-tests.txt) · [Focused tests](focused.txt) · [Gate comparison](gate-comparison.txt)
