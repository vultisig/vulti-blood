# Where the program's 15.7 MB lie (queue entry 93)

2026-12-27, Apple silicon, macOS 26.6. vulti-blood main `274ccd4a`, toolkit at main's pin `93b6799b`, the fork's Blood 0.0.23, release, not renamed, nothing patched. Not committed.

## Outcome

- **78 % is code (12.0 MB), 8 % what a trap needs to say where it was (1.3 MB), 8 % unwind tables (1.2 MB), 6 % tables and texts (1.0 MB).** `__TEXT` holds 15.42 MB, `__DATA` and `__DATA_CONST` together 86 kB.
- **The app itself is a third (5.05 MB), the core a fifth (3.06), Blood's std a sixth (2.70).** The network is 0.84 MB, `pkg/ui` 1.66 with its C for the Mac.
- **The largest thing that need not be there twice: std's sort, made anew for about 60 types, 654 kB.**
- The tables are small: 0.70 MB in all, the public suffix list 216 kB of it. No font and no translation is in the program.
- No iroh: 0 symbols of `vn_node` or iroh in the map.

## By part

Bytes. "Traps": the trap records, the "file:line" texts and the places that point at them. "Data": tables, constants, other texts.

| Part | Code | Unwind | Traps | Data | All | % |
|---|--:|--:|--:|--:|--:|--:|
| **The app** (`blood/ui_app`) | 4,408,696 | 282,004 | 304,595 | 54,826 | **5,050,121** | 32.6 |
| its state and work | 2,775,172 | 183,748 | 216,608 | 13,525 | 3,189,053 | 20.6 |
| the screens | 1,512,568 | 90,064 | 77,945 | 39,969 | 1,720,546 | 11.1 |
| the walk's driver, for test scripts | 68,556 | 2,424 | 3,256 | 1,090 | 75,326 | 0.5 |
| not placed by name | 52,400 | 5,768 | 6,786 | 242 | 65,196 | 0.4 |
| **The core's ports** (table below) | | | | | **3,064,903** | 19.8 |
| **Blood's std** without `rt` | 2,131,488 | 185,788 | 247,311 | 137,169 | **2,701,756** | 17.4 |
| of it cryptography | 303,772 | 10,996 | 16,147 | 31,908 | 362,823 | 2.3 |
| **Blood's runtime** | | | | | **794,702** | 5.1 |
| its half in Blood (`std.rt`) | 261,040 | 38,832 | 24,712 | 1,647 | 326,231 | 2.1 |
| the rest, with drop, copy and move for each type (186 kB) | 307,172 | 144,592 | 3,828 | 12,879 | 468,471 | 3.0 |
| **`pkg/ui`**, its Blood | 883,868 | 85,012 | 142,529 | 190 | **1,111,599** | 7.2 |
| **`pkg/ui`**, its C for the Mac: window, Metal, text, accessibility | 313,020 | 8,084 | 0 | 224,802 | **545,906** | 3.5 |
| **The network** (table below) | | | | | **838,464** | 5.4 |
| **`pkg/image`**: PNG, JPEG, WebP and others | 508,488 | 23,776 | 66,746 | 10,556 | **609,566** | 3.9 |
| `pkg/cbor` | 70,948 | 1,576 | 5,292 | 0 | 77,816 | 0.5 |
| `ui_shell` (the Mac's services) | 117,928 | 13,280 | 20,017 | 2,424 | 153,649 | 1.0 |
| `ui_keys` with its CryptoKit glue | 15,532 | 1,112 | 272 | 212 | 17,128 | 0.1 |
| the linker's own: unwind index 134,896, selectors, stubs | | | | | 165,412 | 1.1 |
| trap records of functions the map does not name | | | 152,726 | | 152,726 | 1.0 |
| padding between functions | | | | | 127,110 | 0.8 |
| constants of several parts, or that nothing names; `objc` | | | | | 99,422 | 0.6 |
| **Sum of the sections** | 12,042,252 | 1,164,788 | 1,305,881 | 997,359 | **15,510,280** | 100 |

The file as linked is 15,757,286 bytes; stripped and signed in the bundle 15,684,688. The rest is the symbol table, headers, page ends and the signature.

**The core, by port:** its calls for the app (`mac/blood-ffi`) 749,730; `key_shares` 284,697 (with FROST, P-256 and P-384); `vault` 258,587; the agent's tools 245,564; `picture_key` 220,639; `psl` 217,441; `sync` 155,018; `quick` 123,133; `idscan` 90,754; `code_import` 86,645; `health` 74,600; `actlog` 58,379; `sshroot` 42,297; `pairing` 37,831; `mlkem` 35,842; `password_import` 35,151; `item` 34,623; `sites` 32,999; `device` 31,225; `login_page` 26,337; `list_model` 25,211; `share` 23,221; `genpass` 22,453; `csv` 22,307; `emergency` 20,736; `passkey` 20,127; `totp` 18,829; `vaults` 15,970; `usage` 15,567; `seal` 13,465; `behind` 10,065; `unlock` 8,501; `groups` 3,073; `blob` 2,034; `xchacha` 1,852.

**The network, by package:** the road by tailcat 701,204: `tls` 286,686, `libtailcat` 192,900, `tcp6` 46,354, `tailcat` 39,235, `tcaddr` 30,362, `relaymap` 28,500, `wireguard` 26,789, `derp` 20,007, `secure` 12,522, `nacl` 8,998, `disco` 8,851. Near by and both: `road` 118,076, `nearby_apple` 18,784, `nearby` 400; `bonjour` and `here` have no function under their own name in the map.

## Made more than once

- **1,103 names have several bodies: 4,379 bodies, 4,165,164 bytes. Without all but the largest of each, 2,627,668 less.** That is the most that could ever be saved, not what can be: one name for several types is mostly code that must differ.
- **std's sort and its helpers: 684 bodies, 654,408 bytes** (`merge_idx` 60 times, 160,244; `sort_by_stack` 59, 128,256; `sort_runs_u8_small` 58, 84,388). They sort indices, so most differ only in how two items are compared. The first thing to ask the compiler session about.
- std's B-tree: 152 bodies, 153,336.
- In the app: `window` 16 bodies, 99,132; `App.land` 6, 41,472; `App.hear` 6, 35,200; `auto.push` 4, 34,960.
- **The same source file carried in several ports:** 58 functions, 78,680 bytes beyond the largest of each: `sjson` in four, `text` in up to ten, with six tables of letters (29,696).

## The tables (constants of 1,000 bytes or more)

| | Bytes |
|---|--:|
| public suffix list | 216,311 |
| Metal shaders: compiled 110,607, and **their source text 55,839** | 166,446 |
| curves and ciphers (two of them the same 24,576 bytes of Ed25519: std's and FROST's) | 107,432 |
| std: numbers to text, letters of Unicode, deflate | 97,324 |
| word lists: password health, generator | 52,736 |
| `text.ends_word`'s letters, six times | 29,696 |
| pictures | 6,208 |
| all others | 27,549 |
| **All** | **703,702** |

Translations are in the bundle's `words.pack` (217,540), not in the program. Fonts: none, the system's are used.

## The 20 largest symbols

| Bytes | Section | Part | Symbol |
|--:|---|---|---|
| 150,771 | `__cstring` | psl | the suffix list's text |
| 134,896 | `__unwind_info` | linker | the unwind index |
| 110,607 | `__const` | `pkg/ui` C | `ui_metallib` |
| 65,540 | `__const` | psl | the list's index |
| 55,839 | `__const` | `pkg/ui` C | `ui_shaders_msl` |
| 32,768 | `__const` | health | word table |
| 24,576 | `__const` | std, crypto | Ed25519's base table |
| 24,576 | `__const` | key_shares | the same table, for FROST |
| 19,940 | `__text` | screens | `draw_item` |
| 19,776 | `__text` | std, crypto | `sha512_compress_pairs` |
| 19,516 | `__text` | cbor | `doc_parse_general` |
| 19,200 | `__const` | key_shares | P-384's base table |
| 19,112 | `__text` | walk's driver | `Walk.run_line` |
| 19,072 | `__text` | state and work | `run_` |
| 19,008 | `__text` | walk's driver | `Walk.run_line`, a second body |
| 18,944 | `__text` | screens | `draw_detail` |
| 18,632 | `__text` | cbor | `doc_encode_det_with_scratch` |
| 18,624 | `__text` | screens | `draw_form` |
| 18,236 | `__text` | state and work | `items.run` |
| 17,664 | `__text` | `pkg/ui` | `engine.ensure_sidecars` |

## The two helpers

- **`vulti-mcp`** (355,216 in the bundle; sections 287,783): Blood's runtime and std 269,946 (94 %), its own code with `relay` 12,326.
- **`vulti-native-host`** (338,352; sections 263,998): Blood's runtime and std 252,553 (96 %), its own code with `relay` 6,902.

In the helpers' outputs a small row is labelled "pkg/ui, the C of the Mac": it is other C glue, a label of my script's; no `pkg/ui` is in them.

So neither gets much smaller by work on its own code: the thread pool and scheduler of `std.rt` alone are 163,179 and 160,569.

## What could go, by size (not tried)

1. One sort over indices with the comparison passed in: up to about 600 kB.
2. The trap records and texts, 1.3 MB: they are what says file and line after a crash. A choice, not a fault.
3. The walk's driver out of the bundle's program: 75 kB.
4. The shaders' source beside the compiled ones: 56 kB, if the compiled library loads on every Mac from macOS 15 on.
5. One `text` and one `sjson` for all ports: about 79 kB of code and 25 kB of tables.
6. Of the picture formats, those the app never writes or reads: `pkg/image` has PNG 142 kB, WebP's VP8 130, JPEG 112, WebP 80. Which are needed was not looked at.

## How

`size-mac/build.sh` builds as `workspace.sh` says; the link's driver is `clang-with-map.sh`, which adds `-Wl,-map,`. The manifest refuses that flag, so it goes by `BLOOD_CC`, with `BLOOD_RELEASE_CC=libllvm` to keep the usual back end. The program has the same size as an ordinary build of the renamed copy (15,757,286).
`baseline-linkmap.py` sums by object file. Blood writes objects that mix packages (the largest package of an object has 59 % of it on average), so `size-linkmap.py` goes by each symbol's name instead: package, namespace, function. Trap records carry their function's hash, unwind entries its name. A constant goes to the part whose code points at it.
Weak points: a function the optimizer put into another counts there; "state and work" against "screens" goes by the file a function's name is found in; code of std made for one part's types counts as std.

**Not run:** `--lto`, `--opt z`, or any of the savings above. `size-mac/` has the whole output for the three programs.
