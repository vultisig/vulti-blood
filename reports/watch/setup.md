# The iPhone's setup with a watch: what it leaves in memory, when it locks, its reminder

2026-12-31, the watch session, to the secrets session's three wishes after its reading of `0b954327c`. Linux x86-64, Blood 0.0.27 (the watch's compiler, 826127a6), the watch a stand-in on
the real core. Not run on an iPhone. No cryptographer has reviewed it.

## 1. Memory: 0 after Lock

`blood/ui_app/leftovers_watch.py WORKSPACE`: the setup in a process of its own, an optimised build, stopped on each page; its whole writable memory is read from outside. New secrets in each run.
Looked for: the passphrase, the code's text, the picture's key (16 bytes), and both secret numbers of shares 1 (the phone's), 4 (the code's) and 5 (the spare's), as bytes, as the core keeps
them, in base64 and in hex.

| Page | passphrase | code's text | picture's key | share 1 | share 4 | share 5 |
|---|--:|--:|--:|--:|--:|--:|
| the passphrase typed, twice | 2 | - | 1 | 2 | 2 | 0 |
| the code shown | 0 | 2 | 1 | 2 | 2 | 0 |
| open, the watch is waited for | 0 | 0 | 1 | 4 | 4 | 0 |
| the watch has joined: Make a spare key | 0 | 0 | 1 | 2 | 2 | 0 |
| the spare made, its picture on the screen | 0 | 0 | 1 | 4 | 2 | 0 |
| the backup page, after the spare was read back | 0 | 0 | 0 | 2 | 2 | 0 |
| the backup page, no spare | 0 | 0 | **1** | 2 | 2 | 0 |
| the list | 0 | 0 | 0 | 2 | 2 | 0 |
| **after Lock (or Cancel before there is a vault), 8 ways of 8** | **0** | **0** | **0** | **0** | **0** | **0** |

A share has two numbers, so 2 is one share. The picture's key lies there until the backup page is left, as said when the setup was handed in. A copy in which Lock forgets that key is caught.
The search was blind to the shares at first: they are kept as words, the first of them times 2^384; it now fails by itself when it does not find what must be there.

## 2. The idle lock

- Add your watch, Make a spare key and Back up your vault lock after 15 minutes, as any page. The spare's key is gone from the core then, asked by its number.
- **A fault, mended:** while a watch was being added, "Open Vulti on your watch" (and the code for another device to scan) has no time of its own and counted as a run in progress, which holds the
  idle lock off. A watch that never answered kept the vault open for as long as the app was in front. It was so for Add device, Apple Watch, on main too. Now it counts as an ask: 25 minutes,
  not longer. Once the watch has answered, each step has its own limit, 60 seconds at the most. Where another device gives its part, such a step holds the lock off. With the key in hand,
  as in this setup, the whole join counts as the wait: a lock at exactly 25 minutes can cut it, and then goes the way of Lock pressed by hand (the secrets session's note).
- `d_watch_tests`, "a setup with a watch that is left alone ..."; both broken copies of it are caught.

## 3. The backup's reminder

"Not now" at the backup page: with nothing in the vault nothing is said; with the first login the list says "Back up", and again after the next opening with the watch. The rule for any vault with a code.
