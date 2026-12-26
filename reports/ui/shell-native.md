# What must be a native part of its own, and whether it must be Swift

2026-12-26. **From memory of Apple's documentation, to be checked on the Mac,** except where a file is named. The two test extensions
of `mac/ui-shell/extensions` are written and wait for the Mac. "Run-time class" means a class that Blood makes through `pkg/objc` while the program runs.

**Seen on the Mac since** (`reports/handoff/mac/ui/shell-mac.md`): both test extensions compile without a warning and are listed by macOS; neither has run yet. The
import from Passwords has no Objective-C class. A provider class made in Blood is found by its name.

## Answer

**No part needs Swift, but two need a bundle and a process of their own, and one feature may have no way without Swift.**

| Part | Must be separate | Must be Swift | What can stand in |
|---|---|---|---|
| AutoFill provider | **yes:** an `.appex`, sandboxed, started by the system | no | Objective-C by clang over a Blood library: likely. A run-time class: possible, unproven |
| Safari extension | **yes:** the same, no window | no | the same; the easiest one to try |
| Share extension | **not on the Mac:** the target is for iPhone only (`project.yml`, `VultiShare`) | | nothing to do |
| `vulti-native-host`, `vulti-mcp` | yes: programs in `Contents/MacOS`, started by a browser or an agent | no | **they are Blood already** (`blood/helpers`); `mac/ui-shell/helpers.sh` makes them for the app |
| Open at login | **no:** the app registers itself (`SMAppService.mainApp`); there is no login helper | no | built: `login_item.blood` |
| Import from Passwords | no | **yes, as far as I know:** `ASCredentialImportManager` is offered to Swift only | a small Swift file, or go without. The `extension` probe asks whether an Objective-C class of that name exists |
| Existing Secure Enclave keys | no | **yes, in the documented way** | a small Swift file stays (decision 36), `shell-keys.md` |

## Why the extensions are separate

- The system starts an extension by its `Info.plist` (`NSExtensionPointIdentifier`), in a process of its own, not the app's.
- It must have the sandbox entitlement (both have it: `MacAutoFill.entitlements`, `SafariExtension.entitlements`), and the AutoFill one an entitlement that only a provisioning profile gives.
- The class named by `NSExtensionPrincipalClass` is looked up **by name** in that process. For AutoFill it must be under `ASCredentialProviderViewController`; for Safari any object that answers `beginRequestWithExtensionContext:`.

## Can the class be made without Swift?

Both interfaces are Objective-C: the Swift overrides ordinary methods (`prepareCredentialListForServiceIdentifiers:` and so on) and
answers through `extensionContext`. The name in `Info.plist` would lose its Swift module prefix.

**1. A class written in Objective-C, compiled by clang.** The class is in the program's image, so the lookup finds it as it finds any
other. Each method is one call into Blood. This is the ordinary way, and what I would do first. Blood packages take `.m` files
(`c_sources`), as `ui` itself does.

Written as tests: `Safari.m` (43 lines) and `AutoFill.m` (70), over `blood/ui_ext`. The Safari one relays a message to a socket. The AutoFill
one opens no vault: it offers a made-up login, on `localhost` pages only. The real one overrides seven of Apple's methods; this has four.

**2. A run-time class.** The class exists only after Blood has run. An extension's program normally starts in Apple's `NSExtensionMain`,
before any of ours. So the program needs its own `main`: make the class, then call `NSExtensionMain`. I know of nobody who does this.
The `extension` probe asks the three things that can be asked without a signed extension: is that function there, can such a class be
made under Apple's, is it found by name. **Three yeses do not prove that macOS loads it.** It saves 40 lines of Objective-C and
risks a feature that fails without saying why, so I would not choose it.

## What an extension without Swift still has to solve

| | |
|---|---|
| **Drawing** | the AutoFill window shows a list and buttons (`MacAutoFill/`, 608 lines). Whether Blood's `ui` runs in an extension is not known: it opens its own window and runs its own loop. AppKit controls through `pkg/objc` are the likely way |
| **A trap** | in a Blood library called from Objective-C the call returns 0 with a trap code; the extension must then cancel the request, never answer. In a program that is all Blood the process ends, and the system shows a failed fill |
| **Shared data** | app group folder and shared keychain group: a profile. The quick key as well, so `shell-keys.md` decides this too |
| **Roots** | the sandbox may hide the certificate service (`first-build-attempt-3.md`, row 3); only matters if the extension uses the network |
| **Memory limit** | extensions get less memory than apps. I know no figure for the Mac |

## To check on the Mac, in this order

1. `ui-shell-probe extension`: no signing, no person.
2. The Safari extension with an Objective-C class: needs the app group (it worked without a profile) and a person to switch it on in Safari.
3. AutoFill: needs the profile, then a person in System Settings.

Steps and what must be seen: `reports/handoff/mac/ui/shell.md`, section 5.
