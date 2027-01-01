# The home page's animation (decision 92)

Branch `vulti-wip/home-sky`. Part 1: it always moves, and the flight to the next page plays every time. Part 2, the sky, is further down.

## Part 1: always in motion

- **The rings** set off lively, as before, and ease within 2.4 s into a steady pace that never ends: 24 s for a turn of the inner ring, 40 s for the outer.
  Both divide the two-minute clock, so its wrap shows nothing.
- **They move while the window can be seen,** also with another program in front. They stand while it is minimised, covered whole, on another desktop or behind
  a lock or a dark screen; on a phone while the app is not in the foreground; and with Reduce Motion.
  After any stop they go on from where they stood, however long it was.
- **How the window knows:** `app.host.Now.Hidden`. The Mac asks `NSApp.occlusionState`, and macOS's notice of a change rings the app's bell. Windows: minimised,
  cloaked, or another desktop has the input (its lock, a question for rights); while hidden it looks twice a second. **Linux does not know yet:** the toolkit does not
  tell whether an X11 or Wayland window is minimised, so there the home rests after ten minutes in which nothing was pressed or typed in the window and its size and
  focus stayed as they were. The toolkit's own answer (`blood_linux_out_of_sight`) and the app's
  half of it are made; once the pin has it, this rule (`App.rests`) can go.
- **30 pictures a second** at the steady pace, every picture of the display while something quick is on.

## The flight between the home and a page

It played only when the button pressed was named for the very page that came. Now it plays each time the home gives way to anything and each time it is come back
to, and when a vault opens. It is drawn over the page that is there already and takes no input from it. Where nothing was pressed within the last
minute it goes to the shield's middle. Reduce Motion: none, as before. On a phone and on a computer alike:

| From the home to | Before | Back, before | Now, both ways |
|---|---|---|---|
| Unlock | plays | plays | plays |
| Unlock, by the picture key | does not | plays | plays |
| Unlock through another device, after the check | does not | does not | plays |
| Unlock, still working | does not | does not | plays |
| Scan | plays | plays | plays |
| Add vault (no vault yet) | does not | does not | plays |
| Add (+) | plays | plays | plays |
| Get | plays | plays | plays |
| Help (?) | does not | does not | plays |
| Add another vault | does not | does not | plays |
| Inbox or a share, after the check | does not | does not | plays |
| A backup or a link opened | does not | does not | plays |
| A failure | does not | does not | plays |

| Into a vault, and out of it | Before | Now |
|---|---|---|
| Lock, by its button | plays | plays |
| Lock, by itself after a while | does not | plays |
| Lock, by the system or with the app away | does not | plays |
| Straight into the vault (a watch, another device) | does not | plays |
| The vault opens after the unlock page | does not | plays |
| The vault opens after "Unlocking" | does not | plays |

- An alert ("Error") is no page: the home stays to be seen round it, and moves on.
- Between the vault and its own pages (Settings, Search, Add, Inbox) nothing changed.
- A page that follows at once, such as the vault after "Unlocking", no longer cuts the flight short. A new flight takes the place of an old one.
- While the flight came back, the shield's own buttons ("Add another vault", the other vault) took no press for 0.2 s. They do now.
- The first page after the app starts is just there, without a flight.

## Checked

`blood test app --skip-tag slow` on Linux, Blood 0.0.27 with toolkit 7877893d: 947 of 947. New: `tests/flight_tests.blood` (the tables above, a test for each row, on a
phone and a computer), and in `orbit_slow_tests`, `motion_tests`: each way to stop and start again. Broken copies, one rule each, are noticed: 5 of the motion, 5 of the
flight. Mac, Windows, Linux: the whole program compiles (IR). iPhone, Android: checked. `android/ui_shell/tests/frame.sh` did not compile on main; its stand-ins are mended.

**Not run:** nothing of this has been seen on a Mac, on Windows or on a phone. The Mac's and Windows' own answers to "can it be seen" are untried.

## Part 2: the sky

The most of it is for who waits 5 to 30 seconds for a prompt. `screens/sky.blood` draws all of it, by lines and discs: no picture, no new dependency.

| Second | What comes |
|---|---|
| 0.6 on | Stars, thirty in 11 seconds, each with a flare as it comes; they twinkle. Up to 72 within two minutes |
| 5 to 7, then every 16 or so | A comet crosses the page behind the buttons and is bent by the shield. The second one, and two in five of the later ones, is caught by the outer ring and runs on it as a spark; the badges light as it passes |
| 13 to 15 | A figure in the free ground, star by star, then its lines; it stands, and falls apart into the sky. Twelve of them, dealt like cards |
| 29 to 31 | The badges stand in line, the shield glows and a ring of light goes out from it |
| 45 to 47 | The badges scatter over the page and come home |
| 61 on, every 16 or so | One of these, in a mixed order, and for who stays a moon for a badge, a ring of dust, and once in some four minutes an eclipse |

- **Something begins every 6 to 10 seconds,** on no fixed beat, and never two acts at once. The order and the figures follow from a seed: the clock's reading when the home was
  come to. Never the app's random generation or its keys.
- **The hand:** a flick spins a ring and it runs down; a tap on a badge has it hop and sends a spark to the shield; a tap in the free ground makes a ripple and a star that
  stays 50 seconds. With two vaults a pull is the swipe between them. The buttons stand over all of it and are pressed as before.
