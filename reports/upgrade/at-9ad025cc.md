# Old and new together: the first round (27 December, app at 9ad025cc)

Superseded by `report.md` where the two differ; kept for the tables of what was in the vaults, the schedules and the broken cores. `homes.patch`, named below, is gone: its work is on `vulti-wip/review-upgrade`.

2026-12-27. A test of the owner's rule "Nothing a released version stored may become unreadable". Linux, test vaults only. An experiment: nothing ships, no cryptographer has read the ports. What each release changed: `pin-to-released.md`.

## Answer

1. **The bytes hold.** The Blood core opens what 26.6, 26.7, 26.8 and 26.9 stored, shows the same, writes, and the released version opens that again: 100 vaults of each version, 470,819 values compared, 0 wrong.
2. **The Blood app does not find them, and `homes.patch` mends it.** Since 26.7 a device keeps its vault in `homes/0`; the app looks at the root and offers "Add vault". Until the patch is applied the owner's rule is broken for everybody on 26.7 or later. Three faults, below; two are mended by the patch.
3. **Old and new work on one vault at once.** 300 stories over connections that are cut: 76,234 values, 0 wrong. 6,000 random schedules: in 5,999 the devices agreed in the end.
4. **Without iroh a released device still reaches a Blood device by three ways**, each run with each version against the running app. It loses the fourth, which matters when tailcat's relays are down or blocked, until iroh returns (decision 66).

## Faults of the Blood app

Found with `checks/upgrade/app.py` on the app at 9ad025cc. `homes.patch`, for the session that has `blood/ui_app`, mends 1 and 2: the app before it 28 checks good and 16 wrong, with it 56 good and 0 wrong, on five layouts of each of the four versions. A second vault on one device stays closed to the app: the one in front opens, the other is not touched. That is a feature, `pin-to-released.md` section 5. Fault 3 is open.

| | What happens | Why |
|---|---|---|
| **1** | A vault left by 26.7, 26.8 or 26.9 is not found: `hasMain false`, "Add vault". Nothing is destroyed: the same bytes at the root open whole | `homes/<n>` came with 26.7 (`Homes.swift`, `Homes.kt`); 3f6bfc16 branched off before it, so it is not in what is being ported. A second vault on one device, `front`, and the vaults' colours are missing with it |
| **2** | A vault on one device, as 26.6 leaves it: Unlock asks the name, then shows "Scan with your other device". There is none. **Scan** with the emergency code does open it, and from then on Unlock is right | the app reads `main/roster.count`, a file only it writes; the released app counts the roster in `roster.json` (`Storage.swift` 949) |
| **3** | After a setup shown by the Blood app the released device has no tailcat address for it, until the two have unlocked once on one network or by a scanned code | the app's `assigned` and `roster` carry no `tcs`, and its `confirmed` no `tc` (`core/setup.blood` 153, 164, 317); the released ones do (`Setup.swift` 129 to 164, 379) |

