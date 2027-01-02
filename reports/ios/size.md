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
**Next:** one library for the three, 1.95 MB less, to be proved on a device (an extension's memory and start; nothing of UIApplication called in one).
