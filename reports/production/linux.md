# Linux: towards production

31 December 2026. Branch `vulti-wip/linux-files`: Blood 0.0.27, the one compiler for every platform. Two commits of it were tried, both built here by the recipe with the announced hashes: `0dda65b32` (`eb60a19b…`) and the candidate `565f42c7` (`f77f9ca7…`); from the same source they give the same app and helpers, byte for byte. Back end libLLVM 20.1.2; the toolkit's own C and the link by clang and lld 23.1.8, since clang 18 has no `#embed` (`linux/pkg/cc.sh` holds both to `release/pins`). That byte for byte was seen with the toolkit at `83bd1933`; the figures of the next section but the speeds are of `565f42c7` and the toolkit `vulti/ui-0.0.27` `7877893d`. One container: Ubuntu 24.04, x86-64, 4 cores, no graphics card. Not ready: see "Owed".

## Blood 0.0.27 against 0.0.25

Same machine, `checks/linux/compare.py`, medians of 5. The new build also has the identity in the keyring, no core dumps and very large pictures.

| | 0.0.25 | 0.0.27 |
|---|---|---|
| Start until the button is painted, ms | 740 | 753 and 760; one run gave 843, and the build before it varied as much (742, 868) |
| Processor time in the first 8 s, ms | 1,150 | 1,090 to 1,200 |
| At rest, 5 s | 0 | 0 |
| Memory (PSS), MB | 159.0 | 153 in the later runs, 159.5 in the first |
| App, bytes | 16,082,880 | 16,145,136; 17,321,696 with iroh, which main has since |
| `.deb`, bytes | 7,737,308 | 7,526,096 (7,923,904 with iroh), with xz's filter for x86 code, which alone saves about 476,000 |

What broke: a layer that needs a raw `extern service` has to be handed it from `main` (the opener); `origin.patch` and some names, mended by the Android session's branch, which is merged here. Nothing else.

Run on `b37adc59d` as a release build (`VB_KIND=release`, names of a trial, packaged): `vault.py` 39 of 39 on X11 and on Wayland (a vault with a picture key alone, its backup, and its return on a new computer), `doors.py` 11, `once.py` 10, `reminder.py` 14, `browser.py` 6, `identity.py` 12, `identity_new.py` 5, `side.py` 8, `key_lost.py` 4. On a test build of the commit before: `daily.py` 89, `web.py` 34, `pair.py` 34, each on both desktops, `files.py` 31. `release/check.py linux` finds nothing in either package. App 16,330,720 bytes, `.deb` 7,683,028, `.rpm` 8,085,549 without the translators' tables.
The toolkit's `linux_shell_tests` 83 of 85; the two others (Compose sequences; a probe that clang 18 does not build) fail without the Linux commits too.
The release build is compiled with `-DUI_RELEASE` whoever starts it, and stops if one of the toolkit's switches is still in the program: `BLOOD_UI_FRAMES`, `BLOOD_UI_HEADLESS_SCRIPT`, `--headless-render` and `--headless-daemon` were.
**A release build did not go through** before: its workspace stopped at the words of the tests' driver, which a release has not. And the extension in the package had the test build's name and host, so the app would not have answered it; `release/check.py` found that. Both mended. `VB_LINUX_TPM=1` with `VB_KIND=release` stops with an error before anything is made.
**The workspace's whole suite** (`blood test app --skip-tag slow --timeout=120`): 920 of 920 on `b37adc59d`, with main merged in; two tests that fill or hang a disk need more than the 30 seconds that a test has by itself on this machine. The first run ever, 828 of 851, had 23 red: all of them tests that play a Mac (Quick Look, the SSH agent, "this Mac", a PDF's preview, a row's menu while another is open) or that ran out of time. None was a fault of the app. Before those, a passkey code held to the camera was one: it was not told for what it is on Linux and Windows.

**At rest**, locked, in 10 seconds: 43 wakings on X11 and 44 on Wayland (by the kernel's count of switches), 15 seconds after the start: 12 of the network's thread, which had 100 until it learned to rest (`reports/net/road-idle.md`), 20 of the two that listen to the desktop, 4 iroh's, 5 the window's own. On X11 the window's thread had 66: with every frame it asked the desktop some six questions about the display, twice. It asks now when the answer may have changed: the window moved, a monitor came or went, a panel changed, or a minute is over.

**The window comes at once** also when the keyring is locked: 0.33 s to the window in `checks/linux/identity.py`, where it was 20 s. The keyring's own question stands beside it. A "no" is taken: nothing asks again until the person presses something that needs a key, and then once. What was pressed before waits and is done when the keyring opens. While the question stands open the app uses 310 ms of processor time in 10 s; after a "no" 850 ms, for it is looked at every two seconds and each time drawn, by software here.

- **The network's identity** is an item of the keyring (the secrets review's design). One that lay in a file goes in, and the file goes once the keyring gives it back. No keyring, a refusal, or one that nobody unlocks: the file stays. Seen with a stand-in, and with GNOME's own keyring for the first case. A new one: `checks/linux/identity_new.py`, 5 of 5, with a relay in a network that has nothing but itself: made when the first code is shown, in the keyring and in no file, the same at the next start, another where it was taken away.
- **The key that opens the vault is gone from the keyring:** nothing is made, a page says so. `checks/linux/key_lost.py`, 4 of 4 with GNOME's own keyring; the build before the rule fails 2. The way by the TPM, which is off, has the same rule: `tpm_app.py`, 13 of 13 on a TPM in software, on this commit too.
- **A missing header of the desktop** stops the build and is named: tried without Wayland's, wgpu's, D-Bus's, RandR's and HarfBuzz's. Before, the same build said "ok" and gave a program without a window.

## Installed and removed in a clean system

