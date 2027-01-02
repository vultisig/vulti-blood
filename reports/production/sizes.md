# How large the packages are

Written by `release/sizes.py` from `sizes.tsv`; not by hand. Bytes. "Released" is the released app, built from its source where the note says so. A package that grew by more than 2 % against the version before needs a reason (`sizes.py why`), or the fast gate is red.

| Package | | Released | 27.6 | 27.8 |
|---|---|--:|--:|--:|
| linux-x64 .deb | package | 80,153,048 | 8,405,312 | not measured |
| linux-x64 .deb | installed | 165,523,271 | 26,731,239 | not measured |
| linux-x64 .deb | program | not measured | 18,020,336 | not measured |
| linux-x64 .rpm | package | not measured | 8,859,253 | not measured |
| linux-x64 .rpm | installed | not measured | 26,731,239 | not measured |
| linux-x64 .rpm | program | not measured | 18,020,336 | not measured |
| linux-x64 .AppImage | package | not measured | 12,188,152 | not measured |
| linux-arm64 .deb | package | not measured | 8,035,844 | not measured |
| linux-arm64 .deb | installed | not measured | 22,836,591 | not measured |
| linux-arm64 .deb | program | not measured | 14,817,408 | not measured |
| linux-arm64 .rpm | package | not measured | 8,035,417 | not measured |
| linux-arm64 .AppImage | package | not measured | 11,815,432 | not measured |
| windows-x64 .exe | package | not measured | 8,736,067 | not measured |
| windows-x64 .msi | package | not measured | 13,118,464 | not measured |
| windows-arm64 .exe | package | not measured | 7,921,762 | not measured |
| windows-arm64 .msi | package | not measured | 12,678,656 | not measured |
| mac .app | package | 103,107,318 | 19,429,162 | not measured |
| mac .app | program | 73,909,840 | 17,044,240 | not measured |
| mac .dmg | package | not measured | 12,091,445 | not measured |
| android-arm64 .apk | package | not measured | 14,910,529 | not measured |
| android-arm64 .apk | program | not measured | 14,404,384 | not measured |
| android-arm64 .aab | package | not measured | 8,640,145 | not measured |
| android-arm64 .aab | program | not measured | 14,404,384 | not measured |
| wear-arm64 .apk | package | 15,436,495 | 4,167,304 | not measured |
| wear .aab | package | 15,911,143 | not measured | not measured |
| web .zip | package | not measured | 4,785,845 | not measured |
| web .zip | installed | not measured | 11,382,205 | not measured |
| web .zip | program | not measured | 10,263,906 | not measured |
| extension chrome .zip | package | 91,151 | 100,677 | not measured |
| extension firefox .xpi | package | not measured | 100,760 | not measured |
| vulti-agent linux-x64 .tar.gz | package | 40,282,772 | not measured | 2,635,083 |
| vulti-agent linux-x64 .tar.gz | installed | 59,080,030 | not measured | 5,241,703 |
| vulti-agent linux-x64 .tar.gz | program | not measured | not measured | 5,216,608 |
| vulti-agent linux-arm64 .tar.gz | package | not measured | not measured | 2,547,857 |
| vulti-agent linux-arm64 .tar.gz | installed | not measured | not measured | 4,423,759 |
| vulti-agent linux-arm64 .tar.gz | program | not measured | not measured | 4,398,664 |

**Not measured in 27.8:** linux-x64 .deb, linux-x64 .rpm, linux-x64 .AppImage, linux-arm64 .deb, linux-arm64 .rpm, linux-arm64 .AppImage, windows-x64 .exe, windows-x64 .msi, windows-arm64 .exe, windows-arm64 .msi, mac .app, mac .dmg, iphone .app, android-arm64 .apk, android-arm64 .aab, wear-arm64 .apk, wear .aab, apple-watch .app, web .zip, extension chrome .zip, extension firefox .xpi, vulti-agent mac-arm64 .tar.gz, vulti-agent mac-x64 .tar.gz, vulti-agent windows-x64 .tar.gz.

**Notes**

- released, linux-x64 .deb, package: built from its source at 3f6bfc16
- released, linux-x64 .deb, installed: built from its source at 3f6bfc16
- released, mac .app, package: 26.9, arm64, a release build; reports/handoff/mac/sizes-27-6.md
- released, mac .app, program: reports/handoff/mac/sizes-27-6.md
- released, wear-arm64 .apk, package: built from its source at 3f6bfc16, both processors in one
- released, wear .aab, package: built from its source at 3f6bfc16, both processors in one
- released, extension chrome .zip, package: 26.9, zipped by its own script
- released, vulti-agent linux-x64 .tar.gz, package: 26.9, put together by hand from its source, not its download
- released, vulti-agent linux-x64 .tar.gz, installed: the same; the Java runtime 36,033,071 of it
- 27.6, windows-x64 .exe, package: the test package, which is what is handed out
- 27.6, windows-x64 .msi, package: the test package, which is what is handed out
- 27.6, windows-arm64 .exe, package: the test package, which is what is handed out
- 27.6, windows-arm64 .msi, package: the test package, which is what is handed out
- 27.6, mac .app, package: reports/handoff/mac/sizes-27-6.md
- 27.6, mac .app, program: libvulti_blood.dylib; reports/handoff/mac/sizes-27-6.md
- 27.6, mac .dmg, package: reports/handoff/mac/sizes-27-6.md
- 27.8, vulti-agent linux-x64 .tar.gz, package: a trial, not for use yet
- 27.8, vulti-agent linux-arm64 .tar.gz, package: a trial, not for use yet
