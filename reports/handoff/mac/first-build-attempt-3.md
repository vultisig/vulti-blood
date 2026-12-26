# First Mac build, attempt 3: the app runs on both Blood libraries

2026-12-26, Apple M5 Max, Xcode 27.2. App branch `vulti-wip/first-mac-build-a2` at `8e3283f7` (local, not pushed); Blood core and tailcat from vulti-blood `fb6d7c4b`, built with the fork `0.0.23 (#a6b7e1c4)`. No Rust core, no Go tailcat, no iroh.

- **It works:** the first-vault path, pairing and sync, over Bonjour and over Blood's tailcat. No trap and no wrong result. No Swift file had to change for the tailcat.
- **It is a probe build that was walked,** as in attempt 2: software keys in files, test folders, a sandbox. The branch's own app is unsigned and was not launched.
- **Direct paths work on a Mac,** for the first time: in the app, and in the library's own check. Both devices were on this one Mac.
- **Not shown: the unmodified tailcat library inside the app.** It takes only a relay with a publicly trusted certificate. The one public run allowed was spent and failed, because my sandbox hid the Mac's root certificates. All in-app tailcat results are from a copy with one line changed (below).
- **Size,** `strip -x`: app 57,768,072 at baseline, 42,898,197 in attempt 2, now **29,060,469** bytes. Main executable 44,261,656, 31,000,344, now **17,162,616**.
- **Speed:** as attempt 2. Unlock at 10,000 logins 2.5 s (Rust 5.4 s). Over tailcat, Blood and Go take the same time in the app.
- **Own port:** 47833. The real app keeps 47823.

## For the cloud sessions

| # | What | For |
|---|---|---|
| 1 | **Traps: none. Wrong results: none.** Nine new scripts ran on this build and on the Rust core from the same start vault and showed the same screens, but for the order of events within one minute in Activity | core |
| 2 | **A relay that is refused says nothing.** When no relay certificate is trusted, `tc_server_start` succeeds, the app logs "server started" and puts a tailcat address in its code, and the other device waits: "no answer yet; trying again". Seen with the local relay and in the public run. Whether Go does the same was not tried | networking |
| 3 | **The roots need `com.apple.SecurityServer`.** With that one service denied, `SecTrustSettingsCopyCertificates` gives 0 certificates instead of 157, and every relay is refused. `trust-domains.swift` shows it. Worth checking in the AutoFill extension, which has a sandbox of its own | networking |
| 4 | **Relay only, 1,000 logins, first sync:** Blood 395 to 681 ms, direct 379 to 391. Not seen at 10,000 | networking |
| 5 | **Fixed since the tailcat report:** the certificate cost. First connection 110 ms, the others **0.12 ms** (104 ms each before) | networking |
| 6 | `docs/APP-PROTOCOL.md` on the app branch still says 47823. Not changed | app |

`log stream` for `vulti.blood` ran beside the probe runs up to the last checks and showed nothing. A test line sent at the end did show, so an error logged there would have been seen.

## The port, and what else is shared with the real app

`8e3283f7` sets 47833 in `Tailnet.swift` and in Android's `Tailnet.kt`, and mends a comment in `HostServer.swift`. The desktop app has no such constant.

| Thing | Shared? |
|---|---|
| Listening port | was, now its own |
| Agent, browser, SSH and Safari sockets; Darwin notification; keychain services; Bonjour type; preview folder; help cache | own |
| Mach or XPC names, message ports, hot keys, distributed notifications | none posted |
| Ports 47823 and 47824 **inside** a tailcat tunnel | same number, left alone: part of the protocol, reachable only with the vault's keys, not open on the Mac |
| Log subsystem `org.vulti.net` | same: both apps' lines mix in one log |
| General clipboard; Firefox extension id `vulti@vulti.app`; helper file names; MCP server name `vulti` | same |
| `VULTI_AGENT_SOCKET`, `VULTI_BROWSER_SOCKET` | same names, read by debug builds only |

This was read from the source and the built binary. The two apps were not run side by side on purpose.

## The build

- **Core:** `drop-in.sh`, 10 s, 329 functions, 8,971,008 bytes. The fork needs no patch any more.
- **Tailcat:** 25 functions, 3,379,632 bytes. **494 of 494** calls the same as Go's. `live.py`, Blood to Blood through a relay on this Mac: all as expected, with a direct path (the changed copy).
- **App:** Release, arm64, `VULTI_RUST=YES`, 139 s, no error.
- **Duplicate symbols: none.** 334 global symbols in the core, 63 in tailcat, none in both; no linker warning.

## Sizes

Bytes, arm64, unsigned, same method as before.

