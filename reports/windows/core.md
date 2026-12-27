# The core on windows-x64 against the Rust, under Wine

2026-12-27. **3,559,236 cases, 705,917 of them with a damaged argument: 0 traps, 0 wrong.** 24 groups, two seeds each.
**Wine is not Windows.** What this shows: the code that our compiler makes for windows-x64, linked as a Windows program, answers as the Rust does. What it does not show: the same on Windows (`needs-windows.md`, entry 1).

- The answers are the Rust's: `mac/differential` over the released app's crates at `3f6bfc16`, built for Linux. Speed was not compared: both sides would have to run on Windows.
- The library is `mac/blood-ffi`'s, 335 functions, by the fork's `vulti/all-0.0.23` (`66646543`), `--release --emit staticlib --target windows-x64`; first 16 digits of its SHA-256 `0f7d361f056fad61`. For Windows the compiler has one back end, clang, so there is no second column.
- The caller is `mac/blood-ffi/test.c`, with Windows' thread in place of pthread's (`checks/windows/test_win.py`). It asks for a stack of 512 KiB, as on a Mac. Wine gives 1 MiB whatever is asked, so the limit was not enforced here; the deepest use, measured by painting the stack, is in the table.
- **A fault of the test, found and mended:** at first `files` and `imports` gave some 45,000 wrong answers a seed together. The test puts the case's bytes in the place of `getentropy`; Blood's std draws by `BCryptGenRandom` on Windows, which was not replaced. All 48 runs below are from after that.

| Group | Cases, seed 1 | Cases, seed 2 | Wrong | Deepest stack, KiB |
|---|--:|--:|--:|--:|
| activity | 16,839 | 16,898 | 0 | 195 |
| codes | 30,104 | 30,141 | 0 | 10 |
| cosign | 102,646 | 102,943 | 0 | 103 |
| emergency | 58,865 | 61,362 | 0 | 101 |
| entries | 120,116 | 120,116 | 0 | 14 |
| files | 282,500 | 282,500 | 0 | 8 |
| folders | 70,400 | 70,400 | 0 | 8 |
| hold | 6,638 | 5,659 | 0 | 123 |
| imports | 124,674 | 124,161 | 0 | 98 |
| items | 226,116 | 226,077 | 0 | 14 |
| key | 65,525 | 63,952 | 0 | 98 |
| list | 25,639 | 25,621 | 0 | 99 |
| log | 42,108 | 42,124 | 0 | 123 |
| opening | 24,837 | 25,318 | 0 | 128 |
| pairing | 42,077 | 41,482 | 0 | 164 |
| passkeys | 6,409 | 6,425 | 0 | 98 |
| pictures | 1,684 | 1,684 | 0 | 98 |
| quick | 40,480 | 40,465 | 0 | 123 |
| reconcile | 22,923 | 22,176 | 0 | 190 |
| sessions | 43,956 | 43,610 | 0 | 106 |
| sharing | 66,971 | 67,184 | 0 | 123 |
| slice | 261,219 | 261,219 | 0 | 11 |
| slots | 25,764 | 25,595 | 0 | 98 |
| ssh | 71,968 | 71,666 | 0 | 98 |

## Broken on purpose

The same build with one line changed, from the lists in `mac/blood-ffi/broken/`: each must go wrong in the function it names.

**6 of 6 caught** (seed 7):

| Copy | Function | Wrong answers |
|---|---|--:|
| key:1 | `key_share_from_bytes` | 3,848 |
| files:1 | `seal_file` | 20,162 |
| files:2 | `seal_file` | 20,162 |
| imports:1 | `max_password_import` | 1 |
| opening:1 | `vault_from_bytes` | 519 |
| ssh:1 | `key_share_ssh_new_key` | 8 |

## By hand

```sh
export WIN=/opt/win GEN=<mac/differential's vb-mac-cases> PATH=<the fork's blood>:$PATH BLOOD_STD_STORE=<its std>
checks/windows/core.sh build $OUT && checks/windows/core.sh cases $OUT          # 16 minutes on 4 cores, beside other work
checks/windows/broken.sh $OUT2 key:1 files:1 files:2 imports:1 opening:1 ssh:1
```
