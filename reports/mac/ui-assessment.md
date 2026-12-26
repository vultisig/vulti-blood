# A Mac app whose screens are written in Blood: how realistic?

2026-12-26. vultisig/vulti `3f6bfc16`, upstream Blood 0.0.23 (tag `v0.0.23`, f3fc22cb), one Linux x86-64 machine. **There is no Mac: nothing here was seen on a
screen.** An assessment for an experiment: nothing ships, no cryptographer has reviewed the ports. Nobody was contacted, nothing was posted.

## Answer

- **Possible, but not worth it now. Keep the Swift screens over the Blood core,** and move the decisions behind the screens into Blood where that also serves another platform.
- **The bridge is real.** An AppKit screen written in Blood alone (`mac/ui-probes/password-row`) type-checks and compiles to arm64 macOS objects here. All that is left open is
  Apple's own functions and classes. It has not been linked or run.
- **Blood screens would remove almost no Swift.** The iPhone app uses the same screen files (18,483 lines), and the Mac's AutoFill extension compiles all of `Shared/Core` (28,661
  lines). Both stay. About 14,000 lines of code would exist twice.
- **They would be less safe in one way that matters.** In a program that is all Blood, a trap in a button's callback ends the whole app at once, with no clean-up: a password copied a moment ago stays on
  the clipboard. In a Swift app over a Blood library the call fails and the app goes on. Both were run on Linux.
- **What would change this:** one set of screens for Mac, Windows and Linux, drawn by Blood's `ui`. For the Mac alone there is no gain.

## 1. What this repository already has

"UI scouts" are the packages under `blood/ui_scout`. They and the prototype ran on one Mac on 2026-12-24 with Blood 0.0.22 (macOS 26.6, Apple M5 Max). The "then" column is from the reports in `reports/phase-5/`.

| Package | What it does | Lines | Then, on the Mac | Now, 0.0.23 on Linux (run by me) |
|---|---|---|---|---|
| `ui_scout/ui_probe` | six small programs over Blood's own toolkit `ui`: button, fields, 5,000 rows, menus, windows, clipboard | 268 Blood, 83 tests | five ran in real windows; the clipboard one was only compiled | checks; 4 of 4 windowless tests pass |
| `ui_scout/native_in_blood` | real AppKit controls inside a window that Blood draws: secure field, menu bar, right-click, status item, concealed clipboard | 371 Blood, 275 Objective-C, 33 tests | all five worked, driven by a script | checks; 2 of 2 windowless tests pass |
| `ui_scout/native_shell` | the opposite: AppKit in Swift over two Blood libraries | 156 Swift, and drivers | ran | not run (Swift) |
| `ui_scout/imports`, `rust_core` | Blood modules as packages; the Rust core called from Blood | 20, 29 | ran | not run |
| `ui_proto` | five Vulti screens (unlock, list, detail, generator, health) on the ported modules, synthetic vault | 1,591 Blood, 314 Objective-C, 106 tests | ran | **does not check:** it calls `health.Lists`, which `blood/health` has in no commit of this repository. `list_model` has since been rewritten too (8cb3786f); pinning the modules with `VB_REV=921d90db`, from before that, stops at the same `health.Lists`. Its tests were not run |

- To check them I put copies in a workspace beside upstream's `pkg/ui` and left out their lock files, which pin 0.0.22. The Objective-C was not compiled.
- **Open since then:** no person tried VoiceOver, Japanese input or a real clipboard; about 400 MB of memory while a one-time code ticks, unexplained; 88 lines of `ui`'s main loop are copied.
- `reports/phase-5/slice.md`: the Swift app with a Blood library was built on the Mac and not launched. Its branch was never pushed.
- The prototype's unlock screen asks for a passphrase. **The real app has none:** the Mac is unlocked by another device or by the emergency key.

## 2. What upstream offers

There are two different ways to a Blood UI on the Mac.

| | `pkg/objc`: call AppKit from Blood | `pkg/ui`: Blood draws everything |
|---|---|---|
| What it is | 1,152 lines, 1,321 of tests: retained and borrowed objects, classes made at run time, blocks, weak references, main-thread proof, caught exceptions | a full toolkit; its Mac side is 14,593 lines of Objective-C, without tests, and 1,861 more in `ui.desktop` |
| What it is not | **no AppKit in it.** Every class and message has to be declared by hand. No layout, no binding, no SwiftUI | not native controls; a window of its own, which I found no way to put inside a SwiftUI one |
| Used upstream by | one small package (`ui/inbox/darwin`). `ui` itself uses Objective-C files, not this | upstream's own programs |
| Changes 0.0.22 to 0.0.23 | 2 commits | 108 commits, few for the Mac |
| Documentation | a README with one example, three paragraphs in `docs/guide/ffi.md` | README and guide, good |

