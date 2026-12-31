# Unlock with many logins: where the time goes, and what can be done

2026-12-31, core session, asked for by the coordinating session. Core library alone, main at b0a9be61c, Blood 0.0.22, its own back end. Made-up logins, a log as
an open vault writes it. A cloud machine with 4 threads at 2.1 GHz, others on it: single runs differ by 10 %. No phone and no Mac was measured for this.

## Now

| 10,000 logins, ms | 4 threads | 1 thread |
|---|--:|--:|
| the log read | 21 | 23 |
| the vault's key from two devices | 3 | 3 |
| the logins opened, on all threads already (`open_ahead`, since 2026-12-27) | 860 | 3,200 |
| put together, sorted, the answer written | 110 | 105 |

1,000 logins: 105 and 320 in all. The Mac's last figure for `Vault.unlock and the first reconcile`, 10,000 logins, is **160 ms** (`reports/archive/mac/speed-mac-4/med-main.txt`): the
core's part is under the goal of 0.3 s there. The 24 s of `where-it-is-slow.md` are one core at a quarter of its speed: a phone has several.

A login costs 0.32 ms on one thread. By instructions: the P-384 multiplication 81 %, the point read from its short form 5 %, ML-KEM 4 to 5 %; the rest is
the wipes, the hashes, the cipher and the JSON.

## 1. Several threads

It is so already. A core kept free for the window (branch `vulti-wip/unlock-many`, one thread fewer, each takes the next four logins when it is free;
the answer is the same to the byte at 200, 1,000 and 10,000):

| 10,000 logins | reconcile, ms | a window that works 3 ms of each 16: done after, median / 95 % / worst |
|---|--:|--:|
| all threads, no window | 940 to 1,080 | |
| one kept free, no window | 1,210 to 1,410 | |
| all threads, window | 1,070 to 1,220 | 12 to 16 / 16 to 21 / 26 |
| one kept free, window | 1,200 to 1,270 | 8 / 9 to 10 / 16 |

With 4 threads it costs a quarter of the time when nothing moves, and some 8 % when something does. With 8 it should cost an eighth at most. Proposal: keep one free from 6 threads
on, none below.

## 2. In parts

`unlocked_vault_open_some(unlocked, log, most)` on the same branch opens at most `most` more records and says how many of the log's are open; the reconcile then finds them open.

| 10,000 logins | first part after | longest part | all |
|---|--:|--:|--:|
| in one | | | 970 to 1,140 |
| 1,024 at a time | 90 to 110 | 93 to 146 | 990 to 1,150 |
| 256 | 27 to 39 | 34 to 40 | 1,170 to 1,370 |
| 64 | 9 to 12 | 14 to 16 | 1,700 to 1,800 |

What it gives: a number that goes up, and a Lock that takes effect after a part and not after all. The first screen's logins cannot come first: a login's name lies inside its record, and
the log has them in the order of a hash. What came so far can be shown only as such: a newer version, or that a login was deleted, may be in a record that is still shut. That
is so only for what came from another device since the last save here. Not built: a list of what is open so far.

## 3. The 0.32 ms itself

- **A table for our side: no.** Our side is the number, the other side of each login is a point of its own; tables help where the point stays. What depends on our key alone is made once
  for a run already (`Ready`).
- **Other point formulas: new cryptographic code, NOT built, for the owner.** The port has the complete formulas of the Rust's crate: 10 multiplications and 3 squarings for a
  doubling, no case that needs care. The usual formulas for this curve take 3 and 5. Reckoned, not measured: a login 25 to 30 % cheaper. They have cases that go wrong
  (a point added to itself, or nothing), which would have to be shut out in constant time, and somebody has to review it.
- **A copy sealed with one key: a new thing stored, NOT built, for the owner.** The device could keep the opened logins once more, sealed together under a key that only the unlocked vault has.
  An unlock would open one large piece and only the records that are new: some tens of ms at 10,000 on any machine. It is the only way to far less than the above. It needs
  a design for the key, for what a stolen device shows, and for the decoy; and a cryptographer.

## Beside it

The app asked for the vault's answer with 64 KB of room and four times as much each time it was too small: five askings at 10,000 logins at an unlock, and two at every save after it, as
the core asks for the most an answer can take (694 bytes a login) and the last answer is a third of that. By the size of the log it is one. `vulti-wip/answer-room` da0df9b01:
measured by the core alone, 10,000 logins, four pairs: 6 to 109 ms less at an unlock of 1,100.
