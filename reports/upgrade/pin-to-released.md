# From the pin to the released apps

What a user's device, or another device, can see that differs between the port's pin `3f6bfc16` and the released 26.7, 26.8 and 26.9 (decision 67: the bar is the released apps).

**How it was read.** The pin is not older than 26.9, it is on another line: both leave `0b8304aa` (26.6 is before it). So `git diff 3f6bfc16 v26.9` mixes two things, and they are kept apart here: what the **releases** added (`git diff 0b8304aa <tag>`), and what the **pin's line** added (`git diff 0b8304aa 3f6bfc16`). Read: all of `docs/APP-PROTOCOL.md`, `docs/SPEC.md` and `docs/APP-UI.md` of both, all of `crates/*/src` of the releases, and the stores and sessions of the Swift and Kotlin apps where these name a file or a message. Not read line by line: the rest of the screens' code, and the pin line's code beyond its documents and commit titles. "Run" says that checks/upgrade ran it against the released Kotlin code; the others are read, not run.

| Tag | Commit | Core (first 16 of the file's SHA-256) |
|---|---|---|
| v26.6 | 1a9a3b2f | 3a9e412313a5caf1 |
| v26.7 | a14c2ca0 | the same file as 26.6 |
| v26.8 | 1bf5529f | 1cc5946115de9c50 |
| v26.9 | fd40ba83 | 50ea253f60b9c09e |
| pin | 3f6bfc16 | f4b0f9428f336e11 |

"Who": **core** = `blood/`, by the core's sessions; **app** = `blood/ui_app`; **shell** = the platform's own part.

## 1. Files on the device

### 1.1 Homes (since 26.7, every platform)

At its first start 26.7 moves everything it has for the vault into `homes/0`. From then on the released app reads nothing at the old places. A second vault is `homes/1`. So an app that looks at the root finds **nothing** on every device that has run 26.7 or later.

| Name | Where | What it is | Who |
|---|---|---|---|
| `homes/0`, `homes/1` | under each root (below) | a vault's files, by the same names as before. A number never changes: a device may have only `homes/1` | app; every shell gives its disk through `app.homes.Kept` |
| `homes/<n>/home.json` | the group's root on Apple, else the one root | `{"v":1,"colour":"teal"}`: gold, teal, blue, violet, magenta, red, green, grey; missing: gold for 0, teal for 1; an unknown name is kept | app (the colour is part of the feature, section 5) |
| `front` | the same root | `0` or `1`, the vault in front; missing or wrong: the lower one that is there | app |
| `homes/moved` | each root | empty: the move is done, the root is never read again. Without it, and with `slots` at the root too: "Vulti could not read its storage. Unlock this device and open Vulti again.", no Add vault, no Scan | app |
| `homes/moved-gone` | each root (Apple) | home 0 was deleted: a late save at the root is not moved in | app (AutoFill's saves) |
| `homes/removing` and `homes/<n>/removing` | private root | `<n> <hex id>`, and the id in the folder: a removal that a start ends | app: such a folder is no home |
| `homes/<n>/new` | private root | a home (+) is making; it has the names of its fillers | app |
| `homes/<n>/unopened` | private root | a joined vault never opened here; the first unlock removes it, the decoy's too, or it would tell the two apart | app |
| `homes/holds/<uuid>` | group root (Apple) | another process holds the front during its user check; older than 120 s counts for nothing | Apple shells, with the feature |
| `slots.aside`, `slots.aside.2` … | private root | set aside by the user; kept, never read | nobody reads it; nobody may delete it |

**The roots**

| Platform | Root | Names that are not the ones of `blood/ui_app` |
|---|---|---|
| Apple | the app's own folder: `slots`, `blobs`, `no-vault`. The App Group's: all else | none, `core/places.blood` has them |
| Android | `noBackupFilesDir/vulti` | the Kotlin names, 1.2 |
| Windows | `%LOCALAPPDATA%\Vulti\store` | the Kotlin names |
| Linux | `$XDG_DATA_HOME/vulti/store` (`~/.local/share/vulti/store`) | the Kotlin names |

**In a home** (`Homes.perHome`; Apple): `slots`, `no-vault`, `blobs`, `quick.bin`, `quick-decoy.bin`, `quick-memo.bin`, `ssh-root.bin`, `vault.bin`, `inbox`, `activity.bin`, `uses.bin`, `member`, `codes-in.json`, `codes-out.json`, `roster.json`, `device.bin`, `device.json`, `pending.bin`, `updated.json`, `news.json`, `main.log`, `inbox.log`, `activity-peers.json`, `done.json`, `peers.json`, `relay.json`, `news-uses.json`, `membership.json`, `package.bin`, `blobs.keep`, `lost-kept.json`.

**Once for the device, at the root:** its name, its keys, the network identity (`tailcat.json`, iroh's), the Get limit, the settings, the reminder's switches, the sockets, the SSH agent's key list.

### 1.2 The Kotlin apps' own names (every released version, 26.6 too)

Not new, but the Android, Windows and Linux ports must read them, and `blood/ui_app` has Apple's:

| `blood/ui_app` | Kotlin |
|---|---|
| `main/vault.bin` | `main.vault` |
| `main/roster.json` | `main.roster` (has `seq`, no `device`) |
| `main/main.log` | `main.log` |
| `main/inbox/`, `main/done.json`, `main/inbox.log` | `inbox/`, `inbox-done.txt`, `inbox.log` |
| `main/activity.bin`, `main/activity-peers.json`, `main/uses.bin`, `main/peers.json`, `main/device.bin` | the same names without `main/` |
| `main/member/…` | `member.json`; `member/package.bin`, `member/waiting.bin`, `member/blobs` |
| `slots`, `blobs`, `no-vault`, `quick.bin`, `quick-decoy.bin`, `quick-memo.bin` | the same |
| none | `locked-recent.bin`, `owner-keys.json`, `passkeys.json`, `app-links.bin` (Android) |

### 1.3 Files with something new in them

| File | Since | Difference | Who | If it is not taken |
|---|---|---|---|---|
| `ssh-keys.json` | 26.7 | each key has `home` and `mark` (hex of the first 8 bytes of the SHA-256 of the vault's public bytes). One list for both vaults; the agent offers the front vault's | app | the other vault's keys leave the list; done in the patch |
| `quick.bin` | 26.8 | a login with a 2FA code has `code_host`, its whole host (`#[serde(default)]`) | core (`quick`), app | read either way. A store this app wrote answers a member's code ask, back in 26.9, only where one code fits; the next unlock there writes it anew |
| `locked-bots.bin` | 26.9 | beside the vault's files, only when a bot on Ask first has quick access logins: `{"t":"locked_bots","v":1,"mark","bots":[{id,name,key,logins}]}` sealed to the device's quick key | core (`seal`/`open_locked_bots`), app | an app that does not know the name leaves it at Delete vault: the patch deletes it |
| `locked-grants.json` | 26.9 | beside it: ids and times of what was allowed while locked, until the next unlock | app | what was allowed is not in the activity until 26.9 opens the vault again |
| `roster.json` / `main.roster` | 26.9 | a member has `"bot":true` when it is one | app | unknown fields must be kept, or a locked 26.9 ignores its asks until its next unlock |
| folded labels (a setting on Apple) | 26.7 | kept by vault (`mark`), not one list | app, with the feature | |

What a slot, a record, a backup, a share package, the log and the picture key are has **not changed** in any release: 26.6 and 26.7 have one and the same core, and 26.8 and 26.9 add only the above. Run: reports/upgrade/report.md.

## 2. The core's functions the releases have and the pin has not

| Function | Since | What it is | Who |
|---|---|---|---|
| `code_site(hosts, asked)` | 26.8 | which login an ask for a code is for: exactly that host; for a bare site its only one; for a subdomain the whole site's; never another subdomain's | core, app |
| `QuickStore.code_for`, `Credential.code_host` | 26.8 | the same on a locked device | core, app |
| `member_removed(state, id)` | 26.9 | whether the record says that a member was taken out | core, app |
| `member_save_allowed` | 26.9 | what of a member is taken in: no passkey, as no item and no file | core |
| `locked_bots`, `seal_locked_bots`, `open_locked_bots` | 26.9 | above | core, app |
| a share package of **one** owner device | 26.9 | the joining side takes one to three. The pin, and 26.6 to 26.8, answer "bad package" (run) | the apps' check, not the core |

## 3. What another device sees

A field that is not known is ignored by every version, so nothing here breaks a session. "Without it": what a released device meets when the other one is Blood at the pin.

| Message | Since | Difference | Without it |
|---|---|---|---|
| `scan_ask`, `scan_ask_end`, `code_piece` and its answers, `code_ask_fwd`, `code_ask_done`, `login_ask` and its answers, `ssh_ask`, `ssh_signed`, `ssh_declined`, `ssh_done`, `cosign_unlock`, `cosign_code` | 26.7 | `"mark"`: which vault it is of. A `login_ask` or `ssh_ask` with another vault's is dropped | the vault of its session; right while the device has one vault. With two, the lower home that knows the sender |
| `sync_hello` | 26.7 | one session for each vault two devices share, not one for each pair | a device in two vaults syncs one of them |
| `share_hello` | 26.7 | `"holds_also":[marks]`: vaults in the guest's other homes that the host is a device of; the host reads 4 at most | the host does not refuse a member that is its own device |
| `cosign_enroll`, `cosign_pieces`, `cosign_left` | 26.7 | `mark`, `marks`, `vault_key`: a co-signer of two vaults keeps them apart; `cosign_none` / `"challenge"` for another vault's | right for a co-signer of one vault |
| a member's ask for a code, `codeLogins` | 26.8 | whole hosts (`code_site`); for the bare site also the hash of `*.<site>\0<user>` | the earlier rule |
| `login_grant` | 26.8 | `codes` (the next five minutes', dated by `until` and `now`) with the password | the bot asks for the code, as before |
| a waiting ask | 26.8 | a member dials every 10 s instead of every 60 | shows later |
| `share_removed`, `share_denied`, `sync_none` | 26.9 | which answer goes to a member that the record never held, and to one it says was taken out (`member_removed`; APP-PROTOCOL.md) | to be taken over with `member_removed`, by the rule as 26.9 has it |
| `device_bots` | 26.9 | before each `device_package` to a locked device of the vault | the guest removes its `locked-bots.bin`: a locked 26.9 beside a Blood host answers no bot |
| `login_grant` from a locked device, `share_held` held back | 26.9 | above | the owner unlocks to answer |
| `blob_want` for 64 zeros | 26.9 | a member asks whether a session still answers | the host must answer `blob_none` at once, locked or not |
| a save a locked device carries for a removed member | 26.9 | dropped by the unlocked device | the earlier rule |
| Bonjour, tailcat, iroh, the pairing code, the setup | | no difference between the releases. The Blood app's own type `_vultiblood._tcp` is on purpose | |

**Browser and agent:** rows carry `mark` and requests send it back (`"error":"gone"`); `status` has `homes`; `{"t":"front","mark"}` (all 26.7, app with the helpers). Fill has only the tab's own host, `apple.com` excepted; card boxes named by nearby text (26.8, extension). "A bot is told an answer that came between its calls", "Tell the agent of a refusal the page shows at once" (26.8, agent).

## 4. What the pin's line has and no release has

The Blood port has these and a released device beside it does not. They were run against each other: reports/upgrade/report.md, "Known differences".

- **Merges** (SPEC 6.34): dated `winner + 2`, a tie settled by the values alone, more kept in the history. Both sides end with one vault.
- **Sites**: hosts under `okta.com`, `atlassian.net` and ten more shared-hosting domains are sites of their own; IPv4 in short, octal or hex form is that address. A quick store of one side finds what the other wrote but for those hosts.
- **Quick store**: the number of slots is always a multiple of 16.
- **CSV**: every field quoted, NUL written as U+FFFD, the login page in the URL column.
- **Password health, code import, ID scan, login pages, the list's order and search**: stricter or in the core; seen on the screen alone.
- **Watermarks**: count deletions, and carry the time of the sync as `s`, which a released device ignores.
- **The question before SSH keys of two devices stop working** (Add device, Export emergency key).

If the pin moves to a released commit, these go, and the Blood core must not be measured against that commit for them. If it stays, section 2 must be added to the port with the tests of the tags as its measure (`crates/vulti-core/tests/quick.rs`, `crates/vulti-ffi/src/shared_tests.rs` at v26.9). The second loses nothing.

## 5. Features

| Feature | Since | Who | Until it is built |
|---|---|---|---|
| **Two vaults on one device** (SPEC 6.37, APP-UI "Homes"): (+), the second logo, eight colours, `front`, Remove this vault, a session for each vault, holds | 26.7 | app; every shell; fill, agent, browser helpers | **the vault in front is the only one this app opens.** The other lies untouched and 26.9 still opens it, but in this app its owner cannot reach it: to be built before the port takes the place of a released app that has two vaults |
| After Delete vault with two vaults the other comes to the front and the folder goes | 26.7 | app | the emptied home stays in front; 26.9 shows it as a vault to add |
| One pass levels the times of both homes | 26.7 | app | this app levels the home it uses; the times say which of the two was used last, not whether it was the decoy |
| One approval for a bot's password and its 2FA code | 26.8 | app, agent | two approvals |
| A locked device answers a bot | 26.9 | core, app | unlock to answer |
| One design for the request screens; whole host in each row; Decline on a member's ask | 26.9 | app | the pin's screens |
| Shorter explanations in every app | 26.9 | app (words) | the pin's texts |
| Inbox tray at the top left of the locked home | 26.9 | app | top right |
| A copied password is marked, stays on the Mac, goes at quit | 26.9 | both lines have it | nothing to do |
| Removed members' saves, members added again | 26.9 | core, app | section 3 |

## 6. In this order

1. `homes/` read where it lies, and one device told from the kept roster: patches `homes.patch` (app; how it was tested is in its head).
2. Each shell reads the released app's root and names (1.1, 1.2) and gives its disk through `app.homes.Kept(app.homes.find())`. AutoFill's, the agent's and Get's processes too.
3. `member_removed` with `share_denied` and `sync_none`.
4. `code_site`, `code_for`, `code_host`; `locked_bots`; the package of one device; `member_save_allowed`.
5. `mark` on first messages: harmless with one vault, needed beside a device with two.
6. Two vaults.