| `strip -x` | Baseline | Attempt 1, code kept | Attempt 2 | **Attempt 3** |
|---|---:|---:|---:|---:|
| App, sum of files | 57,768,072 | 37,827,824 | 42,898,197 | **29,060,469** |
| Main executable | 44,261,656 | 28,450,216 | 31,000,344 | **17,162,616** |
| AutoFill executable | 9,229,520 | 5,100,912 | 7,621,152 | 7,621,152 |
| `vulti-mcp` | 96,040 | 96,040 | 96,040 | 96,040 |
| `vulti-native-host` | 76,400 | 76,400 | 76,400 | 76,400 |
| Safari executable | 78,792 | 78,792 | 78,792 | 78,792 |

| As built | Baseline | Attempt 1, code kept | Attempt 2 | **Attempt 3** |
|---|---:|---:|---:|---:|
| App | 77,776,280 | 53,646,448 | 59,515,877 | **44,385,557** |
| Main executable | 60,966,216 | 42,352,856 | 45,302,888 | **30,172,552** |

| Main executable, link map | Baseline | Attempt 1, code kept | Attempt 2 | **Attempt 3** |
|---|---:|---:|---:|---:|
| App's Swift | 8,590,875 | 8,265,613 | 8,337,868 | 8,335,173 |
| Core: Rust, or Blood | 6,198,003 | 2,714,005 | 4,446,488 | 4,403,467 |
| `vulti_ffi.swift` | 659,869 | 1,013,236 | 1,663,948 | 1,663,948 |
| tailcat: Go, or Blood | 15,205,868 | 15,205,868 | 15,205,868 | **1,594,721** |
| iroh | 6,994,527 | 0 | 0 | 0 |
| All file-backed sections | 38,176,798 | 27,472,296 | 29,956,074 | **16,254,736** |

Go also reserved 33,815,968 bytes of zero-filled memory; Blood reserves 3,197. The app's own Swift is now the largest part.

## How far it got

| Stage | Result |
|---|---|
| Launch, name, create, save, lock, unlock, add a login, the list, edit, delete, Get, decoy, wrong picture | as attempt 2 |
| Pair a second device over Bonjour | works; both hold both logins 1.0 s after the code is read |
| Unlock together, a login added on each, a password changed on B, over Bonjour | right on both |
| Pair over Blood's tailcat | works, direct |
| The same unlock and sync over Blood's tailcat | right on both, direct and relay only |
| Go's tailcat in one copy, Blood's in the other | works when Blood shows the code. The other way cannot be tested here: Go's address carries `InsecureForTests`, which Blood refuses on purpose |

**The changed copy.** One line in a scratch copy of `blood/net/libtailcat/engine.blood` reads `SSL_CERT_FILE` on macOS as on Linux, so a relay on 127.0.0.1 can be trusted. In each tailcat run the two devices had different Bonjour types and no Tailscale address, so only tailcat could join them.

**The unmodified library** starts, picks a relay and gives its address. Against the local relay it gets no further, as expected. In the public run it found its nearest relay at 150 ms, then every connection was refused because of finding 3. I did not run it again.

## Timings

Medians of five in ms, same method and vaults. The load was 1.6 to 3.8 before every run. The Rust and attempt 2 columns are that report's, at load 1.4 to 3.0.

| UI, state drawn | Rust | Attempt 2 | **Attempt 3** |
|---|---:|---:|---:|
| 1,000: launch to home | 179 | 191 | 181 |
| 1,000: name to code | 65 | 50 | 31 |
| 1,000: code answered to list | 680 | 396 | 398 |
| **1,000: unlock, both parts** | 745 | 447 | **433** |
| 1,000: open one letter | 91 | 85 | 66 |
| 1,000: open All | 2978 | 2992 | 3076 |
| 1,000: search "a" / "amber" / "mail" | 112 / 127 / 129 | 111 / 112 / 129 | 99 / 106 / 107 |
| 1,000: lock | 190 | 409 | 405 |
| 10,000: launch to home | 177 | 179 | 183 |
| 10,000: name to code | 265 | 132 | 109 |
| 10,000: code answered to list | 5121 | 2366 | 2374 |
| **10,000: unlock, both parts** | 5378 | 2496 | **2483** |
| 10,000: open one letter | 695 | 1365 | 1039 |
| 10,000: search "a" / "amber" / "mail" | 129 / 147 / 154 | 126 / 133 / 138 | 101 / 110 / 110 |
| 10,000: lock | 96 | 83 | 62 |

Opening one letter at 10,000 is unsteady: 644 to 1054 now, 615 to 2265 in attempt 2, 628 to 703 with Rust. Lock at 1,000 is unsteady too: 184 to 447 now, 190 to 435 with Rust. `VULTI_RUST` is off for Rust and on for Blood. "All" was not opened at 10,000.

