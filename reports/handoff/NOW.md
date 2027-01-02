# Where it stands

Written 2 January 2027, 17:00 UTC, while 27.21 was being finished. Brought up to date once it is out.

## Versions
| | |
|---|---|
| 26.9 | In the stores and on the releases page. Rust, Swift, Kotlin |
| main | 27.17 (`53a1837c1`) with the site, docs and reports |
| 27.18 | `780dde99f`; iPhone and Apple Watch `f0027439d`. Whole suite 1,359 of 1,360, the one red a stale count |
| 27.21 | Being gathered on `vulti-wip/landing-27-19` (the branch kept its name). One build for Mac, iPhone, Apple Watch, Pixel and Galaxy Watch, 3 January |

27.19 and 27.20 were builds for single devices. Nothing of 27 has been published in a store or on the releases page.

## Going into 27.21
| Piece | Branch |
|---|---|
| The new unlock page, adding a watch, the watch's row in the Inbox (decision 139) | `watch-27-19`, `screens-ios`, `screens-android` |
| Galaxy Watch: the notice goes when the phone is locked; fewer repeats | `wear-cancel` |
| Apple Watch: two mends of the notice, a faster unlock | `watch-fast` |
| Removing a watch makes no new keys | `watch-remove` |
| Scan and edit PDFs on the phones (decision 141) | `scan-pdf-27` |

Then: read for security, one compile, one whole suite, the release scripts' checks, install.

## Next, in this order
1. The 4th key, made when a vault is created and kept on each device, ready for a picture or a watch (decisions 136, 137). Wants a cryptographer's look before anybody but the owner gets it.
2. Backups with a passphrase (122, 124): `vulti-wip/backup-key-phrase`. Pictures of the two onboarding pages go to the owner first.
3. The repository's renames (138): `release/move-repo.sh`, by the owner, after 27.21. Steps in `reports/repo-move.md`.
4. The watch unlocks without a tap (130): the phone's half is in and switched off; the watch's half isn't built in. Off until read for security and walked with a test vault.
5. The store's Android bundle with its x86-64 half: off until the app says "This can take a few minutes" (`reports/production/picture-time.md`).
6. Upgrades from 26.9 on Android 13 and 15 (14 and 16 are shown on emulators); then the oldest Android version the app allows is set to what was shown.
7. What can wait: `reports/production/after-testing.md`. Every feature on every platform: `reports/ledger.md`.

## Only the owner can
- Publish to the App Store, Google Play or the releases page.
- Engage a cryptographer: the questions are in `reports/`, by module, under "cryptographer".
- Say yes to two more libraries for a tile on the Galaxy Watch.

## Where things are
| | |
|---|---|
| Queues of the work on the Mac | `reports/handoff/mac/QUEUE.md`, `ios/QUEUE.md`, `wear/QUEUE.md` |
| The watches, how they behave | `reports/watch/ux.md` |
| The network | `reports/net/` |
| Older handovers, for history only | `HANDOFF.md`, `main-session.md`, `cloud-2026-12-30.md` beside this file |