**Checked here:**

- `pkg/objc` type-checks, and its 20 tests pass. **8 of the 20 test nothing on Linux:** they assert only that this is not a Mac. Three more skip their Mac part.
- It cannot be built alone for the Mac: it exports nothing. Built into a program it compiles: `mac/ui-probes/build.sh` gives 35 arm64 Mach-O objects. The rectangles are passed as Apple's ABI wants (read in the IR).
- **Not linked:** 82 symbols, all Apple's: 8 AppKit and Foundation classes, the Objective-C runtime, one Carbon function, libc. **Not judged:** whether each message exists, has the types I
  wrote and does what I expect. The compiler cannot know; a wrong one shows only when it runs.
- 0.0.23 waits with the public `os_sync_wait_on_address` in place of `__ulock_wait`, so the App Store worry in `slice.md` is gone.

**The gaps in `ui` on the Mac** (`reports/fork/ui-gaps.md`), read again:

| Gap | 0.0.23 | dev, c4cffe79 |
|---|---|---|
| Secure field | no | no |
| Right-click reaches the app | no | **yes** (5e1ab940) |
| Menu items of the app's own, status item | no | no |
| System light or dark, reduced motion | no | no |
| File drop | no; a comment says it is there | the same |
| Screen reader roles | 12; a heading is read as plain text; no link, tab, menu, slider or secure field | the same |

**Other people's programs** (read, not run; what they claim is theirs):

| Project | What it shows |
|---|---|
| `ngutman/diskpulse` | a released Mac app, 19,537 lines of Swift and 2,671 of Blood. **SwiftUI on top, Blood below, by JSON through a C interface.** The nearest to us, and it chose option (a) |
| `tuancookiez-hub/bone-native` | iPhone and Android apps with **no Swift at all**: Blood sends Objective-C messages to UIKit. It uses its own 415-line list of messages, not `pkg/objc`. The framework without Android and tests is 7,249 lines of code. Run on one real iPhone, with one app. No Mac |
| `erkamyaman/blood-native` | Blood over React Native's renderer; has a secure field. Phones only. Its README says not to build on it anything that has to be safe |

None is a Mac app with Blood screens. I found no precedent for one.

## 3. The Mac app, screen by screen

**What there is.** Lines are whole files; "code" leaves out blanks, comments and iPhone-only parts.

| Part | Files | Lines | Code |
|---|---:|---:|---:|
| Screens, `Shared/UI`, without the models | 19 | 13,124 | 10,071 |
| Screen models, `Shared/UI/*Model.swift` | 5 | 5,359 | 3,907 |
| Mac only, `Mac/` | 6 | 1,106 | 847 |
| Services and logic, `Shared/Core` | 69 | 28,661 | 20,239 |
| AutoFill extension, `MacAutoFill/` | 1 | 608 | 506 |
| Safari extension; native-messaging host, MCP helper and their shared relay | 4 | 657 | 481 |

It is SwiftUI throughout: 158 views, 33 top-level states. AppKit itself is in 11 of the app's files. Only two views wrap an AppKit one: the note editor and the camera.

**System services** (files of the app that name them, and the length of those files):

| Service | Files | Lines | From Blood |
|---|---:|---:|---|
| Keychain, with a group shared with AutoFill | 6 import Security | 3,713 | C interface: with work |
| Secure Enclave and Touch ID | 3 | 1,116 | **stays Swift:** the keys are CryptoKit objects saved in CryptoKit's own form. I know of no documented way to open them otherwise. A new form would lose users' keys |
| Passkey list for the system, credential exchange | 3 | 2,874 | the exchange (macOS 26) stays Swift: its class is made for Swift's `async` |
| Network.framework, Bonjour | 7 | 9,557 | C interface exists; `blood/net` is a session of its own |
| tailcat, iroh | 2 | 1,561 | C libraries already |
| Menu bar item, menus, windows | 1 | 223 | AppKit: with work |
| Notifications | 1 | 121 | with work |
| Pasteboard, concealed, cleared after 60 seconds | 1 | 62 | with work |
| Camera and text or code reading | 3 | 1,055 | with work: delegates, threads |
| File panels; drop; preview | 7; 4; 2 | 7,871; 6,531; 2,590 | panels easy, the rest with work |
| Accessibility | 12, 97 uses | 11,470 | native controls bring it; every label again by hand |
| Localisation: 11 languages, 1,665 entries each | 53, 1,572 literal uses | 32,973 | JSON files and one lookup: can be reused |
| Login item | 1 | 88 | with work |

