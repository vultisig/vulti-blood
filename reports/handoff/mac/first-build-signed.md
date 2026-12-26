# The first signed Vulti Blood: it launches and uses the Secure Enclave, but no vault was finished

2026-12-26, macOS 26.6, Xcode 27.2. App branch `vulti-wip/first-mac-build-signed` at `dc295310` (local, not pushed). Release, arm64, `VULTI_RUST=YES`, unmodified Blood core and tailcat.

- **Signed with the personal team `243DQ8379V`, but without a provisioning profile.** No Apple account is signed in to Xcode on this Mac ("No Accounts: Add a new account in Accounts settings"), so Xcode could not make profiles. **Nothing was registered with Apple.**
- **So two things are missing from this build:** the AutoFill extension, and the shared keychain group. Both need a profile. The app's keys are in the login keychain instead, under its own service names.
- **It launches and is red.** Its identity key is a Secure Enclave key and came back unchanged after a rebuild and three relaunches. One Touch ID check passed.
- **No vault exists yet.** Setup of a one-device test vault got as far as saving the second key. A vault is saved only after both keys are checked, so nothing was kept.
- **Why it stopped:** the owner's screen was on a full-screen app, where the save panel could not be pressed. I restarted with a two-device setup, and the app control was then stopped by the user ("user interrupt"). I took that as a stop and did not drive the window again.
- **No trap and no wrong result** in what ran. The pre-launch check found nothing of the real app.

## Red

| Colour | Before, light / dark | Now, light / dark |
|---|---|---|
| Primary (buttons, links, logo) | `7D581D` / `E9C088` | `B3122A` / `FF4A55` |
| Text on it | `FFF8F2` / `563B0F` | `FFF7F7` / `26000A` |
| Primary container | `FFCC85` / `6A4D20` | `FFB3B3` / `7A1020` |
| Background | `FFF8F4` / `120D08` | `FEF5F6` / `120809` |
| **Error** | `A73B21` / `F97758` (a brick red) | `8B1D8F` / `F0A0F5` (**magenta**) |
| **"decoy" label** | `B3404A` / `FF8A95` (a muted red) | `4A5F8C` / `A8BCE8` (**slate blue**) |
| Warning (amber), shared (green) | | unchanged |
| Icon, top to bottom; shield; keyhole | `F0C180` to `7D581D`; `FFF8F2`; `563B0F` | `FF5A5F` to `8E0A1E`; `FFF7F7`; `4A0510` |

- Errors were red already, so they had to move. Other neutral colours were turned from amber to rose at the same lightness.
- Contrast is 5.5 or more for the pairs worked out: primary, error and decoy on the background, and text on primary.
- **Done on every platform:** icons and colours for Mac, iPhone, Watch, Android, Android watch, Windows, Linux and the browser extension. Only the Mac was built and looked at.
- **Left gold:** `site/` and `docs/store/`, which are the released apps' pages. Variable names still say "gold".
- Commits: `8a19f678`, `dc295310`.

## Before the first launch: what the built app has

Read from the Info.plists, `codesign`, `strings`, and the machine code for text too short for `strings`. Done again after the rebuild.

| Thing | In the built app |
|---|---|
| Bundle ids | `org.vulti.blood`, `.safari`, `.native-host`, `.mcp` |
| Team | `243DQ8379V` on all four programs; `5BP27CHH4Y` nowhere |
| Entitlements | app: camera, app group. Safari extension: sandbox, app group. Helpers: none |
| App group | `243DQ8379V.org.vulti.blood.shared` |
| Keychain access group | not entitled. `Info.plist` names `243DQ8379V.org.vulti.blood.shared` |
| Provisioning profile | none |
| Keychain services | `org.vulti.blood`, `org.vulti.blood.shared` |
| `org.vulti.app`, `org.vulti.mac`, `org.vulti.shared` | not found |
| Folders | `Vulti Blood`, `/Users/Shared/Vulti Blood` |
| Browser manifest path, login item (`SMAppService`) | not found |
| Bonjour | `_vultiblood._tcp` |
| Ports | 47833. 47823 and 47824 are still in the code, for use inside a tailcat tunnel (attempt 3). Not seen listening, but there was no vault, so 47833 was not either |