30 December 2026, version 27.0-1 from `16eee985`. Ubuntu 24.04 made by debootstrap, in a chroot; what the package depends on was there already from an earlier run.
`.deb` `dce43f7ae8caf0e892de759ec4ca0550a17e5a5531bc7887e61e47cc4823c6fb`, `.rpm` `1f9aa6e96066f353b7e8b6b3c11e7bbf4d0cba7dcc7b24e46af78f7d8eb17068`.

- `package-deb.sh` 15 of 15: installed, installed again, removed, purged; a link in the shared folder's place is refused. `package-rpm.sh` 13 of 13, with rpm on that Ubuntu.
- The app as it was installed there, with that system's libraries: a new vault made, locked, opened again after a new start, a login added, found by Get and edited. `vault.py`: 4 of 4 while the vault is made, then 29 of 29 on X11 and on Wayland. From outside came the screen, the keyring and the other services of the test, and a Vulkan driver, since Ubuntu's own does not run on this machine's processor.

## On Fedora

The `.rpm` of `b37adc59d`, a release build (SHA-256 `d458b240ac5a051c2074aaddbaca5523030864b2ce93e2f1498b686a76da2774`, 8,085,549 bytes), on Fedora 45. Fedora's own container image (`Fedora-Container-Base-Generic-45-1.4.x86_64.oci.tar.xz`, SHA-256 `cfd51bdc8a26bc6f23c6993145e19e9a2be4c7af2aefa1f309c5e05e5beac197`, from `dl.fedoraproject.org`, as its CHECKSUM file says; that file's signature was not checked) started its dnf, which made a fresh root from the release repository as it was frozen, each package by Fedora's signature.

- `checks/linux/package-fedora.sh`, 19 of 19: dnf installs it and brings what it asks for (Vulkan's loader, Mesa's drivers, xdg-utils, polkit) and what it recommends (keyring, portal, poppler-utils); no library is missing; again; removed, and what accounts share is kept.
- `vault.py`, the app installed there, on Fedora's glibc, Mesa and LLVM: 39 of 39 on X11 and on Wayland.
- `files.py`: photos, texts and PDFs by Fedora's poppler, 30 of 31. The last one hides the PDF tool on this computer and not in the Fedora, so it says nothing.

A root and not a running Fedora: its kernel, its SELinux, its desktop, keyring, portal and polkit were not there; the test's own were. The package is not signed, and dnf says so.

## Files in the vault

`checks/linux/files.py`, in the running app: photo, PNG, text, PDF, a file of no known kind and one of exactly 16 MB go in and come out with the same bytes; a byte more is refused and said; renamed, deleted, there after a new start. Pictures open large, a text opens whole (new, on Windows too), a PDF shows its pages one by one with the Windows app's controls and opens large. Nothing decrypted is on the disk afterwards, in the app's folders and in `/tmp`.

**A PDF is drawn by another program: a difference from the released app,** which draws it in its own process. Ours calls the system's `/usr/bin/pdfinfo` (how many pages) and `/usr/bin/pdftoppm` (one page) of poppler-utils, by these paths alone, the file by a socket to its input, the pixels by a pipe from its output (`linux/ui_shell/pdf_linux.c`). So the parser of a file that anybody may have made is not in the process that holds the open vault. The package names poppler-utils under Recommends; without it, or where it fails, the page says "No preview. Use Export", as for a file with a password.

What the child cannot do, each tried by a stand-in tool that means harm (`checks/linux/pdf_jail.py`, 25 of 25; seven broken copies of the C are caught):

| | How |
|---|---|
| Reach the network, or any other socket | a seccomp filter; without it the tool is not started. **Not a network namespace:** Ubuntu 24.04 and others keep those from programs without rights |
| Write, make, delete or change a file | the same filter, by the flags of `open`; and a file size limit of 0 |
| Read the person's files | Landlock, from Linux 5.13 on: the system's programs, libraries and fonts alone. **On an older kernel it could read them,** though tell nobody |
| Start a program, look into or signal another, use the kernel's keyring | the filter |
| Know anything of us | an empty environment, no descriptor but its three, arguments that are numbers of ours |
| Stay, or eat the machine | 10 s by the clock, then killed; 10 s of processor, 1 GB of memory, output no larger than the page asked for |

Its pixels are looked at for their size before they are used, and wiped with the page. The kernel's own copies in the pipe and the ended process are not ours to wipe.
**Less than the released app has:** a text cannot be selected with the pointer (the toolkit has no such text), Copy takes all of it; a PDF's pages are turned, not scrolled, and one opened large is not turned there.

## The web, and the breach check