**Entitlements:** the app itself is *not* sandboxed: hardened runtime, camera, app group, keychain group, AutoFill provider. The two extensions are sandboxed. These belong to the
signature and not to the language, but Blood makes no app bundle: Xcode stays.

**The screens.** *Now*: standard controls the bridge can already reach. *Work*: possible, with more bridge than exists. *Swift*: should stay. "Now" means it should compile as the probe does; **none has run**.

| Screens | Code | Verdict | Why |
|---|---:|---|---|
| Loading, working, finished, failed, approvals, a QR code to scan | 322, with the routing | now | text, a spinner, buttons |
| Setup, vault name, join steps | 231 | work | the vault name is a secret: secure fields, see section 4 |
| Locked home, Get | 448 | work | animated layout, menu, drop target; the fingerprint call stays Swift |
| Found logins, codes, cards, files | 623 | work | shows secrets; ticking code; system preview |
| Vault list, site page | 778 | work | sections, search, right-click menu, keyboard, 5,000 rows: `NSTableView` with a data source class |
| Folders and files | 371 | work | drag, drop, panels, preview |
| Login detail, history, usage | 325 | work | many rows and copy buttons; small custom drawings |
| **Login form, generator** | 352 | **now, but for the code scan** | the probe is its password row |
| Card, ID, Wi-Fi and note forms | 467 | work | photo picker, text recognition |
| Item detail | 220 | work | photos, QR image |
| Pending saves, inbox | 313 | now | lists |
| Settings, backup, activity, extension steps | 595 | now, but long | switches, pickers, panels |
| Sharing | 241 | now | lists and switches |
| Asks: agent, SSH, code, member, login | 352 | work | sheets that must come up at any time, and fail closed |
| Password health | 326 | now | the logic is in Blood already |
| Emergency key and picture | 776 | work | file and photo pickers, printing-size pictures, passphrase |
| Import | 246 | work; credential exchange Swift | |
| Help | 310 | now | text and drawings |
| Camera scan, gallery | 224 | work; I would leave it Swift | capture runs on its own thread |
| **Note editor** | 965 | **Swift** | a text engine subclass with hidden marks, boxes and pictures. Possible in principle; the worst place to start |
| **AutoFill extension** | 506 | **Swift** | the system loads it by class name into its own sandboxed process; a class that Blood makes at run time would have to exist before. Unproven, and its base class is async and secret-bearing |
| **Safari extension, helpers** | 481 | **Swift** | the same; no screens |

The rest of the code is shared look, help text and helpers. The states and lines were counted by script; the verdicts are my reading.

## 4. Security

**What crosses.** Vault names, the emergency key's passphrase, passwords, card and Wi-Fi fields, 2FA setup keys, notes, codes.

| Place | Swift today | Blood through AppKit | Blood-drawn `ui` |
|---|---|---|---|
| Typed secret | SwiftUI's secure field into a `String`; not wipeable | `NSSecureTextField`; Blood's own copy can be wiped, AppKit's `NSString` cannot for certain | no secure field, so no secure keyboard input. The shim's native field worked on the Mac |
| Shown secret | plain text field, in the accessibility tree | the same | also copied into `ui`'s text and accessibility buffers, not wipeable |
| Generated password | shown at once | `Password` is wiped after it is handed over; the `NSString` stays until AppKit frees it, not zeroed | as above |
| Clipboard | concealed, this Mac only, cleared after 60 seconds and at quit | the same calls | `ui` can write only the ordinary clipboard |

- **Gain: small.** Blood keeps its own copy in a type that must be wiped. The copies in AppKit, the window server and the pasteboard are the same for every language. In
  `native-in-blood.md` a typed text was gone from the program's memory after the shim overwrote the field's storage: one test, one version of macOS.
- **Loss: the type system stops at the bridge.** Messages are declared by hand and unchecked. An object where `nil` was not expected is a trap, where Swift and Objective-C go on.

