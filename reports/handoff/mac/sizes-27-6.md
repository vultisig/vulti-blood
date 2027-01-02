# Sizes of 27.6 on the Mac, beside 26.9 (queue 205)

2 January 2027, by looking alone: the kept builds, not an app in use. Both arm64 only, release builds, signed for development. 27.6 is `60619c3ce`. Bytes are the sum of the files (`stat`); `du -sk` is what the folder takes on the disk, in KiB.

| | 27.6, bytes | `du -sk` | 26.9, bytes | `du -sk` |
|---|---|---|---|---|
| the app whole | 19,429,162 (43 files) | 19,060 | 103,107,318 (92 files) | 100,880 |
| main program | 70,096 + 17,044,240 (`libvulti_blood.dylib`) | | 73,909,840 | |
| AutoFill, whole | 515,550 | 512 | 26,714,403 | 26,124 |
| AutoFill, its program | 109,872 | | 24,801,648 | |
| Safari's extension, whole | 760,728 | 788 | 397,632 | 428 |
| Safari's extension, its program | 173,200 | | 111,472 | |
| `vulti-mcp` | 186,320 | | 107,168 | |
| `vulti-native-host` | 169,728 | | 103,392 | |
| `Resources` of the app | 639,260 | 636 | 1,820,121 | 1,872 |
| zip by `ditto` | 10,575,764 | | 28,612,718 | |
| .dmg | 12,091,445 | | none kept | |

- The app whole is 18.8 % of 26.9's, so 5.3 times smaller; as a zip 37 %.
- Larger than in 26.9: Safari's extension and the two helpers.
- The AutoFill of 26.9 carries the core a second time; that of 27.6 has no library of its own in it.