The folder name `Vulti` is too short and too common to rule out by text. The folders below show it was not used.

## What it wrote

**Keychain:** four generic passwords in the login keychain (80 items before, 84 after). Attributes only were read.

| Service | Account |
|---|---|
| `org.vulti.blood` | `identity.enclave`, `identity.pq`, `tailcat.identity` |
| `org.vulti.blood.shared` | `quickkey.enclave` |

They have no access group. Both `.enclave` items are handles to Secure Enclave keys.

**Files and registrations:**
- `~/Library/Application Support/Vulti Blood`: three sockets and two copies of the browser extension
- `/Users/Shared/Vulti Blood`
- `~/Library/Group Containers/243DQ8379V.org.vulti.blood.shared`
- `~/Library/Containers/org.vulti.blood.safari`
- `~/Library/Preferences/org.vulti.blood.plist`, and `org.vulti.blood` in `~/Library/Caches` and `~/Library/HTTPStorages`. These three were there before, from the probes
- Launch Services: the app and its Safari extension. The extension is not marked as chosen
- Native-messaging folders: unchanged. Login items: not listed (the tool may ask for a password); the app has no code to add one

**Network:** each of the four launches started tailcat, though there is no vault ("server started" in all four logs), and the first held a connection to a public relay.

**The real app's folders:** unchanged, but for one. `/Users/Shared/Vulti/people/501.json` was rewritten at 20:38:30. **Not by Vulti Blood as far as I can tell:** it had been running since 20:33, and it does not name that path. In the same second a build called `com.vulti.r9mac`, from another session, first made its cache folder. **Worth telling that session: it seems to write to the real shared folder.** The real app (pid 44422) ran throughout.

## Rows of `baseline-features.md`

| Row | Result | What was done |
|---|---|---|
| 2 | works in part | the three choices show; one device picked |
| 3 | works | named twice, with the warning |
| 4 | in part | passphrase, code made and saved by the real save panel, picture key made. Not saved to a file, not checked |
| 12 | works | no "Software key" mark with Enclave keys |
| 125, 126 | works | QR with passphrase; a gallery picture |
| 175 | in part | agent on by its setting, not the switch: own socket; `ssh-add -l` says no identities; adding a key is refused |
| 193 | works | an unsigned script is cut off at both sockets, the app logs "peer fails its code check"; the bundled helpers get answers |
| 198 | in part | the bundled `vulti-mcp` lists 20 tools; without access `vulti_list_logins` is refused |
| 215 | in part | one help topic shows |

- **Touch ID:** the check for "Add vault" returned success after 4 seconds, so somebody at the Mac approved it.
- **Native host:** answers "No vault" when run by hand. That is correct.
- **Not reached, all need a vault:** Get, unlock and lock with the device key, 161, 177 to 180 (SSH keys and signing), 199 to 205 (agent access), and the browser rows.
- **SSH signing was not tested.** My one try signed with the test key's own file, not through the agent, so it says nothing.
- 176: the menu bar item was not looked at.

## Needs the owner