**What a trap does** (`mac/ui-probes/trap/run.sh`, run on Linux; a C loop stands for AppKit's):

| | A trap in the second callback |
|---|---|
| **Program all in Blood** | the process ends, exit code 101. The callback's `defer` does not run, nor does anything after it |
| **Library, the host's own loop** (Swift shell) | the call returns 0 with trap code 2; its `defer` does not run; the next call works |
| **Library, the loop started inside Blood** | the loop goes on, and the code read at the end is **0: the trap is not seen** |

What that means for option (b): the 60-second clearing of the clipboard, the clearing at quit and the closing of the browser, agent and SSH sockets are all in the process that is gone.
**A copied password would stay on the clipboard.** (The app's code read; not tried. A crash of the Swift app does the same today; the difference is that
in (b) every fault of the logic is such a crash.) A small Swift process that watches over it would be needed. In a library, what the trapped call held stays in
memory unwiped (`interface-design.md`), so the app must treat a trap as a lock.

## 5. The three options

| | (a) Swift screens, Blood core | (b) Blood screens by the bridge | (c) Swift screens, Blood models |
|---|---|---|---|
| New code for the screens | none | about 10,900 lines of screens and Mac parts, 3,900 of models | up to 3,900 lines of models, moved a piece at a time |
| New framework | none | layout, lists, sheets, updates: bone-native needed 7,249 lines for fewer controls, on the phone | none |
| New calls to the core | some 8,400 lines of exports, 2,500 of missing logic (`first-pass.md`'s plan) | the logic, not most exports; but calls the other way, into the Swift services | as (a), and a few larger calls in place of many small ones |
| Swift that can go | none of the screens | `Mac/` in part. **`Shared` stays for iPhone and AutoFill** | the models, only once the iPhone uses the same |
| Accessibility, input methods | as today | native controls: good, by hand | as today |
| A trap | the call fails | the app is gone | the call fails |
| Macs | arm64 only; an Intel Mac keeps the Rust | arm64 only: a second app for Intel | as (a) |
| Main risk | the C boundary | two apps to keep in step; unchecked messages; a language before 1.0 | state in two places |

The numbers for (b) assume Blood is as long as Swift. The prototype found that about right for screens that are complete. I give no time.

**A form of (b) drawn by `ui`** needs no hand-made framework. It needs a secure field, menus, light and dark and drop, each in Objective-C of ours, and it is the only one that could also serve Windows and Linux.

**A caution on (c).** The first slice added 307 lines of adapters and 77 at call sites, beside 2,157 generated, to set 128 lines of Swift aside. It pays only where the Kotlin copy goes too.

**Recommendation:** (a) now. (c) for decisions that Android and the desktop repeat: the list, import, health, sites. Not (b) for the Mac. If the owner wants evidence on (b), it costs one screen, below, and no more should be
written before a person has used that one with VoiceOver.

### The first screen to try: the password row of the login form

It is written: a secure field, Generate (`blood/genpass`, unchanged), the strength line, Copy. 214 lines of code against some 30 in SwiftUI, because it carries its own bridge and self-check; it has no reveal button and no
options. It opens no vault and no keychain, uses made-up data, and copies only to a pasteboard of its own.

**Needs a Mac:** Apple silicon, macOS 15, Xcode's command line tools. The download is upstream's 0.0.23, as decision 20 allows.

```sh
# 1. Blood 0.0.23, beside any other version
mkdir -p ~/blood-0.0.23 && cd ~/blood-0.0.23
curl -fsSLO https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-macos-arm64.tar.gz
echo "f211878a859e2c230a952092a10b07979783afc18d68ab321f4ea927c3e34355  blood-0.0.23-macos-arm64.tar.gz" | shasum -a 256 -c && tar -xzf blood-0.0.23-macos-arm64.tar.gz
export PATH="$PWD:$PATH"
git clone --branch v0.0.23 --depth 1 https://github.com/anomalyco/blood src

# 2. The screen, in a clone of vulti-blood. `check` works the screen itself and quits
cd <vulti-blood>
BLOOD_SRC=~/blood-0.0.23/src mac/ui-probes/build.sh
target/ui-probes/password-row check

# 3. By hand: type, Tab, Generate, Copy, then the same with VoiceOver (Cmd+F5) and a Japanese keyboard
target/ui-probes/password-row
footprint password-row        # from another terminal, while it is open

# 4. What a trap does there: the same three answers as on Linux?
mac/ui-probes/trap/run.sh
```

`check` should print: focus true and secure input on true (the window must be in front); the same length twice, for the field and the pasteboard; false after clearing; 17. It prints no password. Then judge three
things: are the controls read in order, does secure input go off when the field is left, and how much of the 214 lines would the next screen need again.

## Run, read, not done

- **Run on Linux:** the checks and tests of section 1; `pkg/objc`'s check and tests; the probe's check and its compilation for macOS; the trap probe; the counts of section 3, by script.
- **Read only:** the Swift app, upstream's Mac code, its dev branch, the three other projects, the earlier reports. What Apple's classes offer is from memory: there is no SDK here.
- **Not done:** any link or run for macOS; any Swift or Objective-C compiled; a memory search of the probe; anything with VoiceOver. `ui`'s own test suite was not run.
- **Downloaded:** upstream's official Linux archive of 0.0.23 (`22bc7b4896607dfc...`, checked against upstream's list) with that list; read-only clones of upstream, of vultisig/vulti and of the three projects named.