| Engines only, no screens | Rust | Attempt 2 | **Attempt 3** |
|---|---:|---:|---:|
| 1,000: save all / unlock, both devices / read all | 1114 / 1010 / 40 | 516 / 425 / 4.8 | 530 / 443 / 4.6 |
| 10,000: save all / unlock, both devices / read all | 9739 / 9998 / 309 | 4474 / 4253 / 113 | 4569 / 4406 / 116 |
| 10,000: search "a" / "amber" / "mail", in the core | 0.35 / 0.14 / 0.34 | 0.54 / 0.11 / 0.72 | 0.48 / 0.08 / 0.74 |
| Bonjour, 1,000: linked / all across / one save | 1050 / 1656 / 320 | 987 / 1432 / 165 | 1007 / 1326 / 163 |
| Bonjour, 10,000: linked / all across / one save | 1063 / 11779 / 1642 | 1053 / 8161 / 807 | 999 / 8257 / 811 |

### tailcat: Go against Blood

Same Blood core, same relay on this Mac, runs taken in turn. Every "direct" run went direct and every "relay" run stayed on the relay (`TS_DEBUG_NEVER_DIRECT_UDP=1`).

| Engines, medians in ms: linked / all logins across / one save | Go | Blood |
|---|---:|---:|
| 1,000, direct | 45 / 427 (1) / 141 | 43 / 387 / 139 |
| 1,000, relay | 49 / 405 (1) / 142 | 48 / 594 / 142 |
| 10,000, direct | 249 / 7732 / 806 (2) | 251 / 7655 / 792 |
| 10,000, relay | 252 / 7654 / 806 | 259 / 7737 / 799 |

(1) Two of Go's five runs took about 2.06 s, direct and relay alike. No Blood run did.
(2) Four runs: in the fifth, Go did not link within 60 s. Blood linked in 20 of 20.

| In the app, medians of five in ms | Go, direct | Blood, direct | Go, relay | Blood, relay |
|---|---:|---:|---:|---:|
| Code read to vault open on the second device | 1337 | 1255 | 1290 | 1259 |
| A login saved on A is on B | 130 | 132 | 132 | 131 |
| A login saved on B is on A | 138 | 139 | 136 | 130 |
| A password changed on B is on A | 131 | 118 | 137 | 116 |

- About 1.0 s of the first row is the app's own wait before it tries tailcat (`Tailcat.headStart`).
- The last three rows include about 0.1 s of the probe's own button press.
- **The load was 3.3 to 6.2,** over 4 in 17 of 20 runs, because my own builds were running. The vault held two to four logins.
- These are not times over a real distance: both devices and the relay were on one Mac.

## Parity: the 221 rows of `baseline-features.md`

| Result | Attempt 2 | **Attempt 3** |
|---|---:|---:|
| Works | 35 | **68** |
| Part of it tried, and that part is right | 24 | 36 |
| Does nothing, the same with Rust (row 5, not tried again) | 1 | 1 |
| Trap | 0 | 0 |
| Wrong | 0 | 0 |
| Not tried | 161 | 116 |

**New under "works", 33 rows:** 31, 34, 46, 57, 62, 64, 65, 70, 74, 78, 91, 94, 95, 97, 99, 103, 107, 113, 115, 119, 120, 121, 138, 141, 146, 148, 151, 159, 165, 171, 212, 213, 218.

Set by calling the app's function, not through the screen: 65 (label), 70 (second factor), the file choice of 99, 115, 119, 120 and 121, and the sort orders.

| Row, in part | What was tried | Left |
|---|---|---|
| 39 | a login added while locked | the other kinds |
| 47 | label, recent, recently changed | newest, user name, retired |
| 52 | groups by label | user name, folding |
| 71 | Update, on a locked edit and on a member's edit | Keep both, Discard, a true clash of two devices |
| 73 | numbers and special characters off and on | the number of words |
| 79 | "Code on one device", in a one-device vault | two devices |
| 85 | an otpauth file | Aegis, 2FAS |
| 101 | the preview shows | Quick Look, export |
| 108 | bold | the rest |
| 112 | make a folder | rename, delete |
| 122 | the backup file is written to a test folder, and again after a change | its settings |
| 123 | the banner shows; "Not now" in attempt 2's path | Back up from it |
| 131 | the form for a new code opens | making it; the old key stopping |
| 143, 150 | Everything on; the member's page shows | by kind, by member |
| 145, 147 | the code shows; "Sending, 2 of 2" | Copy, Send; files after |
| 152 | a member's changed password reaches the owner and is taken over | a member's new login |
| 169 | the Inbox count and the review page | its connections |

Still in part, as attempt 2 left them: 2, 12, 15, 19, 35, 38, 42, 54, 67, 89, 93, 125, 132, 134, 164, 208 (now a weak password too), 217.

`FAIL` lines left in the logs come from the scripts (a wrong button name, a wait for something that was not due) or from the relay limits above. The nine scripts gave the same ones on Rust.

