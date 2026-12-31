# How long the window takes, on Linux (2026-12-31)

What a person waits for, from the press to the pixels on the screen. The app of 78f03d898 (landing-18, for build 4435), a release build with a stopwatch in
the window's loop, Blood 0.0.27, four idle cores, X11 without a screen (Xvfb), the screen reader off. **There is no graphics card: the processor draws** (Mesa's
lavapipe), so a computer with one draws faster. The screen is looked at about every millisecond. "Whole" is when all that can be read stands there. Test
vaults of made-up logins, keys in software. Not run on a Mac, a phone or Windows.

| ms | 1,000 logins: median, worst | 10,000: median, worst | Of | Largest part |
|---|---|---|---|---|
| A login opened, whole | 26, 36 | 29, 41 | 10 | drawing; the app's own work is 7 and 24 |
| A note opened, whole | 27, 30 | 28, 31 | 10 | drawing |
| A file opened, its page | 30, 36 | 30, 41 | 10 | drawing |
| A file opened, with its preview | 108, 200 | 466, 525 | 10 | a wait: probably the save below, which runs at the same time (not proved) |
| Settings opened | 20, 25 | 26, 36 | 10 | drawing |
| Import: the CSV of 1,000 read and shown | 36, 52 | 69, 82 | 10, 5 | processor |
| Import: 1,000 logins, until it says so | 611, 970 | 1,275, 1,743 | 10, 5 | processor, 1.7 and 4.2 s of it over the cores |

The list scrolled without pause, a turn of the wheel each 4 ms or so:

| | 1,000 | 10,000 |
|---|---|---|
| From one picture to the next: median, worst | 9.9, 20.1 | 10.2, 23.1 |
| Over 16.7 ms | 9 of 439 | 17 of 432 |

Found on the way:

- **Whoever opens another entry than the last has the whole vault written to the disk again**: 10.5 MB at 1,000 logins, 95 MB at 10,000 (the same entry again:
  1.2 MB at 1,000). It is so that "Recent" is kept. Nobody waits for it but, it seems, the preview of a file; it is wear of the disk and work for a battery.
- After a login or a file is there, the page is drawn some twenty times more until 0.6 s, a note's until 0.25 s, with changes too small to see. It costs the
  processor, or the graphics card, and nothing else.

Tools, on the machine of the test alone: Ubuntu 24.04's archive, held by apt's own check: mesa-vulkan-drivers 25.2.8-0ubuntu0.24.04.5, openbox 3.6.1-12build5,
xdotool 1:3.20160805.1-5build1, python3-dbusmock 0.31.1-1, at-spi2-core 2.52.0-1build1, gnome-keyring 46.1-2ubuntu0.2, tesseract-ocr 5.3.4-1build5, clang-20 and
lld-20 1:20.1.2-0ubuntu1~24.04.3, imagemagick, strace, python3-numpy and the headers that `linux/pkg/arm64.sh` names. wgpu-native v29.0.1.1, the project's
release archive, SHA-256 `95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a`, as in `release/pins`.
