# Hyperbox #567

Source revision `5b286488f6108649e619ee43e7052bf2b4d7d22f` with the scroll distance fix at `cc616991`. MacBook Pro Mac17,9, macOS 27.0.1, Qt 6.12.0, Cocoa, DPR 2. Debug build, ContributionDemo, four copies of demo mail. Every capture used a fresh temporary profile.

The native capture host injected Qt events through WheelInput and QWindowSystemInterface. Each update was 25 ms apart. The four update deltas were −4, −8, −10 and −10. Eight momentum packets added −46. These are logical points. The active gesture ends at 32 and the final system momentum packet at 78. A separate glide can continue after ScrollEnd (#569).

Theme | Surface | Update input | Before updates | Before total | Fixed updates | Fixed total
---|---|---:|---:|---:|---:|---:
dark | Appearance full motion | 32 | 80 | 195 | 32 | 78
dark | Appearance smooth off | 32 | 80 | 195 | 32 | 78
dark | Appearance reduced motion | 32 | 80 | 195 | 32 | 78
dark | Inbox list middle | 32 | 80 | 195 | 32 | 78
dark | Archive list middle | 32 | 80 | 195 | 32 | 78
dark | Archive message middle | 32 | 80 | 195 | 32 | 78
dark | Calendar week hours | 32 | 80 | 195 | 32 | 78
dark | Mailbox sidebar | 32 | 80 | 195 | 32 | 78
light | Appearance full motion | 32 | 80 | 195 | 32 | 78
light | Appearance smooth off | 32 | 80 | 195 | 32 | 78
light | Appearance reduced motion | 32 | 80 | 195 | 32 | 78
light | Inbox list middle | 32 | 80 | 195 | 32 | 78
light | Archive list middle | 32 | 80 | 195 | 32 | 78
light | Archive message middle | 32 | 80 | 195 | 32 | 78
light | Calendar week hours | 32 | 80 | 195 | 32 | 78
light | Mailbox sidebar | 32 | 80 | 195 | 32 | 78

`Settings.qml`, `Mail.qml` and `Other.qml` drive these screens. Use `python3 tools/hb.py capture <driver> <output.png> 1280 520 dark` from the source checkout, HYPERBOX_DEMO_COPIES=4, HYPERBOX_DEBUG_WHEEL=1 and RUST_LOG=info,qt=debug. Use height 580 for Settings and repeat with light. Use a fresh TMPDIR for each run and set HYPERBOX_CAPTURE_PLATFORM=cocoa. Put the drivers in evidence/macos-trackpad-scroll/567/ in the source tree. The archive probe waits for the list to settle and positions it at the beginning before measuring.

The three films use reduced motion, 20 updates at 40 ms intervals and no momentum. Hyperbox rendered the frames in the demo capture host. The comparison videos place upstream above the fix at 25 fps. Travel changed from 400 to 160 points for the same 160-point input. Archive displays a demo-provider folder warning. Its list and reader both scroll.

The control ran the failing tests against the QML embedded in the original capture build with HYPERBOX_QML_SOURCE=0.

## Verification

[Before the fix](before-tests.txt) and [vertical gesture check](gestures-before.txt) show the distance failures. [Focused tests](focused.txt) passed after the fix. [Gate comparison](gate-comparison.txt) lists the six failing tests on both builds, the flaky tests and the quarantined failure.

The Settings screenshots are from the last update of the 32-point gesture, before momentum. The comparison videos use a separate 160-point replay in the demo. The top half shows upstream. The bottom shows the fix. The Archive demo shows a folder warning from its sample provider.

| Theme | Before | After |
| --- | --- | --- |
| Dark | [Before](before-dark.png) | [After](after-dark.png) |
| Light | [Before](before-light.png) | [After](after-light.png) |

[Unified Inbox](Inbox-list.mp4) · [Archive list](Archive-list.mp4) · [Message reader](Archive-message.mp4)

The physical test used a local preview with all three fixes. These measurements and videos use the distance fix alone. The native test ran on macOS.
