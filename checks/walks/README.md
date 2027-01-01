# Walks: the whole app, by machine

A walker presses, types, pastes, resizes, locks, kills and restarts the app as a person could, on one, two and three devices in one program, with a
stand-in network, and with faults of disk, clock and network. Beside it a small plain model (`walker/model.blood`) holds the app to what a person was
shown to have. Linux, no window. Test vaults alone.

| File | What |
|---|---|
| `walker/world.blood` | the disk, the clock, the worker, the random bytes and the network, each of which can be told to fail |
| `walker/dev.blood` | one device and the steps on it |
| `walker/model.blood` | what must hold after each step |
| `walker/choose.blood` | what comes next, by lot |
| `walker/two_people.blood` | two people with a vault each, and what may be seen of the other's (kinds `4`, `4h`) |
| `walker/helpers.blood` | the browser, an agent, a bot and a link at the app's door |
| `walker/run.blood`, `main.blood` | the walk, and the program |
| `kept/` | the shortest walk of a fault that is mended, or of one that must never come; `gate.sh` walks each |
| `gate.sh` | for `blood/ui_app/push.sh`: the walks build, and the short ones are well |
| `mixed/` | the released app beside this one: `run.sh` runs a released owner with a Blood member, a Blood owner with a released member, and one vault on both, and holds each step against the same step between released devices alone |
| `walks.py` | many walks on all cores, the tally, and the shrinking of a fault to its shortest walk |
| `broken.py`, `broken/` | copies of the app with one thing broken in each: the walks must notice them, on walks where the unbroken app is quiet |
| `ways/` | `ways.py`: whole apps with both libraries, by lot, while the ways between them are cut by lot; `wire6.c`, the network it cuts; `locked.py`, files while a device is locked; `members.py` and `agent.py`, the same walks with another person's device or agent; `once.py`, two devices opened at the same moment; `kills.py`, one device killed during a save, a start and an opening (`reports/walks/kills.md`); `driver.patch`, what the app's own walk needs for it (`reports/walks/ways.md`) |
| `memory.py`, `cycle.py` | the real program: its memory after Lock on random walks, and over many cycles of one vault |

```sh
. <env of Blood 0.0.23, with BLOOD_SRC and BLOOD_STD_STORE as blood/ui_app/CONTRIBUTING.md says>
checks/walks/build.sh $W $OUT                    # two minutes; --debug: one
checks/walks/walks.py run $OUT $FOLDER --minutes 60 --from 1
checks/walks/walks.py shrink $OUT $FOLDER/fault-001.walk
$OUT again FILE                                  # the lines of a walk, each said
```

Kinds `1r`, `2r`, `3r` are `1h` and the like on a disk whose reads fail too: one alone after some more (`disk blink N slots/`), or all until it is well (`disk blind slots/`), of the
files that begin so; `list slots` is a folder that cannot be listed. `walks.py run ... --mix 1r,2r`. A line `not read:` names the file. A slot that cannot be read must be refused, and never be taken for one that is not there.

A walk is its seed: every random byte of the app, every time of day and every choice comes out of it, and the same program does the same again.
A fault goes to its session as a test of its own, red before; those that were found are in `blood/ui_app/tests`: `full_disk`, `setup_key`, `site_page`, `reveal` and `lock_while_sealing`. What is next: `reports/walks/README.md`.

What a walk cannot reach: what macOS draws itself (panels, the Trash, Quick Look, Photos, Touch ID, the camera, the menu bar and a row's right button),
the real network, the browser's extension and AutoFill's sheet as programs, and time as a person feels it. The panels are answered by a stand-in.
