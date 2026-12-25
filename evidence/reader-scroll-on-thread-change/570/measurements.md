# Reader switch measurements

macOS 27.0.1, Qt 6.12.0. Upstream 5b286488. Each cell shows the final reader position in logical points in three independent replays at one second after the switch. The control position was 0 in every run.

| Build | Condition | Upstream | Patched |
| --- | --- | --- | --- |
| Debug | Dark, delayed ScrollEnd | 308.9, 0.0, 316.0 | 0.0, 0.0, 0.0 |
| Debug | Light, delayed ScrollEnd | 311.9, 0.0, 318.8 | 0.0, 0.0, 0.0 |
| Debug | Dark, late momentum and ScrollEnd | 362.2, 20.0, 362.3 | 0.0, 0.0, 0.0 |
| Debug | Dark, Reduced motion and delayed ScrollEnd | 0.0, 0.0, 0.0 | 0.0, 0.0, 0.0 |
| Release | Dark, delayed ScrollEnd | 315.0, 289.2, 305.9 | 0.0, 0.0, 0.0 |
| Release | Light, delayed ScrollEnd | 314.9, 0.0, 291.8 | 0.0, 0.0, 0.0 |
| Release | Dark, late momentum and ScrollEnd | 365.7, 341.4, 344.2 | 0.0, 0.0, 0.0 |
| Release | Dark, Reduced motion and delayed ScrollEnd | 0.0, 0.0, 0.0 | 0.0, 0.0, 0.0 |

The first reader moved 135 points in every run. The switch reset the position to 0. On upstream, the reader kept four samples. The patched reader kept zero. The late case sends one extra −8 point momentum packet after the new message appears. It moved the reader 20 points immediately on upstream.

PR #699 alone ended at 0 with the original sequence and 20 points with the late packet. The combined local change ended at 0 in all three late-packet replays.

These are synthetic platform events sent to the live demo reader through Qt QWindowSystemInterface. The recordings use separate runs with an on-screen position label. The end position varied with the timing of the old glide and the new page layout.

## Thread list clicks in the main window

The optimized build also ran with the full main window. A platform click on the next row replaced the direct index change. These are the positions after one second.

| Condition | Upstream | Patched |
| --- | --- | --- |
| Dark, late momentum and ScrollEnd | 350.0, 335.4, 327.7 | 0.0, 0.0, 0.0 |
| Light, delayed ScrollEnd | 308.8, 273.8, 278.8 | 0.0, 0.0, 0.0 |
