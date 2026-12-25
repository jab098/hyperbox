# macOS Edit shortcuts

Hyperbox [#623](https://github.com/daedlock/hyperbox/issues/623) on macOS 27.0.1 with Qt 6.12.0. The native demo ran on upstream `5b286488` and with the fix in `135907cc37020ab710513a58cf6c2b86a7f0d055`. All mail and account data come from the bundled demo.

The films compare the two runs side by side. The labels show the keys sent to the demo process. The recordings use the real window. The test driver logged the call to copy the file and suppressed the clipboard write during recording. The QML regression test uses the normal copy path.

| Theme | Recording | Inbox | Preview | Signature |
| --- | --- | --- | --- | --- |
| Dark | [Film](dark.mp4) | [Before](inbox-before-dark.png) · [After](inbox-after-dark.png) | [Before](preview-before-dark.png) · [After](preview-after-dark.png) | [Before](signature-before-dark.png) · [After](signature-after-dark.png) |
| Light | [Film](light.mp4) | [Before](inbox-before-light.png) · [After](inbox-after-light.png) | [Before](preview-before-light.png) · [After](preview-after-light.png) | [Before](signature-before-light.png) · [After](signature-after-light.png) |

1. Focus a thread in the Unified Inbox and press Cmd+A. The menu took the key on main. With the fix all 16 threads are checked and the bulk action bar shows.
2. Open Contract draft v3 and preview balcony.jpg. Press Cmd+C. Main took the key in Edit. With the fix the copy action runs once and the confirmation appears.
3. Change the name in the signature editor and move focus out of the field. Press Cmd+Z. Main kept the change. With the fix the editor restores the previous model.

The same runs check text selection in the search field, reader and composer, file copy on an attachment tile, and Undo, Redo and the link editor in the composer.