New on Linux: "Check for breached passwords" works, and with it Help from the web, its pictures and the relay map, which all came to nothing here before. `linux/ui_shell/on_linux/web_linux.blood` asks by the connection that the app has for its relays (`blood/net/secure`, TLS 1.3, checked against the system's own roots), so no HTTP client and no TLS were added to the app. The rules of what may be asked are the shared ones (`ui_shell.fetch`): https alone, five digits of the hash and never more, no redirect for them. As the released app: no proxy, nothing kept, 15 s without a byte and 60 s in all. Four threads of its own, so that no dialog waits for a page.

`checks/linux/web.py`, 35 lines, X11 and Wayland: the running app in an empty network with a stand-in server, which only a hosts file and a root certificate of the test's make the right one; nothing in the app knows of it. Off by default and then silent; five digits, padded, nothing else said; the count shown. A 503, a redirect, more than 1 MiB, a reply cut short: no count, and "incomplete". A certificate of an unknown CA, for another name, out of date, or TLS 1.2 alone: the same, **and the digits were never sent.** A server that says nothing holds up nothing, and Lock closes its connection. The reader of replies has four tests of its own, 26 replies cut four ways each.

**A failed check looked like a good one.** The shared app knew that a check was incomplete and did not say so. It does now, on every platform, on the page Password health, above everything else: "Breach check incomplete: some passwords could not be checked. Logins without a breach warning may still be breached.", in the colour of an error, with "Try again", which asks for the missing ones alone. While the check is off, a PC and a phone say "Turn on the breach check in Settings." The Linux and the Windows app also have the released desktop app's lists of the breached, the old and those without a one-time code.

**A server that speaks TLS 1.2 alone is not heard**; the released app would hear it. No public server was asked from here: the first real answer of Have I Been Pwned has still to be seen on a PC.

**Time**, `checks/linux/web_beside.py`: the 5,000 logins, 4,991 ranges, from the first asked to the last, both apps asking the same server on this computer, one connection for each range in both.

| The net, there and back | Released, s | Blood, s |
|---|---|---|
| 0 ms, medians of 3 | 42.9 | **22.0** |
| 20 ms, one run | 347.0 | **87.7** |

The released app asks one after the other, this one four at once, as the Mac's.

## Day to day

`checks/linux/daily.py`, new: one person, one device, the running app from the first login to the deleted vault: logins and their history, codes, cards, IDs, Wi-Fi, keys, search, sorting, retiring, notes, folders, CSV in and out, backups, decoy, locked Add and Edit, activity, renaming, deleting. 89 lines of 89 on X11 and on Wayland. A code is held to RFC 6238 worked out beside it, a Wi-Fi network's QR is read from the screen by zbar, the CSV by Python's own reader. It has not been compared picture by picture with the released app.

`checks/linux/pair.py`, new: two of this app on two desktops of one computer, in one closed network: a vault of two devices made and its key checked, logins and a file synced, each opened by the other's code (from a picture of its screen; there is no camera here), saves while locked, renamed on both. 34 of 34 on both desktops. Of two edits made while they could not speak, the later one is on both, 15 to 28 s after they can again. Until then both say "Linked" and the minute of the last sync.

`checks/linux/share.py`, new: two people, each with a vault of their own, in a closed network with a relay of the test's (`closed.py`): the owner says no, then yes; the other finds by Get what is shared and nothing else; a change follows in 14 s; an edit comes back and waits for the owner's yes; removed, it is gone there. Then by kinds: a note and a file are there 3 to 4 s after the switch, the file byte for byte; a member's new login is the owner's by itself, an edit of a note waits for the yes; files off for this one member, and one login no more shared, go from there and leave the rest. 36 of 36 on both desktops.

`checks/linux/three.py`, new: a vault of three devices; one is lost and replaced, and the old one is refused by the others. 15 of 15 on both desktops.

`checks/linux/kinds.py`, new: what `daily.py` left: a note's ten formats as Markdown and its menu, a private key, a label of one's own, a reused password, five kinds saved while locked and found after the unlock, four kinds chosen alone. 23 of 23 on both desktops, on `vulti-wip/linux-agent-text`.

**Found by it and mended:** "Let an agent change them" told a person on Linux to add `vulti-mcp` by its bare name, which no shell finds: in the packages up to 4430. Now it is the whole path of this copy's. Claude Code takes the line as it is copied, and what it saved is answered by the app.

`checks/linux/first_run.py`, new: the first run, with no browser, with one and with three on the computer: nothing to set up; the row opens the browser's steps; each by its name. It comes once. 11 of 11 on both desktops, on `vulti-wip/linux-browser-row`; the packages up to 4430 have no such row.

`checks/linux/agent.py`, new: `vulti-mcp` on two pipes, as an agent starts it: refused, allowed one login of two, sorting it, a new password held and given up, ended, locked. No password was in anything it was told. 32 of 32 on both desktops. No real agent and no browser were there.

**Found by it and mended, in the shared app, for every desktop:** the person closes the question, and the agent hears nothing: the app says no in its next turn of work, and nothing asked for that turn (100 s and more, also in the packages of 75a4fb6ef). The tests called the turn themselves. Now the app knows that it is owed, and three lines in the tests say when. It is on main.

**And in the same question:** Allow is grey for its first two seconds, and who ticked a login within them found it grey after them too, for nothing woke the window. In the packages up to 4430. The two seconds stay, against a press by accident: pressed 0.7 s after the question it gives nothing. Now the seconds are counted while the question waits: 24 of 24 on both desktops, and a line in the tests that fails without it. `vulti-wip/agent-allow`.

`checks/linux/fill.py`, new: Chromium 159 and the app of the release package on one desktop, the package's extension, helper and socket between them, on pages that stand in for sites: filled and signed in, locked and unlocked, searched, copied, added, changed, "Save?", a password made in the page, a card, a setup key saved and its code filled, a login filled on another address. 33 of 33 on both desktops. What the site got is read at the site. No Firefox, no real site.

`checks/linux/bot.py`, new: the released app's own `vulti-agent` 26.9, by java, against our app with a vault of two devices, in the closed network: it joins by the copied share code, asks for a login, is declined, asks again, is allowed for a week and has that password and no other; End access takes it; one login, then all, always available. The question stands on both of the owner's devices and goes from both. 22 of 22 on both desktops.

**Found by `share.py` and mended, in the shared app, for every platform:** nobody could take another person's share. The app said its first word before it had named the session to the network, which refuses that; "Connection lost" stood there 0.3 s after the scan. The tests' link in memory took every word; now it is as strict as the network, and with it the old order fails three tests. That mend is a branch of its own, `vulti-wip/share-scan`. A row without a name for a screen reader, under "Shared with", has one. And on Linux alone automatic sync was not given the addresses it may dial.

**Found by `daily.py` and mended, in the shared app:** in a note, Bold on an empty line, then a word, gave `****word`. The two marks alone are a horizontal rule, out of which our editor moved the caret; the released app leaves it between them. A test, red before.

### The decoy, long lists, codes and photos

On the x64 program of build 4435, X11 and Wayland, no network, test words:

- `checks/linux/decoy.py`, new, 37 of 37 on both. Get held, what the decoy shows, six pages of Settings with the same words in both, each one's activity, retired logins, a new key in the decoy and in the vault, and Delete vault from the decoy. How long each unlock takes is not measured here.
- `checks/linux/more.py`, new, 46 of 46 on X11 and 40 of 40 on Wayland, where no files are dropped and the window's least size is not asked. Letters from 40 rows, several accounts of a site, labels that fold, four photos on an ID, a note's box, link and picture, codes from a picture, from two of Google's transfer pictures and from Aegis, 2FAS and link files, files dropped from another program, Return and Esc.

Every one-time code is held against one that the check computes itself. The export files and transfer pictures are written by the check: none was made by those apps. Its QR codes are drawn by segno 1.6.1 from PyPI, `segno-1.6.1-py3-none-any.whl`, SHA-256 `e90c6ff82c633f757a96d4b1fb06cc932589b5237f33be653f52252544ac64df`, a tool of the check alone.

## AppImage

For testing only, no release package: AppImage's own runtime, somebody else's code, stands in front of the program, and the released app has none. `linux/pkg/appimage.sh` repacks the `.deb`'s program and names the runtime by its SHA-256. `vault.py` 39 of 39 on X11, as root. It has no unlock by the computer's password, no folder shared by accounts, no daily reminder and no menu entry; the browser's link to the app holds while the app is open. No agent can be connected to it: its helper's path is gone with the mount, and the health page says so in place of the line (`vulti-wip/agent-helper-path`; up to 4430 it gave a line that cannot work).

## Icon

The red shield, in eight sizes from 16 to 512, drawn from `mac/ui-shell/AppIcon.icon` by `linux/pkg/icon.py` (`--check` draws them again). Taken back out of the six test packages, all 74 pictures, the browser extension's among them, are red by `checks/brand.py`.

## arm64

Built on this x86-64 machine (`linux/pkg/arm64.sh`) from `18d8a444a` with the final pins: `.deb` 8,073,840 bytes, `.rpm` 8,072,273, a test build. The desktop's libraries are 161 packages of Ubuntu's, each held to its SHA-256 (`linux/pkg/arm64.debs`), from the archive's snapshot of 30 December; before, whatever the archive had on the day. The link is by the same lld as on x86-64; before, by the cross binutils' `ld`, which nothing had pinned. The renderer's library is wgpu-native's own v29.0.1.1 for aarch64 (SHA-256 `015fcdf1…`, `release/pins`).

Run under qemu's user mode, without a window: `blood/ui_app/walk.sh` 520 lines of 520, the same as on x86-64 in each of its 15 scenarios, on this build; with one of the day before, a vault made on arm64 opens on x86-64 and the other way round (57 lines of 57 each); `vulti-mcp` starts and answers. **Not run on hardware: the window, the graphics, the keyring, the packages' installation, and every speed.**

## Keys in a TPM

Written, and OFF until its cryptography has been read: `reports/linux/tpm.md`.

## Beside the released app on one computer (decision 73)

No file of the two packages has the same path. Folder, keyring attribute (`vulti-blood`, not `vulti`), polkit action, timer, icon and window class are the app's own.

**`otpauth:` links.** Both offer to open them, and where the person never chose, the desktop takes the first by file name. `vulti-blood.desktop` came before `vulti.desktop`, so installing this app took the links from the released one. The desktop's name for it (file, icon, window class) is therefore `vultiblood`, proposed for the owner to confirm; package, program and folders stay `vulti-blood`. `checks/linux/side.py`, 8 of 8, and red with the name of before. The released app offers no file types.

**Both at the same time:** `checks/linux/together.py`, new: the released app 26.9 and this one on one desktop, in one home folder, with one keyring and one network, each with a vault of its own. On build 4443, X11: 24 of 25. Each has its own sockets, files and logins; a login saved in one leaves every file of the other as it was, byte for byte; Get finds its own alone; a password that the released app copies within our minute stays until its own is over; Lock in one is none in the other; either ends, and starts again, beside the other.

The 25th is red, and a fault of ours: on X11 the window says it is `vulti-blood`, where its desktop file says `vultiblood`, so a dock or a task list cannot find its icon. On Wayland the name is right. Mended in the toolkit on `vulti/x11-window-class`, 25 of 25 with it; it comes with the next pin after its review.

Not run: both with one browser, both in a share with each other, and the two on Wayland.

## Start and rest, beside the released app

With Blood 0.0.25. `checks/linux/compare.py`: the released 26.9, built from source here at `3f6bfc16`, and our package, both unpacked. X11, a new home folder each start, drawn by software, medians of 5.

| | Released | Blood |
|---|---|---|
| From start until the first screen's button is painted, ms | 2,552 (2,310 to 2,864) | **780** (758 to 832) |
| Processor time in the first 8 s, ms | 5,280 | **1,200** |
| Processor time in 5 s at rest, ms | 20 | **0** |
| Memory (PSS), MB | 267 | **159** |
| Installed, MB | 159 | **23** |
| `.deb`, bytes | 80,153,048 | **7,737,308** |

The same on 0.0.27 with all of main, a release build: 852 ms (816 to 954) against 2,571 (2,421 to 2,726); processor time 1,450 against 5,020 ms; memory 162 against 274 MB.

**Get, unlock and save**, `checks/linux/beside.py`, medians of 7, on the release build of `b37adc59d` with the final pins (compiler `565f42c7`, toolkit `7877893d`), 31 December; the vault made by hand in each app: one device, a picture key, one login. From the key or the click until the window looks as it stays, told from its pixels.

| | Released, ms | Blood, ms | Processor time, ms |
|---|---|---|---|
| Get while locked, to the login | 266 | **56** | 560; **100** |
| The picture key chosen, to the page for the name | 2,342 | **2,133** | **3,900**; 6,780 |
| The name typed, to the open vault | 496 | **81** | **1,390**; 1,650 |
| A new login saved, to what follows | 535 | **163** | 1,160; **530** |

The day before, on toolkit `a099afadd`, the figures of both were lower (46 against 206, 1,595 against 1,955, 73 against 462, 132 against 459): the machine is not always as fast, and only the two beside each other can be compared.

Of the processor time while a picture key is read about half is the software renderer, which draws the waiting circle (by thread: 2,220 of 4,340 ms); there is no graphics card here. It was more: the toolkit drew what moves 120 times a second, now 30 times where the processor does it.

**A click that was answered two seconds late.** On X11, 6 of 300 saves had nothing on the screen for 2.2 s. The graphics driver shows each picture from a thread of its own, and a screen reader is answered from another; both read the connection on which the window's clicks arrive, and a click that one of them read lay in memory until the window's thread looked again by itself. Both have a connection of their own now. With two processors kept busy, 200 saves each: before, 3 late ones; after, none, the slowest 223 ms. Wayland was not concerned.
**With 5,000 logins more**, the same CSV brought in by each app (`beside.py ... large`), medians of 4, the same build:

| | Released, ms | Blood, ms | Processor time, ms |
|---|---|---|---|
| The name typed, to the open vault | 8,647 | **1,540** | 13,410; **7,920** |
| A letter more in the search | 47 | 38 | 100; 75 |
| A new login saved, to what follows | 1,601 | **357** | 5,715; **1,265** |

The search's time is until the window stands still, and the list was already short before the last letter: no more than that both are fast enough. A PC with a graphics card was not compared.

## Mended today

| What | Shown by |
|---|---|
| Without a graphics card the start screen used 3.2 of 4 cores without end | idle use 319 % before, 0 % after; on a PC with a card it still moves all the time |
| A 17th link was refused while 16 openers ran | the toolkit's test |
| One damaged frame ended an MJPEG camera | a test, red before |
| No browser was told of the helper, and the package had no extension | `checks/linux/browser.py`, 6 of 6: a real Chromium with the packaged extension is answered by the app |
| The packages lacked the notices of others' work | read in both packages. Needs `THIRD-PARTY-NOTICES.md` of `vulti-wip/review-store`: merge that first, or `build.sh` stops |
| The `.rpm` did nothing after it was removed | its script is in the package; run on Fedora 45 |

## Run on the packaged build of 0.0.25

`vault.py` 27 of 27 on X11 and on Wayland, and its new scene `join` 3 of 3 on each. `doors.py` 11, `once.py` 10, `reminder.py` 14, all pass. The toolkit's `linux_shell_tests` 67 of 67, `host.py` 37 of 37 on each desktop with the address sanitizer (before the last toolkit commit), `a11y.py` 40 of 40. App 16,082,880 bytes, no AVX.
Of the Linux workspace's tests picked by name, 120 of 122 pass. The two others fail on main too: one expects the Mac's rows in Settings, the other is `Paste on the Scan page` (`desktop_tests.blood:71`), which is about Linux and Windows and has to be looked at.

## Build 4435

`6a7a7c4a9`, all six files built from exactly it. Taken back out of the packages, x64 and arm64: 40 pictures with 0 faults, `check.py` 0 of 52 faults, the same programs in the three files.

The x64 program of the `.deb`, in a closed network with test vaults:

| Check | Result | Desktop |
|---|---|---|
| `vault.py` | 39 of 39 | X11 and Wayland |
| `fill.py`, with the extension's own keys | 33 of 33 | X11 |
| `agent.py` | 32 of 32 | X11 |
| `share.py` | 36 of 36 | X11 |
| `kinds.py` | 23 of 23 | X11 |
| `pair.py` | 34 of 34 | X11 |
| `three.py` | 15 of 15 | X11 |
| `bot.py`, against the released `vulti-agent` 26.9 | 22 of 22 | X11 |
| `first_run.py` | 11 of 11 | X11 |
| `vault.py`, the AppImage | 39 of 39 | X11 |

The package tests: `.deb` 15 of 15, 4435 over 4430 by apt among them, `.rpm` 13 of 13. Not run: a window on Fedora, a real computer, a graphics card. On arm64 the program was only started, under qemu: no window, no install.

## Build 4438

`7c86390a6`, all six files built from exactly it; pictures, words and programs as for 4435, x64 and arm64. `.deb` 15 of 15, `.rpm` 13 of 13, 4438 over 4435 by apt.

The x64 program, closed network, test vaults, X11 where nothing else is said: `vault.py` 39 of 39, on Wayland too and in the AppImage; `fill.py` 33; `first_run.py` 11; `agent.py` 32; `share.py` 36; `kinds.py` 23; `pair.py` 34; `three.py` 15; `bot.py` 22; `more.py` 46, each of as many. `decoy.py` 37 of 37 in three runs of four.

**The fourth, and what it was:** on "Back up your vault" a press on Lock did nothing. A save in the background drew a spinner above the buttons for some 70 ms and moved Lock by 22 pt as it was pressed; the backup buttons were off for as long. On film. Seen with 3 of 8 new keys on this machine under load; the page has it since 30 December, so 4435 too. Mended on two branches: the page (`vulti-wip/press-stays`) and, for every button, the toolkit (`vulti/press-stays`). With both, 12 runs of `decoy.py` under the same load lost no press. Neither is in 4438.

Not run: a window on Fedora, a real computer, a graphics card. On arm64 the program was only started, under qemu.

## Build 4443

`2375bfc61`, all six files built from exactly it; the x64 `.deb` and `.rpm` came out byte for byte the same in another session. `check.py` 0 of 52, `brand.py` 40 pictures without a fault for each architecture, the notices in all six, the same programs in the three of an architecture. `.deb` 15 of 15, `.rpm` 13 of 13, 4443 over 4438 by apt.

The x64 program, closed network, test vaults, X11 where nothing else is said: `vault.py` 39 of 39, on Wayland too and in the AppImage; `fill.py` 33; `first_run.py` 11; `agent.py` 32; `share.py` 36; `kinds.py` 23; `pair.py` 34; `three.py` 15; `bot.py` 22; `more.py` 46; `decoy.py` 37, each of as many.

`decoy.py` broke off once before that, at its first press, with three checks starting at once. Two of these test desktops could be on one X screen (see "The test desktops" under Build 4461); no fault of the app.

**Killed in the middle of a save:** `checks/linux/killed.py`, new. A save of one login is 109 steps on the disk here (32 writes, 38 syncs, 32 renames, 7 deletes). The app was killed with SIGKILL at each of them once: before a rename, a sync or a delete, and in the middle of a write. 109 of 109: the vault opened, the two other logins were as before, the edited one was whole, 56 times with its old password and 53 times with the new, and no half file was left. In 24 of them the next start said "Could not save the vault"; in 10 of those 24 the new password was there all the same. `--torn` cuts the slots short after a kill, and the check then fails as it should. A process that is killed, not a computer that loses its power: what the disk's own cache does is not tried.

**A full disk:** `checks/linux/full.py`, new: the app's folder on a small disk of its own, filled up. With nothing left, and with 4, 20, 64, 196 and 1,024 KiB left, a save is there whole or refused and told, and after another start the vault opens with every login, each time. A refused form is kept, and saved once there is room. An unlock with no room opens the vault. Get is refused then, for the limit on its tries cannot be kept, and answers at once with room again; a locked Add is refused and told. 23 of 23.

An unlock with no room says "Not saved" once, and opening a login says nothing. Counted on the program of `vulti-wip/not-saved`.

**A bad network:** `share.py` in the closed network made worse by the kernel (`VULTI_NET`, `checks/linux/closed.py`), two people through a relay, the packets counted:

| Network | Lost | Result |
|---|---|---|
| three of ten packets lost | 1,292 of 4,479 | 36 of 36 |
| 64 kbit a second, and 3 % lost | 175 of 5,968, 136 more for want of room | 36 of 36 |
| nothing at all for 8 of every 40 seconds, and 10 % lost | 841 of 5,498 | 36 of 36; one login came after 44 s instead of 4 |

Counted on the program of `vulti-wip/fetch-no-panel`. On 4443 the first of them failed at its first step: while the list of relays was asked for, at the app's start, "Choose your key" did nothing, so on a slow network the vault could not be opened by its picture until that answer came or was given up. Seen in 3 starts of 4 with 30 % lost, in none of 4 without; 6 of 6 with the mend. Not run: a real network, and two devices of one person on a bad one.

**The slow tests:** `blood/ui_app/slow.sh` at `2375bfc61` on this Linux machine, from nothing: tests 18 of 18, devices, gate and walk green. Two and three devices; the onlooker with 9,260 values, and 5,690 beside other work, 0 of them tell the vault from its decoy; 520 lines of the walk, 0 wrong. Not run here: asks, iphone, notices, core, vectors, others.

**What a screen reader gets:** `checks/linux/a11y.py`, the toolkit's adapter read by libatspi and by D-Bus, with both sanitizers, on the pin's Linux files: 40 of 40, and 11 broken copies of it seen. Orca itself has not spoken.

Not run: a window on Fedora, a real computer, a graphics card. On arm64 the program was only started, under qemu.

## Build 4448

`9f0e2cdb8`, all six files built from exactly it; the x64 `.deb` and `.rpm` the same bytes as in another session. `check.py` 0, `brand.py` 40 pictures without a fault for each architecture, the notices in all six. `.deb` 15 of 15, `.rpm` 13 of 13, 4448 over 4443 by apt.

The x64 program, closed network, test vaults: `vault.py` 39 on X11, on Wayland and in the AppImage; `fill.py` 33; `first_run.py` 11; `agent.py` 32; `share.py` 36; `kinds.py` 23; `pair.py` 34; `three.py` 15; `bot.py` 22; `more.py` 46; `decoy.py` 37; `full.py` 23; `browser.py` 6; `killed.py` 30 of its 109 steps: each of as many. With the release's own extension zip in place of the package's: `browser.py` 6 of 6, `fill.py` 33 of 33. `share.py` on a bad network: 30 % lost 36 of 36, nothing for 8 of every 40 seconds 36 of 36, 64 kbit a second not finished in its time.

Red at first and green alone: `pair.py` once, `share.py` at 30 % lost once, `decoy.py` once, where after Delete vault and a restart the app was not seen for 25 seconds. Two of these test desktops could be on one X screen (see "The test desktops" under Build 4461); no fault of the app.

## Build 4455

`a02a426ee`, toolkit `cffac068`, all six, the x64 two the same bytes as in another session. `check.py` 0 of 54, brand, notices, `.deb` 15, `.rpm` 13, 4455 over 4448: as above. The same checks as at 4448, each of as many; `killed.py` 28 of 28 steps. Asked for a code while both devices are locked, the other shows it within 0.1 s, four times.

A press on Unlock that did nothing, once, in `killed.py`: two of these test desktops could be on one X screen (see "The test desktops" under Build 4461); no fault of the app.

**Pictures of a code.** The codes between devices grow with the vault's name and the address. On a screen of one pixel for a point their squares are now two and now three pixels wide, and a picture of the screen is not read at some lengths, by ZXing 3.5.3 itself as by its port here: 10 of 13 pictures of the app, the same ones by both. Drawn on whole pixels (`vulti-wip/code-whole-pixels`, not to land) 48 of 48 drawn pictures are read, now 38. As a camera sees the screen (turned, tilted, blurred, with the screen's raster; made by a script, not by a camera), pairs of the same view, read before and after:

