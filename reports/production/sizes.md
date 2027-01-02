# How large the packages are

Written by `release/sizes.py` from `sizes.tsv`; not by hand. Bytes. "Released" is the released app, built from its source where the note says so. A package that grew by more than 2 % against the version before needs a reason (`sizes.py why`), or the fast gate is red.

| Package | | Released | 27.12 | 27.14 | 27.15 | 27.17 |
|---|---|--:|--:|--:|--:|--:|
| linux-x64 .deb | package | 80,153,048 | 8,174,800 | 8,177,628 | 8,180,880 | 8,184,724 |
| linux-x64 .deb | installed | 165,523,271 | 25,329,985 | 25,338,981 | 25,343,087 | 25,347,183 |
| linux-x64 .deb | program | not measured | 16,594,776 | 16,602,968 | 16,607,064 | 16,611,160 |
| linux-x64 .rpm | package | not measured | 8,621,893 | 8,623,413 | 8,626,937 | 8,630,105 |
| linux-x64 .rpm | installed | not measured | 25,329,985 | 25,338,981 | 25,343,087 | 25,347,183 |
| linux-x64 .rpm | program | not measured | 16,594,776 | 16,602,968 | 16,607,064 | 16,611,160 |
| linux-x64 .AppImage | package | not measured | not measured | not measured | 11,897,336 | not measured |
| linux-arm64 .deb | package | not measured | not measured | not measured | not measured | 7,841,300 |
| linux-arm64 .rpm | package | not measured | not measured | not measured | not measured | 7,841,897 |
| windows-x64 .exe | package | not measured | not measured | not measured | 8,578,282 | not measured |
| windows-x64 .msi | package | not measured | not measured | not measured | 12,942,848 | not measured |
| windows-arm64 .exe | package | not measured | not measured | not measured | 7,699,259 | not measured |
| windows-arm64 .msi | package | not measured | not measured | not measured | 12,407,808 | not measured |
| mac .app | package | 103,107,318 | not measured | not measured | not measured | not measured |
| mac .app | program | 73,909,840 | not measured | not measured | not measured | not measured |
| android-arm64 .apk | package | not measured | 13,958,073 | 13,964,737 | 13,965,953 | 13,972,545 |
| android-arm64 .apk | program | not measured | 13,435,544 | 13,442,208 | 13,443,424 | 13,450,016 |
| android-arm64 .aab | package | not measured | 8,325,219 | 8,330,167 | 8,330,830 | 8,334,727 |
| android-arm64 .aab | program | not measured | 13,435,544 | 13,442,208 | 13,443,424 | 13,450,016 |
| wear-arm64 .apk | package | 15,436,495 | not measured | not measured | 6,555,518 | 6,822,392 |
| wear .aab | package | 15,911,143 | not measured | not measured | not measured | 5,359,197 |
| web .zip | package | not measured | 4,858,898 | 4,861,149 | 4,861,908 | 4,863,061 |
| web .zip | installed | not measured | 11,543,978 | 11,550,711 | 11,553,799 | 11,556,909 |
| web .zip | program | not measured | 10,389,247 | 10,395,980 | 10,399,058 | 10,402,168 |
| extension chrome .zip | package | 91,151 | 108,507 | 108,507 | 108,513 | 108,675 |
| extension firefox .xpi | package | not measured | 108,589 | 108,589 | 108,596 | 108,758 |
| vulti-agent linux-x64 .tar.gz | package | 40,282,772 | not measured | not measured | 2,638,328 | 2,638,435 |
| vulti-agent linux-x64 .tar.gz | installed | 59,080,030 | not measured | not measured | 5,245,906 | 5,245,906 |
| vulti-agent linux-x64 .tar.gz | program | not measured | not measured | not measured | 5,220,704 | 5,220,704 |
| vulti-agent linux-arm64 .tar.gz | package | not measured | not measured | not measured | 2,550,174 | 2,550,341 |
| vulti-agent linux-arm64 .tar.gz | installed | not measured | not measured | not measured | 4,427,154 | 4,427,154 |
| vulti-agent linux-arm64 .tar.gz | program | not measured | not measured | not measured | 4,401,952 | 4,401,952 |

**Not measured in 27.17:** linux-x64 .AppImage, linux-arm64 .AppImage, windows-x64 .exe, windows-x64 .msi, windows-arm64 .exe, windows-arm64 .msi, mac .app, mac .dmg, iphone .app, apple-watch .app, vulti-agent mac-arm64 .tar.gz, vulti-agent mac-x64 .tar.gz, vulti-agent windows-x64 .tar.gz.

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
- 27.15, linux-x64 .AppImage, package: the Linux session's
- 27.15, windows-x64 .exe, package: the test package, which is what is handed out
- 27.15, windows-x64 .msi, package: the test package, which is what is handed out
- 27.15, windows-arm64 .exe, package: the test package, which is what is handed out
- 27.15, windows-arm64 .msi, package: the test package, which is what is handed out
- 27.15, wear-arm64 .apk, package: signed, both halves, the Wear session's
- 27.17, linux-arm64 .deb, package: the Linux session's
- 27.17, linux-arm64 .rpm, package: the Linux session's
- 27.17, wear-arm64 .apk, package: signed, both halves, the Wear session's
- 27.17, wear .aab, package: both halves, the Wear session's

**Why it grew**

- 27.8, extension chrome .zip, package: the released app's gold icons, 7,772 bytes more in the four sizes
- 27.8, extension firefox .xpi, package: the released app's gold icons, 7,772 bytes more in the four sizes
- 27.10, wear-arm64 .apk, package: the 32-bit half is in the same package now
- 27.17, wear-arm64 .apk, package: the library for the mark on the watch's face
