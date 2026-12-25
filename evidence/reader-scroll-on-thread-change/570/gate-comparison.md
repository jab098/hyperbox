# macOS gate comparison

These six tests failed after retries with the patch. The same tests also failed with the original QML on the same revision, 5b286488. The first line of each failure is shown below.

| Test | With the patch | Original QML |
| --- | --- | --- |
| tst_CalendarMonthOverflow.qml | qml: FAIL: step 10 (a right click on an overflow row asks for its menu): right-click overflow row lost position | qml: FAIL: step 10 (a right click on an overflow row asks for its menu): right-click overflow row lost position |
| tst_MailParts.qml | qml: FAIL: "Clear selection" is a small ghost button with key Esc | qml: FAIL: "Clear selection" is a small ghost button with key Esc |
| tst_Overlays.qml | qml: FAIL: Tab moves to the destructive confirm, which names Ctrl Enter | qml: FAIL: Tab moves to the destructive confirm, which names Ctrl Enter |
| tst_ReaderGlide.qml | qml: FAIL: step 5 (the page at rest): the content ends where the clamp put it: 792, got 992 | qml: FAIL: step 5 (the page at rest): the content ends where the clamp put it: 792, got 992 |
| tst_Scrolling.qml | qml: FAIL: a view that is not elastic does not stretch | qml: FAIL: a view that is not elastic does not stretch |
| tst_Sidebar.qml | qml: FAIL: Work's group has an open head | qml: FAIL: Work's group has an open head |