| | ZXing | zbar 0.23.93 |
|---|---|---|
| the same distance | 794, 792 of 1,728 | 367, 321 of 864 |
| the code as large in the view | 372, 380 of 864 | 274, 305 of 864 |

Worse at some lengths with either, so the drawing stays as it is; "Copy code" is beside each code. No phone was tried. numpy 2.2.6 for the script, from PyPI, SHA-256 `fd83c01228a688733f1ded5201c678f0c53ecc1006ffbc404db9f7a899ac6249`.

**A broken scale on Wayland:** at 1.25, 1.5 and 1.75 the toolkit told the app 2. The window is drawn at the right one. Mended on `vulti/wayland-display-scale` of the toolkit.

## Build 4461

`60070f3f4`, all six, the x64 two the same bytes as in another session. `check.py` 0 of 54, brand, notices, `.deb` 15, `.rpm` 13, 4461 over 4448.

**The test desktops.** Each check made its screen with an X server that chose a free number. What tells it that a number is taken is a socket of the network, and a check in a network of its own (`share.py`, `bot.py`, `apart.py`) did not see it: both were `:0`, and the clicks of one went into the other's app, or its screen ended with the other. Two servers started so both said `:0`, and a client of the first reached the second. That made presses that did nothing, windows that did not come and checks that were red once; it cannot make a check green. `desk.py` now takes a number that no other check holds, in whichever network.

