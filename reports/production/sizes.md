# How large the packages are

Written by `release/sizes.py` from `sizes.tsv`; not by hand. Bytes. "Released" is the released app, built from its source where the note says so. A package that grew by more than 2 % against the version before needs a reason (`sizes.py why`), or the fast gate is red.

| Package | | Released | 27.8 | 27.10 | 27.11 | 27.12 |
|---|---|--:|--:|--:|--:|--:|
| linux-x64 .deb | package | 80,153,048 | 8,141,852 | 8,172,664 | 8,173,384 | 8,174,800 |
| linux-x64 .deb | installed | 165,523,271 | 25,236,746 | 25,325,351 | 25,325,351 | 25,329,985 |
| linux-x64 .deb | program | not measured | 16,504,664 | 16,590,680 | 16,590,680 | 16,594,776 |
| linux-x64 .rpm | package | not measured | 8,586,073 | 8,618,753 | 8,619,925 | 8,621,893 |
| linux-x64 .rpm | installed | not measured | 25,236,746 | 25,325,351 | 25,325,351 | 25,329,985 |
| linux-x64 .rpm | program | not measured | 16,504,664 | 16,590,680 | 16,590,680 | 16,594,776 |
| linux-x64 .AppImage | package | not measured | not measured | 11,885,048 | not measured | not measured |
| windows-x64 .exe | package | not measured | 8,458,110 | 8,570,359 | not measured | not measured |
| windows-x64 .msi | package | not measured | 12,727,808 | 12,918,272 | not measured | not measured |
| windows-arm64 .exe | package | not measured | 7,605,419 | 7,695,110 | not measured | not measured |
| windows-arm64 .msi | package | not measured | 12,202,496 | 12,390,912 | not measured | not measured |
| mac .app | package | 103,107,318 | not measured | not measured | not measured | not measured |
| mac .app | program | 73,909,840 | not measured | not measured | not measured | not measured |
| android-arm64 .apk | package | not measured | 13,813,801 | 13,954,745 | 13,957,049 | 13,958,073 |
| android-arm64 .apk | program | not measured | 13,307,656 | 13,432,216 | 13,434,520 | 13,435,544 |
| android-arm64 .aab | package | not measured | 8,243,223 | 8,321,161 | 8,322,997 | 8,325,219 |
| android-arm64 .aab | program | not measured | 13,307,656 | 13,432,216 | 13,434,520 | 13,435,544 |
| wear-arm64 .apk | package | 15,436,495 | not measured | 6,453,118 | 6,453,118 | not measured |
| wear .aab | package | 15,911,143 | not measured | not measured | not measured | not measured |
| web .zip | package | not measured | 4,793,578 | 4,854,782 | 4,855,700 | 4,858,898 |
| web .zip | installed | not measured | 11,404,240 | 11,537,328 | 11,538,733 | 11,543,978 |
| web .zip | program | not measured | 10,284,534 | 10,382,597 | 10,384,002 | 10,389,247 |
| extension chrome .zip | package | 91,151 | 108,506 | 108,507 | 108,506 | 108,507 |
| extension firefox .xpi | package | not measured | 108,589 | 108,589 | 108,589 | 108,589 |
| vulti-agent linux-x64 .tar.gz | package | 40,282,772 | not measured | not measured | not measured | not measured |
| vulti-agent linux-x64 .tar.gz | installed | 59,080,030 | not measured | not measured | not measured | not measured |

**Not measured in 27.12:** linux-x64 .AppImage, linux-arm64 .deb, linux-arm64 .rpm, linux-arm64 .AppImage, windows-x64 .exe, windows-x64 .msi, windows-arm64 .exe, windows-arm64 .msi, mac .app, mac .dmg, iphone .app, wear-arm64 .apk, wear .aab, apple-watch .app, vulti-agent linux-x64 .tar.gz, vulti-agent linux-arm64 .tar.gz, vulti-agent mac-arm64 .tar.gz, vulti-agent mac-x64 .tar.gz, vulti-agent windows-x64 .tar.gz.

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
- 27.8, windows-x64 .exe, package: the test package, which is what is handed out
- 27.8, windows-x64 .msi, package: the test package, which is what is handed out
- 27.8, windows-arm64 .exe, package: the test package, which is what is handed out
- 27.8, windows-arm64 .msi, package: the test package, which is what is handed out
- 27.10, windows-x64 .exe, package: the test package, which is what is handed out
- 27.10, windows-x64 .msi, package: the test package, which is what is handed out
- 27.10, windows-arm64 .exe, package: the test package, which is what is handed out
- 27.10, windows-arm64 .msi, package: the test package, which is what is handed out
- 27.10, wear-arm64 .apk, package: signed with the test key; both halves
- 27.11, wear-arm64 .apk, package: signed with the test key; both halves

**Why it grew**

- 27.8, extension chrome .zip, package: the released app's gold icons, 7,772 bytes more in the four sizes
- 27.8, extension firefox .xpi, package: the released app's gold icons, 7,772 bytes more in the four sizes
- 27.10, wear-arm64 .apk, package: the 32-bit half is in the same package now
