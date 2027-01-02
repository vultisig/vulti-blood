# Where the iPhone app's bytes lie (decision 116)

2027-01-02, main 620d37edb, toolkit cffac068a, Blood 0.0.27. Goal: the whole app, without the watch, at most the Mac's 19.4 MB, then less.

**The phone's 29.4 MB are the whole app, and about 7 MB of it is waste of the link.** ios/lab's Xcode project, which the phone's builds come from, had none of the flags of ios/ui_shell/build.sh.

Measured on Linux: the real library for arm64 iOS (`blood build app --target ios-arm64 --emit staticlib`, with a stand-in for Apple's `libtool` and an empty SDK), linked by `ld64.lld` 18 from
the calls of its header, Apple's names left open. Without the Objective-C host, Apple's linker and the resources.

| Linked | Bytes |
|---|--:|
| as the Xcode project did: no flags | 21,879,976 |
| `-dead_strip` | 19,011,456 |
| `-x` | 16,055,256 |
| `-dead_strip -x`, as build.sh | **14,785,776** |
| and equal functions once (`--icf=safe`) | 14,685,360 |
| the Mac's app, the same way | 15,949,072 |
| VultiFill, for AutoFill and share | 2,177,592 |
| app, AutoFill and share as one library | 15,017,000 |
| that with `--opt s` / `--opt z` (not proposed: it is the crypto ports too) | 12,838,280 / 10,786,200 |

With and without `--release` the archive is the same, byte for byte.

**By part (the app alone, bytes):** screens and state 2,388,080; texts 875,889 (the suffix list 176,000 of it); `pkg/ui` 855,772; `app.system` 545,044; `pkg/image` 542,188; constants 388,141; the network: QUIC 329,732,
TLS 323,164, iroh 218,712, tailcat 195,116, road 145,384; std's cryptography 301,452; its runtime 293,748; its sort 74,000 (654,000 on the Mac in December). Space between functions: 301,212.

**Done, for 27.8:** the flags lie once, in `ios/link-flags`, for ios/ui_shell/build.sh, ios/ext/build.sh and the Xcode project (the app, AutoFill, share). Xcode strips a Release build before it signs
it. What each address was called stays beside the app (`VultiBlood.map`), never in it. `ios/lab/stripped.py` refuses an app that still has its names: both scripts of scripts/test-now and build.sh ask
it. Tried here on what lld linked: with the flags it passes, without `-x` it says 63,511 names and refuses. Xcode has not built it yet, and ios/lab/check.sh, which wants XcodeGen, was not run.
Android has all of it from the compiler: `--gc-sections`, `--icf=safe`, `-s`, and apk.sh strips again.
**Not explained:** 4 to 5 MB of the whole app that are neither program nor extension; asked of the iOS agent (queue 101).

## One library for the app, AutoFill and the share sheet (`vulti-wip/ios-one`, for 27.8)

`Frameworks/VultiFill.framework` holds all of the app but its `main` (`ios/ui_shell/program.m`, one call), and both extensions load it, as the Mac does. Made by `ios/ext/build.sh`, alone: for
ios/ui_shell/build.sh and for the Xcode project, so the two can no longer differ. 15,033,648 bytes in the place of 14,785,776 and 2,177,592: **1.93 MB less** (Linux, as above).

What the Xcode project did not have and has now, as build.sh had it: `no_dumps_apple.c` in the app itself (decision 63: a failure leaves no crash file; only the extensions had it), and the released look's
gold cover in the app switcher (`VB_LOOK_gold`).

Seen on Linux: the library compiles by the real script, for the rehearsal's names and for the released app's, and has no other app's name in it; the extensions' own tests (109 and 73 checks); the identity
checks of phone_names_test.py and guards.py (26 cases); main.m, program.m, BloodView.m and drive.m read against the stubs.

**Only a Mac and a phone can say:**
1. that both scripts build, link and sign it, and that Apple's linker says nothing of the extensions' use of it;
2. AutoFill and share: footprint at rest and with a login filled (`footprint -p`), and from the tap to the first page, five times each, before and after. The extension now loads Apple's frameworks for the
   camera, Vision, PDF and the radios as well. If that is slower to the eye, it does not land: speed goes before size;
3. the app's own start, before and after;
4. that nothing of UIApplication runs in an extension: by reading, only main.m, WatchSeam.m and the app's own screens ask for it, and no extension calls those. Apple asks that a library in an extension calls nothing that
   only an app may; this one holds such calls and never runs them there, which App Review could still ask about.

## Looked at, and left

- **Picture formats, `pkg/image`, 542,188:** the app shows pictures that people keep as files, and reads each of these formats for that (`core/files.blood`, `image.decode_secret`, whose buffers are
  wiped). None can go without a kind of picture no longer shown. Apple's ImageIO reads them too, and keeps copies that nobody here can wipe. So they stay.
- **The agent's tools, 121,224, and what SSH asks, 115,612:** the agent's desk is made where a helper asks for it, which no phone has. A constant that says "no desk on this system" would let the
  linker drop it: some 0.1 MB of the app, and as much on Android. SSH was not looked into: a phone may be asked to sign together with a computer. Small, and it touches the screens: after 27.8, if wanted.
- **Space between functions, 301,212:** the compiler lays each function at 64 bytes. A question of speed as well; not asked.