With that, three checks at a time, each of as many: `vault.py` 39 on X11, on Wayland and in the AppImage; `share.py` 36, twice; `bot.py` 22; `apart.py` 11; `more.py` 46; `killed.py` 28 of 28 steps; `decoy.py` 37; `browser.py` 6; `agent.py` 32; `kinds.py` 23; `fill.py` 33; `first_run.py` 11; `three.py` 15; `full.py` 22, its last scene not ended in the time.

New: `unlocks.py`, the unlock with a second device over and over, each asking in turn: 100 of 100, median 0.2 s from the scan, longest 1.0 s. `apart.py`, a vault of two devices in two networks that meet at a relay alone: 11 of 11, made 1.3 s after the scan. It does not show what was slow in 4455: that build is as fast in it.

## Build 4463, and a first start from nothing

`6714d332f`, all six, built and not handed out; the same checks as at 4461, each of as many, none red, three at a time; `full.py` 23 of 23, `unlocks.py` 100 of 100, `pair.py` 34.

`fresh.py`, new: an account that has nothing yet. No `~/.local/share`; a data folder that is named and lies three folders deep, not there; one beside the home's files, not there. Each time a new device's first page, a vault made, started again, opened: 15 of 15 on 4463's successor `9291e7109`, and on 4463 but for one stumble of the check itself, mended since. The 26.64 `.deb` in a clean Ubuntu, started twice by a new account: the same first page. `slow.sh`'s part `fresh` builds the package and runs it (`vulti-wip/fresh-start`); with the line away that makes the folder above the app's, it fails in all three.

