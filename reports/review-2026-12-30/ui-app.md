# Review: blood/ui_app and blood/ui_shell

Reviewed at `c513f7a1` against `7ce496e4`: 159 commits, 184 files. Linux only; nothing ran on a Mac, a phone or Windows.

## Findings, most severe first

1. **The disk tells the vault from its decoy.** `blood/ui_app/core/stored.blood`, `main_one_device`: the device list answers first, so `main/roster.count` is no longer read in the decoy's session, and its time of access says which vault was open. `onlooker.py`: 27 to 48 of some 7,500 values tell, in every look; 0 before. From `fcccac0e`.
2. **The screen tells them apart too.** `screens/d_help.blood`, `has_help`: the decoy shows again every (?) that the locked home no longer has. The new `main/help-done.json` also has a time of its own beside the slots (`core/places.blood`, `BESIDE`). Two tests, both red on main. From `fcccac0e`.
3. **The gate is red and was pushed past.** Fast tests 655 of 664, the same 9 on Blood 0.0.23 and on 0.0.25; before, 569 of 569. `push.sh` would have refused these pushes, for the tests and for `onlooker.py`.
   - Five name "Clear" lying 44 points over the Get field: `fits_tests` part 1, two in `locked_tests`, two in `with_me_tests`. The text ends before the sign, so this looks like the check, not the screen.
   - `own_keys_tests`: under the line on a lost key the home's last line is out of sight, 757 of 700 points down.
   - `list_keys_tests`: Shift+F10 on the last visible row opens no menu. A new test that does not pass where it was written for.
   - `menu_caption_tests`: a new test, cause not traced. `restore_tests`, "backup first": over its 30 seconds.
4. **`Disk.checked_read` and `checked_remove` have default bodies that mean "failed"** (`core/device.blood`, `cd545c3b`): a disk layer that lacks them can save nothing. In `ui_app` all layers have them.
5. **21 of 982 broken copies change nothing any more**, so 21 checks no longer prove that they can fail; before, 0. `stale.sh` lists them.
6. **New messages between devices and a new QR prefix, `VULTI-RESTORE-1:`** (`core/adding.blood`, `core/link.blood`: `restore_request`, `restore_vault`, `help_done`). The released app has none of them. No primitive, key derivation or nonce was changed in this area. The owner's to decide.
7. **The browser extension is no longer renewed at each start** (`screens/d_help.blood`, `read_help`), only when a step of its page is pressed. The code that went cited the released app's `BrowserService.start`.
8. **The locked home draws every frame** while it is in front and motion is allowed (`screens/motion.blood`, `home_moves`; `main.blood`, `each_frame`). Before, a window in which nothing moved was not woken. The cost was not measured.
9. **34 of 916 screen texts are in no translation table**; before, 8 of 877. The welcome page's texts do not go through the tables at all (`on_mac/real_app.blood`).

## Kept

- The look branch (`6591879d`) and the size branch (`d9397bfa`) are in as merges.
- The mends for save under Lock, the disk that never answers, files cut off by Lock, Reveal and the doors: 27 broken copies tried, all caught.
- No test is newly skipped. The changed expectations that I read follow changed screens.
- Slow tests 12 of 12, walks 489 and 0, two and three devices 185 and 169 lines and 0, `steps.py` 0 in all three counts, `never.py` good.

## Speed and size

Release builds on Linux, 12 runs in turns, `125dd071` against `c513f7a1`. No run beside the Rust.

| | 1,000 logins | 10,000 logins |
|---|--:|--:|
| Unlock, to the list | -8.9 % | -2.0 % |
| A new login saved | +8.2 % | -0.9 % |
| Search "am", settled | +50 %, 0.48 to 0.72 ms | +16 %, 1.01 to 1.16 ms |
| List, one step of the wheel | +26 %, 0.67 to 0.85 ms | +9 %, 0.75 to 0.82 ms |

Every screen takes about 0.1 to 0.2 ms longer to draw. That is small beside a frame, but slower. The program's code is 6.9 % smaller: 14,863,311 bytes for 15,963,766.

## Docs

`blood/ui_app/CONTRIBUTING.md` and `reports/ui/` were not changed. The second vault, pairing from a backup and the help acknowledgements are described nowhere; `workspace.sh` now has two toolkit pins, by the compiler's version.

## Mended on `vulti-wip/review-ui-app`

`d_help.blood`, `places.blood` and `stored.blood` for findings 1 and 2: `onlooker.py` with one device 9 of 2,457 before, 0 after. Two devices and the full fast tests were not run on it.

## Not checked

The 60 or so changed screen files line by line; `on_mac/`, `native_bar`, the second vault and the wake-ups of `ui_shell` beyond reading; the look on any system; whether a released device still pairs.
