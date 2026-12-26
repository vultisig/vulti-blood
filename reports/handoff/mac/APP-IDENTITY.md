# The experiment app's identity (owner, 2026-12-26)

Owner, on the Mac: "make sure you don't overwrite our existing app, can you
use a different bundle id and app name (Vulti Blood)".

Every build of the first Mac build that can be launched or installed:

| | The real app | The experiment |
|---|---|---|
| Name (product, bundle, window, menu) | Vulti | **Vulti Blood** (`Vulti Blood.app`) |
| Bundle identifier | `org.vulti.app` | `org.vulti.blood` (extensions and helpers: `org.vulti.blood.<name>`) |
| App group and keychain access group | `…org.vulti.shared` | `…org.vulti.blood.shared` |
| Application Support folder | `Vulti` | `Vulti Blood` |
| Keychain service names, browser native-host name, MCP helper socket, URL schemes, Bonjour instance prefix if it carries the app's name | the real ones | their own, so the two never answer for each other |

- Built into a scratch derived-data folder; never copied to /Applications,
  never over an existing `Vulti.app`.
- These are build settings and constants of the private branch
  `vulti-wip/first-mac-build` only. No wire or storage format changes: a
  test vault made by one opens in the other if the folder is copied.
- Test vaults only, as before. The differing identity is what makes a launch
  allowed at all (rules: a build that could open the real vault is never
  launched).
- `xcodebuild` registers every app it builds with Launch Services. After a
  build: `lsregister -u <path to the built .app>` for anything not meant to
  be opened, and never leave a build registered under `org.vulti.app`.
- The baseline size build (`baseline-sizes.md`) kept the real identity on
  purpose (it measures the app as shipped); it was never launched and its
  registration was removed. The baseline timing build uses its own identity
  (`baseline-times.md`).

## Places the app reaches that must be moved before any launch

From the feature read (`baseline-features.md`), at 3f6bfc16 the Mac app
reads or writes these, all of which are the owner's real data on this Mac:

- `~/Library/Application Support/Vulti`
- the fixed path `/Users/Shared/Vulti`
- the keychain and app groups (`org.vulti.shared`)
- the browsers' native-messaging folders (the app writes its host manifest
  there)

A launchable build has each of these pointed at its own place (or the
feature switched off) and that shown from the sources before the first
launch.

## Bonjour: kept apart (owner, 2026-12-26)

Owner: "for now, keep separate, we will deploy vulti blood as a second app
to all devices while we test".

- Vulti Blood advertises and browses `_vultiblood._tcp`; the released apps
  keep `_vulti._tcp`. The two never find or pair with each other.
- Done on `vulti-wip/first-mac-build` at `8e47a4c4`, in the functional
  constants of all three code bases (Apple `Wire.swift`, both Info.plists
  and `project.yml`; Android's three Nsd files; desktop `Mdns.kt`), since
  Vulti Blood is to go to every device as a second app. Comments and the
  protocol document still say `_vulti._tcp`.
- So every platform's Vulti Blood needs its own identity the same way
  (Android application id, desktop app name and data folder, the phone and
  watch bundle ids): only the Mac's is done so far.
- "For now": merging the two back is the owner's later decision.

## Signing (owner, 2026-12-26, with decision 31)

Owner, asked which team may register the Vulti Blood identifiers, app
group and profiles: "my personal account".

- Vulti Blood is signed with the owner's personal team, `243DQ8379V`
  (certificate hash `10DFB993…`), not the company team the real app uses
  (`5BP27CHH4Y`). So its app group and keychain group carry another team
  prefix than the real app's as well as another name.
- Automatic signing registers `org.vulti.blood`, its extensions' ids, the
  app group and development profiles on that account. Nothing is
  registered on the company team.
