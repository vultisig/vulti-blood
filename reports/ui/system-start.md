# The start on a Mac: what the toolkit does before the first frame, and what can go

2026-12-27, for decision 45. **By reading; nothing measured, no Mac here.** The app's own part is in `shell-size-start.md`; the list below joins the two. To beat: the Swift app has 0.157 s to its window and 0.197 s to its
home drawn. The costs in the third column are my guesses, there only to sort by; `sysprobe start` replaces them.

## In short

- **All of it runs on one thread, one step after the other.** Metal's part (device, shaders, pipelines) needs nothing of AppKit's and could run beside it. That is the one proposal that could gain much. Render has built it, off unless `BLOOD_UI_METAL_EARLY=1` is set, and the probe times both.
- **Nothing is compiled from source at the start:** the shaders are built in ready made. What is left is the driver turning them into a pipeline for this GPU, which macOS keeps on the disk: slow once after an install or an update of macOS, fast after that. So a store of our own (`MTLBinaryArchive`) could only help that one start.
- **The window is shown only after its first frame is drawn.** Right for the eye, but it means every step below delays the window itself.

## The order today

| | Step (the name in `BLOOD_UI_START`) | Guess | What can be done |
|---|---|---:|---|
| 1 | the program's own first code | 5 to 15 ms | the system loads the libraries. Fewer frameworks, later: `Carbon`, `CoreVideo`, `ImageIO` are linked for hotkeys and pictures |
| 2 | the app's own part: another one running, the group's folder, the computer's name, the keychain, the road, the words | ? | the shell's list: **four questions can wait** (asked twice, the name, the identity, the road) |
| 3 | the app's first question: dark, less motion | 1 | asked before the window so that it opens in the right colours. Stays |
| 4 | the application object | 10 to 30 | the connection to the window server. Stays |
| 5 | Blood's own menus | 1 | **thrown away at once**, as the app gives its own: leave them out until a turn has gone by without any |
| 6 | launching finished | 5 to 20 | stays |
| 7 | which program was in front | 1 to 5 | a question to Launch Services, for floating panels alone. **Ask when a panel opens** |
| 8 | the window | 5 to 15 | stays |
| 9 | the vibrancy view | 1 to 3 | made for every window, hidden without a sidebar. We have none: **make it when a sidebar comes** |
| 10 | Metal: the device, the queue | 5 to 40 | **beside 4 to 8, on another thread** |
| 11 | Metal: the shaders' hash | 0.1 | 49 KB of source hashed at each start, to see that the ready-made shaders belong to it. A test can do that once, at build |
| 12 | Metal: the shaders, the first pipeline | 1 to 5; the first time 20 to 100 | beside, with 10 |
| 13 | accessibility and the display's clock | 1 | stays |
| 14 | the window where it was left | 1 | stays; the first frame is laid out for that size |
| 15 | the first font, the page laid out | 5 to 15 | each size and weight is a font of its own; the locked page has few |
| 16 | first frame: its letters | up to 4 | **4 ms and 32 letters a frame at most**, the rest come with the next frames. The step says whether some were left; then the page fills in after it is shown |
| 17 | first frame: the other pipelines | 1 to 3; the first time 50 or more | one after the other, on the UI thread. **Beside, with 10**: letters, symbols, lines, shapes |
| 18 | first frame: handed over; the window is ordered front | 5 to 10 | stays |

## Proposals, the likely largest first

| | What | Whose | Cost |
|---|---|---|---|
| 1 | **Metal beside AppKit.** When a program asks for its first window, another thread makes the device, the queue, the shaders and the five pipelines a page needs; the UI thread takes them when it gets there, and waits if it is early | system, with render | some 60 lines. A program that never shows letters makes a pipeline too many |
| 2 | **The app's four questions after the first frame** | shell's proposal, A's file | the road comes to a window that is there already |
| 3 | The browser extension's check in a job, not on the thread that draws | shell | it is after the first frame, but holds up the first click |
| 4 | Leave out what is thrown away: Blood's menus (5), the vibrancy view (9), who was in front (7), the hash (11) | system | small, some 40 lines; perhaps 3 to 10 ms together |
| 5 | No limit on the first frame's letters | render | a few ms more to the window, but a page that is whole at once. Only if step 16 says that some were left |
| 6 | A store of finished pipelines in the bundle | nobody yet | a file for each kind of GPU and each macOS. Only if "never run" is far slower, and 1 does not hide it |

**1 is built, behind a switch**; the figures decide whether it is on for everybody or goes again. 4 waits for them too.

## How it is measured

- **`BLOOD_UI_START=1`** before any program made with the toolkit, the real app too: each step says on stderr when it was done, in ms since the kernel made the process. Without it a step costs one comparison. No text of the page, no name of a file is said.
- **`sysprobe start`**: 25 starts of the probe, about 30 s. Four columns: as usual, with proposal 1, and both again under a name never run before, so that the driver's store of pipelines is empty.
