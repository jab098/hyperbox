# Reader scroll on thread change

Hyperbox [#570](https://github.com/daedlock/hyperbox/issues/570) on macOS 27.0.1 with Qt 6.12.0. The builds use upstream `5b286488` and the fix at `64e1334e`. All messages are from the bundled demo.

| Theme | Input after the switch | Recording | Before | After |
| --- | --- | --- | --- | --- |
| Dark | Delayed ScrollEnd | [Video](dark.mp4) | [Image](before-dark.png) | [Image](after-dark.png) |
| Light | Late momentum, then ScrollEnd | [Video](light.mp4) | [Image](before-light.png) | [Image](after-light.png) |

The films show upstream on the left and the fix on the right. The label shows the current input phase, reader position in logical points and elapsed time. Each film is a separate run.

[Measurements](measurements.md) · [Gate comparison](gate-comparison.md)

## Replay

Copy the two QML drivers into `evidence/reader-scroll-on-thread-change/570/` in the checkout. Build the capture host and run from the checkout root with the macOS build environment set up. Each run uses a new temporary folder and four copies of the demo mail.

```sh
python3 tools/hb.py build capture
export HYPERBOX_CAPTURE_PLATFORM=cocoa
export HYPERBOX_DEMO_COPIES=4
TMPDIR="$(mktemp -d)" python3 tools/hb.py capture evidence/reader-scroll-on-thread-change/570/Measure.qml /tmp/reader-dark.png 1280 480 dark
TMPDIR="$(mktemp -d)" python3 tools/hb.py capture evidence/reader-scroll-on-thread-change/570/Measure.qml /tmp/reader-late-dark.png 1280 480 dark
TMPDIR="$(mktemp -d)" python3 tools/hb.py capture evidence/reader-scroll-on-thread-change/570/ClickSwitch.qml /tmp/reader-click-late-dark.png 1280 480 dark
```

The filename selects the input. Use `late-` for an extra momentum packet after the new page appears or `reduced-` for Reduced motion. The driver prints three results. The final position is `finalY`. Each run first checks the second thread's position without a swipe.

The reader receives two updates of −12 and −14 points, then two momentum packets of −16 and −12 points. The driver switches to the second copy of “Your weekly digest” before the previous swipe ends. The click variant uses the main window and a platform click on the next row. A late packet adds −8 points before ScrollEnd. The new thread should stay at its control position.