## Owed

- A running Fedora, with SELinux and its own desktop. Graphics by a computer's own driver.
- TPM keys: written, off, not read by a cryptographer, no real TPM asked.
- arm64 on a real machine.
- Upgrade from a released version and back: nothing run on Linux.
- The breach check and Help against the real servers.
- Firefox and Flatpak browsers: the files are written and tested as files, no such browser has run.
- Real polkit, logind, NetworkManager, portal, camera, graphics card, a PC without AVX.
- The features row by row: 163 of 197 owed rows have a check of their own (`reports/linux/rows.tsv`), 108 of them whole. Most of what is left needs another system's part, or a page not yet walked.

## Build 26.64, not handed out, and two links with one device

26.64 (`cf5775ce1`) was dropped before it was handed out. All six packages were built from it; the .deb and .rpm for x64 have the release session's sums. Same contents in all forms, brand and notices clean,
a real `apt` and `rpm` upgrade from 26.46-4463 with a vault made by the older one, which opens afterwards with its login and password (`upgrade.py`, 8 of 8 each). The walks: all green but one line of
`three.py`; `decoy.py` and `browser.py` were not finished on this build.

The red line: two own devices that dial each other at one moment keep two links, for as long as both are open, and the foot of the list names the device twice. Not new: with three devices just after their vault
is made, four runs beside each other, 4448 had it in 4 of 20, 4463 in 12 of 20, 26.64 in 6 of 20. A link has a name only in a test build, and by the name it was told which of the two ends.