1. **Sign in to Xcode.** Xcode > Settings > Accounts > + > Apple Account, the one with the personal team "JP Thor". Then run `build.sh 4` (below). It registers `org.vulti.blood`, `org.vulti.blood.autofill`, the app group and profiles on that team. Check the new build as above before launching it.
2. **Finish a test vault.** Open the app (path below) > Add vault > the first choice (one device) > a test name > Touch ID > a passphrase > Save to Files > Next > pick a picture > Save to Files > Check both, choosing the two saved files. Or leave the Mac on a normal desktop, not a full-screen app, and allow an agent to do it; Touch ID is still the owner's.
3. **Touch ID:** lock, type a saved site, Get, touch.
4. **Camera:** Scan > allow the camera > hold up the code of another test device.
5. **SSH:** in the vault, + > Secret key > SSH key > New key on this Mac; Settings > SSH agent on. Then sign with `ssh-keygen -Y sign` through `ssh-agent.sock` and touch. Leave `~/.ssh` alone.
6. **AutoFill,** only after 1: System Settings > General > AutoFill & Passwords > Vulti Blood on. Turn it off afterwards.
7. **Safari:** Settings > Extensions > Vulti Blood on, then fill a test page.
8. **Chrome and others:** not possible yet. The bundled extension has the real one's id, so **do not load it**. It needs its own `key` in `manifest.json`, that id in `BrowserService.swift`, and a manifest `com.vulti.blood.host.json` in the browser's folder, which the owner must allow.

## Where it is, and how to remove it

`/private/tmp/claude-501/s/599319929471/scratchpad/mac3/signed/dd/Build/Products/Release/Vulti Blood.app`

It is quit, and still registered with Launch Services, so it can be opened. **The folder is temporary and may be cleared on restart.**

| Left | Remove with |
|---|---|
| Keychain items | Keychain Access > login > search `org.vulti.blood` > delete the four |
| Folders and settings | delete the paths under "Files and registrations"; `defaults delete org.vulti.blood` |
| Registration | `lsregister -u "<the app>"`, then delete it |
| Scratch: `signed/keys/Emergency code.png` (a vault that was never saved), `signed/testkey` (SSH test key), `signed/partner/` | delete |

The SSH agent setting was put back to off.

## Commands

In `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/signed/`:

```sh
build.sh 1            # automatic signing, -allowProvisioningUpdates: exit 65, "No Accounts" (build-1.log)
build-unsigned.sh 3   # the build used: CODE_SIGNING_ALLOWED=NO AppIdentifierPrefix=243DQ8379V.
sign.sh               # takes the AutoFill extension out, signs the rest with certificate 10DFB993, hardened runtime
inl.py PROGRAM        # short texts and ports in the machine code
snap.sh NAME          # keychain attributes, folders, registrations; compare two
mcp.py APP TOOL...    # a small MCP client on the bundled helper
```

`apple/Local.xcconfig` (ignored by git) names the personal team. No certificate was made or revoked. The app was started four times.

## Not done