Two more, by reading: the store of Android and of the desktop has other file names, which the app does not read (table below); and 26.9 has two files that 3f6bfc16 does not know, `locked-bots.bin` and `locked-grants.json` (a bot's requests answered while locked). They are left where they are.

## Versions

`git tag` of vultisig/vulti: v26.6, v26.7, v26.8, v26.9. There is no older tag. By the repository's store notes: 26.7 is public for iPhone and Android, 26.8 for Android, 26.9 is in review, 26.6 was sent and not published, 26.1 discarded. Which desktop downloads were out I could not see.

| | Core (`libvulti_ffi.so`, SHA-256) | What it stores differently |
|---|---|---|
| 26.6 | `3a9e412313a5caf1` | the store at the root |
| 26.7 | the same file | `homes/` |
| 26.8 | `1cc5946115de9c50` | the quick store has a login's own host with its code (`code_host`) |
| 26.9 | `50ea253f60b9c09e` | the two files for bots |
| 3f6bfc16 | `f4b0f9428f336e11` | what is ported: another line, from before 26.7's homes, with some 12,000 lines more in the core |
| Blood | `86dd734edf4f2482` | `mac/blood-ffi` and `android/bindings`, Blood 0.0.22, at 9ad025cc |

**Each version ran as itself**: its Rust core and its Kotlin engine, built from its tag, unchanged, with its own engine-test's software keys. **Blood** is the Kotlin engine of 3f6bfc16 over the Blood core, unless it says "the app": that is `blood/ui_app` (`vulti-ui`), a process of its own. Swift does not build here: no vault was made by Swift code.

## What was in the vaults

Every item kind (card, ID, Wi-Fi, note, SSH key and the rest of `itemKinds()`), full and half empty; logins with 2FA of every algorithm, length and period, passkeys, password histories, second factors, labels, other sites, login pages, retired, deleted; files of 0, 1, 15, 4,096, 65,535, 65,536 and 700,000 bytes in folders; card and ID photos; saves waiting for an answer; saves made while locked; the decoy with chosen logins; members (phone, Mac account, bot with a grant); uses, activity, a backup's mark. Texts with other scripts, emoji, right-to-left marks, line breaks, quotes, NUL. **Not in them:** a co-signing watch.

## Upgrade, and going back

For each vault, in one process, with the clock standing still so that nothing may differ: the released version opens its own copy (the control); Blood opens the same; 3f6bfc16's Rust opens the same. Every value the vault shows is compared, with the SHA-256 of every file, the decoy, and Get while locked. Then Blood makes 60 changes at random and some whose result is known (a password changed twelve times, a login retired, a card with three photos), the released version opens that and is compared, takes in two saves Blood kept while locked, makes 20 changes, and Blood opens it once more.

| Released | Seeds | Vaults | Compared | Wrong |
|---|---|---|---|---|
| 26.6 | 201 to 300 | 100 | 117,555 | 0 |
| 26.7 | 201 to 300 | 100 | 117,585 | 0 |
| 26.8 | 201 to 300 | 100 | 117,938 | 0 |
| 26.9 | 201 to 300 | 100 | 117,741 | 0 |

Before, with fewer of the checks: seeds 101 to 200, 456,592 compared, 0 wrong.

**Large**: 10,000 logins, 10,095 entries, a slot of 46.6 MB: 26.6 31,583 and 26.9 31,585 compared, 0 wrong. Opening took Blood 12 to 13 s beside other work, and 5.9 s alone, where the released versions took 14.

**Where 3f6bfc16 differs from the released versions, Blood is as 3f6bfc16** and these are not counted above: the CSV has every field in quotes and U+FFFD for NUL; a deletion counts as the vault's newest change (`watermark`); of two logins with one site and user name, one of them saved while locked, it keeps both in more cases, where a released version folds one into the other and keeps its password as a change to review. That password was looked for each time (20 times in those 400 vaults, found each time).

**The app itself** (`app.py`, with `homes.patch`), a vault of 69 entries from each of the four versions, its files under Apple's names in five layouts: 16 of 16 open with the emergency code, 69 of 69 entries, 23 of 23 logins the same; a login added in the app; the released version opens it, 87 of 87 values each. A move into homes that was cut short: the app says so 4 times of 4, offers no new vault and writes nothing.

## By other ways a vault travels

Each both ways: released to Blood, Blood to released.

| Released | Seeds | Compared | Wrong |
|---|---|---|---|
| 26.6 | 1 to 5 | 2,968 | 0 |
| 26.7 | 1 to 5 | 2,991 | 0 |
| 26.8 | 1 to 5 | 2,974 | 0 |
| 26.9 | 1 to 5 | 2,956 | 0 |

Each seed: a backup merged both ways, a passkey made while locked and its signature by the other side, a member's share on a vault of two devices. Seeds 1 and 5 also: the picture key read by the other side, and a backup restored on a new device by the code and the picture.

## Old and new on one vault

**Schedules** (`logs`): two or three devices of a vault that they set up together, their sessions open; 30 to 80 steps of changes, sync messages lost (15 in 100), doubled (10 in 100), taken out of order, locks and unlocks, and now and then a device changes its version in the middle. In the end nothing is lost any more: all must agree in every value, no entry may be missing that nobody deleted, and two changes made apart to one login must both be there.

| Devices | Seeds | Schedules | Changes | Compared | Did not end as they must |
|---|---|---|---|---|---|
| 26.9, Blood, 26.9 | 10001 to 11500 | 1,500 | 32,726 | 162,593 | 6 |
| 26.6, Blood, 26.9 | 11501 to 13000 | 1,500 | 32,957 | 163,574 | 7 |
| Blood, 26.7, Blood | 13001 to 14500 | 1,500 | 32,377 | 165,484 | 3 |
| 26.8, Blood | 14501 to 16000 | 1,500 | 33,227 | 87,483 | 9 |
| **with Blood among them** | | **6,000** | **131,287** | **579,134** | **25** |

In 5,999 of them the devices agreed with each other in the end; one stopped at a change that the core refuses. What the last column's schedules ended with was told to the coordinating session.

**Stories** (`flows`): the engine's own runs over TCP, of which 30 in 100 connections are cut at a random byte: setup of two or three devices, unlock, changes on both sides of an open link, a new emergency key (every share is new), a lost device replaced by a new one, which then never unlocks again, a rename, a device upgraded or taken back. A run that was cut is made again, as a person would.

| Devices | Seeds | Stories | Runs | Cut and made again | Compared | Wrong |
|---|---|---|---|---|---|---|
| 26.9 and Blood | 1 to 75 | 75 | 566 | 66 | 18,368 | 0 |
| 26.6, Blood and 26.9 | 1001 to 1075 | 75 | 593 | 67 | 20,731 | 0 |
| 26.7 and Blood | 2001 to 2075 | 75 | 575 | 65 | 19,170 | 0 |
| 26.8 and Blood | 3001 to 3075 | 75 | 578 | 70 | 17,965 | 0 |

A rename that is cut between the two writes leaves the vault under its old name; the check then goes on with that name.

Seeds are the numbers in the tables: `run.sh <work> logs v26.9,blood,v26.9 10001-10001`. Ids and nonces are drawn anew, so a rare case may need several runs.

## Without iroh: what a released device still has

(Written before decision 66, by which iroh returns in every app once its port is proven.) READ: every released version tries the local network, a kept Tailscale address, tailcat and iroh (`APP-PROTOCOL.md`). RAN (`reach.py`): the released engine with tailcat's own library v0.8.0 against the running Blood app, in a network of this machine alone, with a relay of tailcat's own; setup by tailcat, then an unlock by each way, a login brought over each time. 26.6, 26.7, 26.8, 26.9: 36 of 36 checks, the app 200 of 200 steps.

| Way | Left? | |
|---|---|---|
| Local network | **yes** | 70 to 116 ms an unlock. The connection ran; that the two find each other by Bonjour is `reports/net/bonjour.md`. **Today's app is `_vultiblood._tcp` and is not found by a released one, on purpose** |
| A kept Tailscale address, port 47823 | **yes, for as long as it is kept** | 126 to 179 ms. The Blood app never gives its own, so a device paired from now on has none; and it never dials one. Not in `reports/net/without-iroh.md` |
| tailcat | **yes** | 347 to 462 ms; a setup 1.2 to 1.6 s |
| iroh | **lost** | the app's address has no iroh part (seen in its codes). A released device dials tailcat alone |

So a released device loses: the second way between two networks, when tailcat's relays are down or blocked; the race of the two, so it waits for tailcat's time; an Apple device whose tailcat has not started, with a bare `vn` address, is not dialled by Blood (`without-iroh.md`). Not run: iroh's library itself, automatic sync between a released device and the app, relays far away.

## The store, by platform

| | Root | Names |
|---|---|---|
| Apple | app folder and app group | `slots/`, `blobs/`, `no-vault`; `vault.bin`, `roster.json`, `main.log`, `inbox.log`, `inbox/`, `quick.bin`, `quick-decoy.bin`, `quick-memo.bin`, `activity.bin`, `uses.bin`, `member/` |
| Android, Linux, Windows | `noBackupFilesDir/vulti`; `<data>/store` | the same slots, blobs and quick stores; but `main.vault`, `main.roster` (with `seq`, without `device`), `member.json`, `peers.json`, `inbox-done.txt`, `owner-keys.json`, `device.bin`, `locked-recent.bin`, `passkeys.json`, `app-links.bin` |
| 26.7 and later, all | the above in `homes/0`, `homes/1` | `homes/moved`, `front`, `home.json`; `pin-to-released.md`, 1.1 |

The slots, the largest and the only irreplaceable part, are alike everywhere.

## Can the check fail?

`checks/upgrade/broken.sh`: a mistake put into a copy of the Blood core, built, and the short runs again. The core as it is must pass them first.

As it is: upgrade 0 wrong, 0 of 120 schedules, kinds 0 wrong. A mistake counts as seen by any wrong value in `upgrade` or `kinds`, or by more than 5 of the 120 schedules.

| Mistake | Seen | |
|---|---|---|
| stamp: a save is not stamped after what was read | yes | upgrade: 0 wrong; logs: 36 of 120 schedules |
| quick: Quick turned over in each save | yes | upgrade: 6 wrong; logs: 1 of 120 schedules |
| history: a merge keeps one earlier password | yes | upgrade: 3 wrong; logs: 0 of 120 schedules |
| tie: of two versions of one second the other record wins | **no** | upgrade: 0 wrong; logs: 1 of 120 schedules |
| newest: the older of two versions wins | yes | upgrade: 30 wrong; logs: 0 of 120 schedules |
| retired: a retired login forgets when | yes | upgrade: 3 wrong; logs: 0 of 120 schedules |
| sites: the alternate sites are read as none | yes | upgrade: 41 wrong; logs: 19 of 120 schedules |
| print: the log's fingerprint leaves out what was retired | yes | upgrade: 0 wrong; logs: 104 of 120 schedules |
| sketch: a sketch says nothing of what was retired | yes | upgrade: 0 wrong; logs: 41 of 120 schedules |
| key: the picture key's share is not told | yes | upgrade: 0 wrong; logs: 0 of 120 schedules; kinds: 1 wrong |
| photos: a card's second photo is left out | yes | upgrade: 3 wrong; logs: 0 of 120 schedules |

10 of 11 are seen. The one that is not: which of two versions of one second is taken first. These runs would not notice a mistake there; the merge settles such versions by their values afterwards, which I take to be the reason and did not prove.

## Not done

- Nothing by Swift, on a Mac or on a phone: `for-devices.md`.
- A co-signing watch; the SSH agent; bots answered while locked (26.9), which 3f6bfc16 does not have.
- The Blood **app** in the random schedules: they drive the core. The app was in the four upgrades and the ways above, and only as the host.
- A member of a vault that is on one device: 26.9 takes it, 3f6bfc16's Kotlin does not, nor do 26.6 to 26.8. The app was not tried.
- The app over the Kotlin apps' own file names: `pin-to-released.md`, 1.2.

## Tools fetched

| What | From | SHA-256 |
|---|---|---|
| Blood 0.0.23 linux-x86_64 (for the app) | github.com/anomalyco/blood, release | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a` |
| ZXing core 3.5.3 | repo1.maven.org | `8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82` |
| segno 1.6.6 (makes QR codes) | pypi.org | `28c7d081ed0cf935e0411293a465efd4d500704072cdb039778a2ab8736190c7` |
| tailcat v0.8.0, source | github.com/tailscale/tailcat, `b9491c13c63925af4119aca70bd21b1691ff3d5b` | built here with Go 1.27.5 |
| The crates and Go modules of the lock files | crates.io, proxy.golang.org | cargo's and Go's check |
