# macOS trackpad scrolling investigation

Recorded 22 December 2026 using Hyperbox 0.1.76 on MacBook Pro (M5 Pro, Mac17,9), macOS 27.0.1 (26A434). Automated measurements are from the native Cocoa build at efd63e2a3555b35093e22f34afb503924759adf8, Qt 6.12.0, display DPR 2. The affected implementation is unchanged at release tag v0.1.76 and upstream f8dcd01881b35b9c8a2eca82d8d565fb465b1312.

All images and recordings show the project's bundled synthetic mail. The wheel packet excerpts contain no personal accounts, personal settings, or credentials. The Archive screenshot/recording shows a fake-provider folder warning from the demo fixture; the populated list and reading pane remain available. It is unrelated to the effects measured here.

## Reproduction

The real app's QML capture host and `WheelInput.sendAt` through Qt's QWindowSystemInterface were used to replay phased scroll events as reported by Qt's Cocoa plugin. Each update/momentum packet has an angle delta twice the pixel delta, with 25 ms between packets. Physical trackpad input was reported by the user for sensitivity and edge behavior; these measurements are automated replay, with no direct native-app comparative timing claimed.

Check out this evidence branch or copy these files into the same relative folder in a source checkout, configure the official Qt 6.12.0 macOS build environment as described in `docs/agents/macos.md`, and build the capture host using the project tools. The only adjustment from the measured probe source is its relative import to the existing StepDriver helper.

```sh
python3 tools/hb.py build capture
export HYPERBOX_CAPTURE_PLATFORM=cocoa
export HYPERBOX_DEBUG_WHEEL=1
export RUST_LOG=info,qt=debug
```

Run each of the following commands with its own fresh temporary TMPDIR. Mail tests use `HYPERBOX_DEMO_COPIES=4` to ensure long mailboxes and two copies of the long HTML message. The capture host uses demo accounts.

```sh
TMPDIR="$(mktemp -d)" HYPERBOX_DEMO_COPIES=4 python3 tools/hb.py capture evidence/macos-trackpad-scroll/MailScrollProbe.qml /tmp/hyperbox-mail-scroll.png 1280 520 dark
TMPDIR="$(mktemp -d)" HYPERBOX_DEMO_COPIES=4 python3 tools/hb.py capture evidence/macos-trackpad-scroll/ReaderSwitchProbe.qml /tmp/hyperbox-reader-switch.png 1280 480 dark
TMPDIR="$(mktemp -d)" HYPERBOX_DEMO_COPIES=4 python3 tools/hb.py capture evidence/macos-trackpad-scroll/ReaderSwitchControl.qml /tmp/hyperbox-reader-switch-control.png 1280 480 dark
TMPDIR="$(mktemp -d)" python3 tools/hb.py capture evidence/macos-trackpad-scroll/SettingsScrollProbe.qml /tmp/hyperbox-settings-scroll.png 1280 580 dark
TMPDIR="$(mktemp -d)" python3 tools/hb.py capture evidence/macos-trackpad-scroll/OtherScrollProbe.qml /tmp/hyperbox-other-scroll.png 1280 520 dark
```

Each probe prints PROBE measurements and ends with PROBE DONE. ReaderSwitchControl deliberately clears the old scroller's samples and carried velocity after selecting the second thread, as a diagnostic control. It makes no production code change. Its final still capture did not complete on the measured run, but all measurement steps completed and were recorded.

## Evidence index

| Finding | Native demo evidence |
| --- | --- |
| Excessive sensitivity | [Settings source](SettingsScrollProbe.qml), [mail source](MailScrollProbe.qml), [calendar/sidebar source](OtherScrollProbe.qml), [Settings packets and travel](settings-probe-events.txt), [mail packets and travel](mail-probe-events.txt), [other packets and travel](other-probe-events.txt), [Settings screenshot](settings-probe.png) |
| Edge stretch holds during system momentum | [Archive list at top](Archive-list-top.mp4), [Archive list at bottom](Archive-list-bottom.mp4), [reader at top](Archive-message-top.mp4), [reader at bottom](Archive-message-bottom.mp4), [measured edge offsets and packets](mail-probe-events.txt), [annotated list still](archive-edge-peak.png), [annotated reader still](reader-edge-peak.png) |
| Additional glide on ScrollEnd | [Settings packets](settings-probe-events.txt), [mail packets](mail-probe-events.txt), [Calendar/sidebar packets](other-probe-events.txt) |
| Newly selected thread moves due to stale samples | [reader switch probe](ReaderSwitchProbe.qml), [measured reader switch](reader-switch-probe-events.txt), [diagnostic control probe](ReaderSwitchControl.qml), [measured diagnostic control](reader-switch-control-events.txt), [result screenshot](reader-switch-probe.png) |

The annotated clips are generated from frames of separate native Hyperbox demo runs with synthetic input, at 25 fps. Quantitative timing is from the measurement logs rather than the clips. [Measurements summary](measurements.txt) contains the extracted results, including the timing and motion controls. Existing upstream QML tests were also run on this macOS build; three passed and one Linux-specific firm-view assertion failed on macOS. [Test transcript](upstream-scroll-tests.txt).