The mend (`vulti-wip/one-link-each`, `002902d32`, into 27.4): without names the link that the lower number dialled stays; with a released device at the other end nothing is ended here. Its release build: 0 of 24 by
the first count; by `links_once.py`, which holds the list still for 8 s, 34 of 34, with 4463 beside it 6 of 10. An earlier form of that check, with a limit of 40 s and nine readings in each look, said no in 2 of 12 with the
right list on the screen at its end; what it saw before was not kept, and the later form has not seen it. `pair.py` 34 of 34, `three.py` 15 of 15, `share.py` 36 of 36, `apart.py` 11 of 11, `unlocks.py` with 30.
App suite on `002902d32`: 1,236 of 1,237; the red one, the heading of the list, is 27.2's own.

With a 26.9 at the other end the upgrade session ran it: its long script 10 of 10, and rounds unlocked together, without a fault; in 102 rounds in all two links at once did not come up. The released Linux, Windows and Android app reserves the other device before it dials and before it lets one in, so it has one at most (by reading); the released Apple app may have two for a moment and closes the older, and for that one the unit test alone speaks. On 27.3 (`8a385fd66`): app suite 1,251 of 1,251. Not run: a piece of a file under way on the link that ends.

## Build 27.4

`94b68af13`, all six; the .deb and .rpm for x64 have the release session's sums. The two architectures differ in the compiled files alone. Brand and notices clean; .deb 15, .rpm 13 checks in clean systems.
Upgrades with `upgrade.py`, a vault made by the older one and opened by 27.4: from 26.46-4448, 26.46-4463 and 27.3, by `apt` and by `rpm`, 8 of 8 each.