- **Words:** within 12 points of them it has 7 % of its light, and all of it from 28 points on. A figure stands only in ground that is clear of words: beside the column
  in a window from 860 wide, else over the buttons and round the field. Where there is none (a very small phone with a vault), the badges have its turn. It fits a phone's window down to 195 points wide (the largest text).
- **It gives way at once:** it is part of the ground, so a page, an alert, Reduce Motion or a press takes it away in the same picture. Come back to within three minutes its stars
  are there, and none of what was going on; later it begins from nothing.
- **It says nothing of the vault:** the same with no vault, one, two or a decoy; a test compares them, stroke for stroke. A screen reader is told nothing of it.
- **Where the processor draws the window** (no graphics card) there is no sky: the rings set off and rest (difference 41), and it would stop half way.
- **It keeps nothing that grows:** some 40 numbers. Every place is worked out anew from the seed and the time.

### What it costs

Linux, release build, the app's own part of each picture (state, tree, layout, strokes), without a window, at 640 by 760. **Not in it:** what the graphics driver and
the card take, for there is none on this machine.

| | Pictures a second | Processor, of one core | Peak memory |
|---|---|---|---|
| Part 1 alone (the steady 30), 1 and 5 minutes, display of 60 | 30 | 0.3 % | 13.8, 13.9 MB |
| With the sky, 1, 5 and 30 minutes, display of 60 | 43, 42, 41 | 0.7, 0.7, 0.8 % | 13.9, 13.9, 13.9 MB |
| With the sky, 5 minutes, display of 120 | 67 | 1.2 % | 13.9 MB |

A picture takes about 0.2 ms. Memory does not grow with time. Every picture of the display is drawn while a comet crosses, the badges fly or a finger plays, else 30 a second.

For the Mac, with the locked home in front and untouched, at 1, 5 and 30 minutes, once with a vault and once with Reduce Motion on (which is the page at rest):

1. Processor: `top -l 11 -s 6 -pid <pid> -stats cpu,power`, without the first sample; the aim is under 5 % of a core. Late frames: the frame recorder, 60 s from second 0.
2. Memory: `footprint <pid>`, the lines IOAccelerator and IOSurface and the whole. Row 21 expects some 170 MB of the Metal driver's held for as long as the home moves.
3. Energy: `sudo powermetrics --samplers tasks,gpu_power -i 60000 -n 1`, the app's energy impact and the card's milliwatts.

For a phone: from 100 %, screen at half brightness, 30 minutes on the locked home and 30 with Reduce Motion on; the battery's fall in each.

## Checked, part 2

`blood test app --skip-tag slow` on Linux with main merged: 993 of 993 (with landing 4435). Seven broken copies, one rule each, are noticed. Mac, Windows, Linux: the whole program compiles (IR);
iPhone, Android: checked. Looked at in the browser's build: phone and laptop, dark and light, with one vault (dark), two (dark, the second one's colour; the state was set by hand) and
none, some 50 seconds each, and without a vault five and a half minutes.

**Not looked at:** a page with a vault in light, and nothing of it on a real Mac, Windows, Linux or phone. The Metal driver's memory and the energy are not measured.

## 2027-01-01: what a picture costs

Found on the owner's iPhone Air (4462): 14 to 22 % of a core for the locked home at rest. The whole page was built, laid out and measured for each picture of the rings.

**In the app, all systems:**
- **What stands still is kept** (`kept` in `screens/motion.blood`, the toolkit's `begin_memo`): the page's words and buttons, the grid, the rings, the shields. Kept only as long as nothing but
  the clock of the sky moved: every message, every turn of work and every event of a phone that is no tick makes it anew (`App.page_turn`). The search field is never kept.
- The grid is one part of the page, no more sixty. A sign's measures are read from their table without a copy of it, a stroke's colour is mixed once for a line of them, and the badges' places in the
  page are found once.

| Linux, release, without a window, 640 by 760, one vault | Before | After |
|---|---|---|
| Instructions for a picture, the first minute | 2.05 million | 0.89 million |
| Processor of one core, 5 minutes, display of 60 / 120 | 0.73 / 1.23 % | 0.36 / 0.57 % |
| The steady rings alone | 0.28 % | 0.17 % |
| Peak memory | 13.7 MB | 13.6 MB |

"After" has the layout kept as the real windows have it; the measuring program's own text path does not by itself.

**The same pictures:** the browser's build of before and of after on one clock that is stepped by hand, ten moments in 50 seconds, phone and laptop: no pixel differs, without a vault (dark, light) nor
with one (light). A test compares the kept page with one built anew, part by part.

**A fault beside it, mended:** on the iPhone the sky lay as much too high as the status bar is high until the screen was touched for the first time: beside the rings, and through words.

**For the phones' clock** (`vulti-wip/steady-clock`, wants the toolkit's `REQ_STEADY`, not in a pin yet): while only the steady rings move the iPhone woke the app with every beat of its display, up to
120 a second, for 30 pictures. With it the display's clock goes at 30 then, and Android sleeps in between.

**A window that nobody can see** (minimised, covered whole): the sky asks for no picture there, on Linux for one look every half second. What still wakes a locked app is another device: once a second while a
session with it is open, ten times while one is being opened. Such a turn now leaves the page as it was; it is built anew when the window comes in sight, or when somebody does something in it. With a vault
open the page is built as ever. That look once a second also counted as somebody being there, so that Linux's home never rested after its ten minutes with a session open: no more.

**Not measured:** a phone, a Mac, Android.

