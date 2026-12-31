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
  tell whether an X11 or Wayland window is minimised, so there the rings go on. That is a change in the toolkit, for its next opening.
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
