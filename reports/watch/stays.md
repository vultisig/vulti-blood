# Does a watch go on helping, with nothing added again?

On 15e70a492, the iPhone and its Apple Watch. "Test" is a run on Linux of the app with its own files and keys (`blood/ui_app/tests/d_watch_tests.blood`).

| What happens | Goes on by itself | Known by |
|---|---|---|
| The iPhone's app started anew: update, restart of the phone | yes | test: nothing left but files and keys |
| The watch's app started anew, or both | yes | test, with what its keychain keeps; that an update keeps the keychain: simulators, `checks/watch/stays-sim.sh` |
| Another device changes a login | yes | test |
| **A device is added, an emergency key exported, new keys made** | **no** | test (a device added): the watch's part is of the old keys. Settings: "Left out by a key change", [Add again]; after that it opens again (same test) |
| A new iPhone, the vault from the backup | no | by reading: the watch answers only the phone whose key it knows, and that key stays in the old phone. The vault opens with the code or the picture; then Add watch, once |
| A watch that was reset, or paired with another phone | no | by reading: its part is kept for "this device only". Add watch |

**The fourth row is 26.9's own behaviour**, and its documents have the way out designed and not built (APP-PROTOCOL.md, "After a key change"): the two devices that
change the keys make a new part for each watch, sealed to it, and the phone hands it over when they next meet. The watch's side is in 26.9 already and asks nothing.
The phone's would be key handling: for the coordinating session and the members session (row 10 of `ux.md`), not done here.
At an unlock the phone doesn't say that the watch was left out: it goes straight to the code. Only Settings says it.

# The time of an unlock

One line in the phone's log, once for each unlock: milliseconds since the press, a step that was not reached is "-".

    watch unlock, ms: name 400, notice sent 400, notice there 800, watch there 3200, asked 3200, check -, answer 3200, answered

(That one is from a test.) No name, no vault, the same for vault and decoy; written to no file and sent to nobody: `os_log` at "info", which the system keeps in
memory. To read it on a Mac: `log stream --level info --predicate 'eventMessage BEGINSWITH "watch unlock"'`, or Console with info messages on. One that ends
"not answered by the watch" comes 50 s after the press. It stops at the answer, before the vault is read: how long that takes says how much is in it (secure).

**A fault found by it:** the phone's clock for the watch went on only with a drawn frame. After a quiet lock screen the press of Unlock was timed from the last
frame, so the 40 s of the notice could be over before they began, and it was sent only once the name was given. Mended for the iPhone. Android has the same line
in `android/ui_shell/entry.blood`.

# Could a CLOSED watch app answer an unlock without coming to the front? No.

| What it would need | Apple |
|---|---|
| The nearby check by UWB | **Forbidden.** "All watchOS apps participating in a nearby interaction experience must be in the foreground" (Human Interface Guidelines, Nearby interactions). With UWB in both, our rule takes nothing else |
| Being woken | Yes, by a complication's transfer, about 50 a day. In the simulator after 0.8 s |
| Time awake | No figure as a rule; an example in "Addressing watchdog terminations" ends at 15 s. In the probe the app was done after 0.2 s |
| Sending to the phone | Only promised in front, or "with a high priority in the background (for example, during a workout session or when a complication is loading its initial timeline data)" (`WCSession.isReachable`). Whether a transfer's wake counts is not said, and not tried |
| Reading the share | Its class is readable while the device is unlocked; that says nothing of the front. How this goes with a watch on the wrist is not said |
| Knowing that it is worn | No interface is known that says whether Wrist Detection is on (26.9's SPEC 6.35 says the same, unverified) |

**The nearest thing:** the notice and one press of its button, [Unlock] or [Send code]. Apple's double tap of two fingers presses a notice's first button ("the system selects
the first nondestructive action", Human Interface Guidelines, Notifications; Series 9, Ultra 2 and later), so there nothing is touched. Or the watch app is in front already: then
nothing is pressed at all; the watch's Settings, General, Return to Clock, Vulti, Custom, After 1 hour should keep it there for longer (Apple's guide; not tried). So row 3 of `ux.md` is as good as Apple allows with the check
as it is. Without UWB a Bluetooth check behind may be possible on Series 6 and later; it can be relayed, and it is not proposed.