## Commands

Scripts are in `first-build-probe-3/`; their paths point at the scratch folder they ran in.

```sh
drop-in.sh A2; checks/net/libtailcat/build.sh HEADERS tc-blood; build-app.sh LOG   # libraries and app
build.sh A2 OUT; rebuild.sh; verify.sh APP                    # probe builds; TC= other tailcat, RUST= Rust core
both.sh ext1 ... ext7                                         # parity scripts, Blood then Rust; norm.sh compares two logs
pair.sh NAME VA SA VB SB; pairtc.sh blood|go NAME ...; mixed.sh go|blood
insync.sh blood|go auto|relay N; insum.py insync.txt          # in-app sync
bt.sh; timings.sh; tctime.sh; tmed.py FILE...                 # timing builds, runs, medians
```

## State left behind

- **A2:** one commit, `8e3283f7`, not pushed. Worktree clean. **In place, both ignored by git: Blood's tailcat** in the CTailcat macOS slice (`c88f3e44383bd60d...`) and today's Blood core. To go back to Go: `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a3/keep/libtailcat_macos.go.a`; attempt 2's core is beside it.
- **vulti-blood, uncommitted:** this file and `first-build-probe-3/`.
- No process of mine is running and no build of mine is in Launch Services. Two settings files stay, as after attempt 2: `~/Library/Preferences/org.vulti.blood.plist` and `org.vulti.blood.second.plist`.

## Not done

- **The unmodified tailcat library joining two copies of the app.** Needs one more run through the public relay, with `com.apple.SecurityServer` allowed in the sandbox. That is over the one run I was given, so it needs a yes.
- The branch's own app: needs signing, or the owner's word.
- `mac.sh`'s run through the public relay with this newer library; `judge-mac.sh`.
- Two real machines, two networks, sleep and wake, a relay lost midway.
- Attempt 2's builds were not timed again; the loads were alike.
- Keychain, Secure Enclave, Touch ID, camera, AutoFill, browsers, the agent helper, SSH signing; an Intel build.

## 2026-12-26, 20:19: the unmodified tailcat through the public relay

**It works.** Two copies of the attempt 3 probe build, with the **unmodified** Blood tailcat, paired a test vault and synced it through `tc301a.ipn.dev`. One run, approved by the owner; it passed the first time and was not repeated. This replaces the "Not shown" point at the top and the first point under "Not done".

**What ran:** `first-build-probe-3/public.sh` with `scripts/publicA.txt` and `publicB.txt`: pair, lock both, unlock together, add a login on each, change a password on B. The archive in the probe was compared with the unmodified one before the start (`c88f3e44383bd60d...`). No `SSL_CERT_FILE`. The whole script was first run against the relay on this Mac, with the changed library.

**The sandbox:** `isolate-public.sb` opens the network and `com.apple.SecurityServer`. The keychain files, `securityd.xpc`, `secd` and the owner's Vulti folders stay denied. Checked offline first: **157** system roots, not 0.

**Only tailcat, only the relay:** a different Bonjour type on each copy, no Tailscale address, a relay map holding region 301 alone, and `TS_DEBUG_NEVER_DIRECT_UDP=1`. Both copies said "relay" throughout.

| Step | Time | On this Mac's own relay, relay only |
|---|---:|---:|
| Nearest relay answers | 303 ms | 1 ms |
| Pairing: code read to connected | 6.4 s | 1.0 s |
| Pairing: code read to both done | 10.9 s | 1.2 s |
| Unlock: code read to connected | 6.3 s | 1.0 s |
| Unlock: code read to vault open on B | 7.3 s | 1.1 s |
| Login saved on A is on B | 0.57 s | 0.13 s |
| Login saved on B is on A | 0.54 s | 0.13 s |
| Password changed on B is on A | 0.60 s | 0.12 s |

- One run each for the first five rows on this Mac's relay (the rehearsal); the last three are the medians above.
- The load was 7.5 at the start, from other work on this Mac. About 1 s of each connection is the app's own wait.
- **For the networking session:** connecting took over 5 s beyond that wait, both times. Go was not run beside it, so whether that is the distance or Blood is open.
- Twice the link logged "fingerprints differ when quiet: a fresh sketch" and put itself right. Not seen whether Go does so at this distance.
- **Result:** every login, password and note was compared on both sides and was as typed. No failure, no trap line.

**Not tried:** direct paths with the unmodified library in the app; two machines or two networks; `mac.sh`'s public part.

**State:** nothing was rebuilt in A2. Its archives are still Blood's tailcat (`c88f3e44383bd60d...`, 3,379,632 bytes) and Blood's core (`dfb1102ac31b13bb...`, 8,971,008 bytes). No process of mine is left, and no build of mine is in Launch Services.