- A build with profiles; AutoFill; the shared keychain group.
- Everything past key-making in setup, and every row that needs a vault.
- `partner.sh` (attempt 3's probe as a second device) is ready but was never run.

## Added 2026-12-26, about 20:45 to 20:55: the first vault in the signed app

Driven by the lead through the screen tools, with the owner at the Mac for
what those tools refuse (password fields, Touch ID). Signed build as above
(`org.vulti.blood`, team 243DQ8379V, Blood core, Blood tailcat, red).

| Step | Who | Result |
|---|---|---|
| Add vault > one device | lead | the form shows |
| Vault name, twice; Create vault; Touch ID | owner | vault made, "Your QR code" shows |
| QR code > Save to Files | lead | `Blood test vault one code.png`, 33 KB |
| Next > picture key, "Coast picture 2" | lead | "Hiding the key in your picture", then the picture; under 6 s |
| Picture > Save to Files | lead | `Blood test vault one picture.png`, 5.1 MB |
| Check both > QR code from the file | lead | read; asks for its passphrase |
| Passphrase > Check | owner | passes |
| Check both > picture key from the file | lead | passes |
| Add a second device | lead | "Not now" |
| The vault | - | open, empty, "Opened with your key" |
| Add a login (`test.com`) | owner | in Recent and under T; Password health 1 |
| Open the login | lead | username, hidden password, "Weak", use chart, "Added 26 Dec 2026" |
| Lock | lead | the lock screen |
| Lock screen: site `test.com` > Get > Touch ID | lead, owner's touch | the owner: "worked"; the field clears, still locked |

No trap, no wrong result. Rows of `baseline-features.md` this covers with
the keychain, the Secure Enclave and Touch ID for real: making a
one-device vault, both keys saved and checked, a login saved and shown,
lock, Get from the lock screen.

Found on the way, for whoever drives the app next:
- The vault name and the passphrase are secure fields: the screen tools
  refuse them, so a person types them.
- "Choose image" and "+" are pop-up menus: they need the app in front.
- The save panel opened in the earlier attempt's `keys` folder and its
  sidebar did not answer in the background; the two files are in
  `…/scratchpad/mac3/signed/keys/` (temporary).
- A probe window of another agent ("Vulti Probe4") lay over the "+" button
  when the app was in front: the probes and a driven app do not mix.

Not yet: unlock by name, edit, a second device, the SSH key and agent, the
camera, AutoFill (needs the Apple account in Xcode), browsers.

## Added 2026-12-26, about 21:00: signed with profiles (FIRST-BUILD.md, update of 17:15 UTC, step 1)

The owner signed in to Xcode. `signed/build.sh 4` (automatic signing,
`-allowProvisioningUpdates`, team 243DQ8379V, Release, arm64,
`VULTI_RUST=YES`): BUILD SUCCEEDED. Worktree `first-mac-build-signed` at
`a5b0fe9a` (red, iOS floor 17.4), Blood core and Blood tailcat as before.

**Registered with Apple, on the owner's personal team only** (from the
build log and the built app; the developer site was not opened):

| What | Value |
|---|---|
| App id | `243DQ8379V.org.vulti.blood`, profile "Mac Team Provisioning Profile: org.vulti.blood" |
| App id | `243DQ8379V.org.vulti.blood.autofill`, profile "Mac Team Provisioning Profile: org.vulti.blood.autofill" |
| App group | `243DQ8379V.org.vulti.blood.shared` (app, AutoFill and Safari extensions) |
| Keychain access group | `243DQ8379V.org.vulti.blood.shared` (app and AutoFill extension) |
| Capability | AutoFill credential provider (app and AutoFill extension) |
| Not registered | `org.vulti.blood.safari` has no profile: its entitlements are the sandbox and the app group only |

Nothing on the company team `5BP27CHH4Y`.

**Before the launch, in the built app:** bundle ids `org.vulti.blood`,
`.autofill`, `.safari`; team 243DQ8379V; Bonjour `_vultiblood._tcp`; the
five Mach-O files hold none of `org.vulti.app`, `org.vulti.mac`,
`org.vulti.shared`, `5BP27CHH4Y`, `_vulti._tcp`, `/Users/Shared/Vulti`,
`Application Support/Vulti`; no plist or json names them.

**Launched:** opens on the lock screen (Get, +, Unlock, Scan). Whether the
test vault made with the profile-less build still opens under this
signature is not shown yet: its key items were written without the shared
group. Next: unlock by name (the owner types the name).

## Added 2026-12-26, about 21:12: the profile build opens the vault made by the profile-less build

| Step | Who | Result |
|---|---|---|
| Lock screen > Unlock > Choose your key > Files > `Blood test vault one picture.png` | lead | the vault opens, "Opened with your key", `test.com` in the list. Under 6 s. No name was asked for: on this screen Unlock is by picture key, with "Lost your key? Use your code" below |
| Open `test.com` > Edit > a line in Notes > Save | lead | the login shows a Notes section with the line |

So the keys the profile-less build wrote are read by the build with the
profile and the shared group. No trap, no wrong result.

Not done yet: AutoFill fill in Safari and in one app (the owner switches it
on in System Settings), a second device (`partner.sh` is not in the repo:
`find` gives nothing by that name), SSH key and agent, camera, browsers.