Walks, three at a time: `vault.py` 39 on X11, on Wayland and in the AppImage; `share.py` 36; `pair.py` 34; `three.py` 15; `apart.py` 11; `more.py` 46; `decoy.py` 37; `fill.py` 33; `agent.py` 32; `kinds.py` 23;
`first_run.py` 11; `killed.py` 28 of 28 steps; `full.py` 23 of 23; `unlocks.py` 100 unlocks; `browser.py`; `fresh.py` 15; `links_once.py` 20 of 20.

`bot.py` was red in 3 of 7: "Always available" is ten turns of the wheel down a page, a turn is a second on a busy computer, and the check gave it 12 s in all. 27.3 did the same. The page itself moves by the same step at each
turn. `desk.py` takes the turning out of that time now: 6 of 6, 22 each.

Not run: arm64 in a window (it starts), a graphics card, a camera, a real computer.

## Build 27.5

Built from `bcaaa37df`, all six; the .deb and .rpm for x64 have the release session's sums. The candidate `1b85f04e0` is one test file more, nothing that is in a package. Brand and notices clean; .deb 15, .rpm 13.
Upgrades from 27.4, 27.3 and 26.46-4448, by `apt` and by `rpm`, 8 of 8 each. The walks of 27.4 again, each of as many, none red, `bot.py` 22 at once, `links_once.py` 20 of 20. Not run: as at 27.4.

27.5 was not handed out.

## Build 27.6

`60619c3ce`, all six; the .deb and .rpm for x64 have the release session's sums. New: small mends in how devices keep in step. Brand and notices clean; .deb 15, .rpm 13. Upgrades from 27.4, 27.3, 26.46-4463 and
26.46-4448, by `apt` and by `rpm`, 8 of 8 each. The walks of 27.4 again, each of as many, none red, `bot.py` 22 at once, `fresh.py` 15, `links_once.py` 20 of 20. Not run: as at 27.4.

27.6 was handed out on 2 January.

## The package without the crash text, before 27.8

`c0c34788e`, built with `--strip-blame` as `release/linux.sh` does: 16,492,376 bytes, 27.6 had 18,020,336. Installed and walked whole on x64: every part as at 27.6, none red at the end; upgrade from 27.6 by `apt` and
`rpm`, 8 of 8 each. Three lines of `more.py` were red first: the Sort menu says totals now, and a ticked box is gold; the same commit with the text had the same three. With the test mended both have 46 of 46.
Not run: arm64 beyond its start; what the program leaves when it crashes by itself.

## 27.8 and 27.9, hashes that were dropped

27.8 (`4c8d38dcc`): sums as the release session's, the whole walk green, upgrades 80 of 80; handed out to nobody. 27.9's first hash (`2d2a42d96`): sums as theirs, the walk green once `three.py` knew the page that
Add device opens now; the gate stopped that hash, and another follows.

New checks. `front.py`: a browser's code brings the window to the front on X11, from behind another window and from minimised, and a save does not, 8 of 8; without the change 6 of 8. On Wayland it does not come
forward. `trapped.py`: a packaged program with one line that fails on purpose leaves no core file, nothing on an error stream that a journal takes, in a terminal a line and addresses without anything of the vault, and
the vault opens afterwards, 9 of 9. `slowly.py`: the arm64 package under qemu on an x86-64 machine, in a window: unlock, save, lock, unlock, and the x64 program opens the same vault, 10 of 10. No arm64 machine has run it.

## Builds 27.10 and 27.12

x64 only; arm64 is held back until an arm64 machine has run it. 27.10 (`99dccc3f2`): sums as the release session's, upgrades from 27.6, 27.9, 27.4, 27.3, 26.46-4463 and 26.46-4448 by `apt` and by `rpm`, 8 of 8 each;
handed out on 2 January. 27.12 (`6fc5f56c9`): sums as theirs, upgrades from 27.6 and 27.10, 8 of 8 each. On both the whole walk, every part as before, none red at the first run. Not run: a real computer, a graphics
card, a camera, a window on Fedora.

## Build 27.15

`c7461c6aa`, x64: sums as the release session's; upgrades from 27.6, 27.10 and 27.12 by `apt` and by `rpm`, 8 of 8 each; the whole walk, every part as before, none red at the first run. Not run: as at 27.12.

`times.py`, new: after an unlock, a save, a lock and an end, the files have one time, the same whichever name was open. `trapped.py` has a failure beside the window too, in the work that saves a login: 13 of 13.

## Build 27.17, and arm64 on an arm64 machine

`53a1837c1`, x64: sums as the release session's; upgrades from 27.10, 27.15 and 27.6, 8 of 8 each; `times.py` 17 of 17; the whole walk, every part as before, none red at the first run.

arm64: `checks/linux/arm64_runner.sh`, on GitHub's arm64 machine, in one job that hands out no file (`.github/workflows/linux-arm64.yml`, on the branch `vulti-wip/linux-arm64-run` alone): the pinned compiler from
upstream's arm64 release, the .deb of the commit, installed, a vault made and walked in a window drawn by software: `vault.py` 39 of 39, `slowly.py` 7 of 7 (run 53318807863). Its .deb is the one built here on x86-64,
byte for byte: `ec827720d675...`. Until then the two differed in one thing, packed relative relocations, which that machine's clang links by itself; the patch for it is `vulti-wip/linux-arm64-packed`.
Not run on arm64: the .rpm (its files are the .deb's), an upgrade, the other walks, a graphics card, a computer of a person's.

What the core leaves in memory, on GitHub's arm64 machine (run 53325099858), 27.18's tree (`f0027439d`): the core for arm64 made there is the one made here on x86-64, byte for byte (`1a8e6715c699...`);
`checks/wear/residue.sh host`, all 15 parts: nothing left behind in any. The same 15 on x86-64 with main's core: the same. The run itself is red: the 15 copies that leave something on purpose
(`residue_calls_broken.sh`) were not built there, for the machine's folders could be written by a group, which Blood refuses. That is mended in `arm64_runner.sh` and not run again. To do on 27.21's tree: all of it.
