# What 26.9 has that came after 26.7, and where ours stands

Compared 2 January 2027: the 25 commits of the released line from `a14c2ca` (26.7) to `fd40ba83` (26.9) in `apple`, `android`, `desktop`, `extension`, `watch` and `crates`, feature by feature, against our code at `4c8d38dcc`.

**How.** By reading both trees. Run: one rule alone, that the site and the whole host of a login differ in ours (row 1, three small tests). The app's own tests were not run here. Hours are guesses: a mend with its test, without a build or a device. Bare file names of ours are under `blood/ui_app`; of 26.9 under `apple/Shared`.

Not in the table: recovery kits (a later build, not in the tag); the five of `vulti-agent` (its own session has them); what 26.7 itself brought before this range (two vaults, `mark`), which is in `reports/upgrade/pin-to-released.md`.

## Missing

| # | What 26.9 does | There | Ours | Hours |
|---|---|---|---|---|
| 1 | A request for a 2FA code finds the login of a subdomain by its whole host, open and locked (`code_host` in the quick store) | `crates/vulti-core/src/quick.rs:159` `code_site`, `:853` `code_for`; `Core/CodeAsks.swift` | The ask is looked up by its site and compared with the stored host, so a login on a subdomain is not found; no `code_host`. `core/code_asks.blood` `take`; `screens/member_codes.blood:28,166`; `screens/d_bots.blood:94`; `core/auto.blood:352` | 6 to 8. An optional field more in the quick store: needs a word first |
| 2 | A bot's ask that is open when the vault locks is there again after the unlock | `Core/LoginAsks.swift:793` `locked` | Counted as finished. `core/bots.blood:185` | 2 |
| 3 | A passkey in a member's save is not taken | `crates/vulti-ffi/src/lib.rs:3220` `member_save_allowed` | Items and files only. `mac/blood-ffi/grants.blood:1399` `allowed`; `core/share.blood:317` | 1 |
| 4 | A save that a locked device carries is judged as its member's, and dropped if that member was removed | `Core/VaultSession.swift:402` `takeInCarried` | Judged by the default, with no member. `core/auto.blood:1278` `take_saves`; `core/inbox.blood:233` | 2 |
| 5 | `share_removed` counts only while the membership is the one this `share_hello` named | `Core/AutoSync.swift:2691` | No such comparison. `core/auto.blood:1531` | 1 |
| 6 | One Allow for a bot also sends its 2FA codes of the next 5 minutes, and says so; "8 hours" for change | `Core/LoginAsks.swift:584` `ahead`; `UI/LoginAskViews.swift` | The bot asks again for a code. `core/bots.blood` `allow`; `screens/d_bots.blood:376` | 5 |
| 7 | A bot's ask can be answered while locked, for logins in quick access: Review, Not now, 2 minutes, "Unlock to answer for {0} more." | `crates/vulti-ffi/src/ask_first.rs:511`; `Core/AutoSync.swift:617`; message `device_bots` | The two files are named for Delete vault alone (`core/places.blood:143,362`); no `device_bots`, no `"bot"` in the kept roster | 16 to 24. A sealed file: a page for the cryptographer |
| 8 | The whole host in a bot's ask, in Always available and in its grants; no tick box when there is one login | `UI/LoginAskViews.swift:215,241`; `Core/QuickTier.swift:1220` | The site alone; always a tick box. `screens/d_bots.blood:319,365,376` | 1 |
| 9 | A Decline button on a member's ask for a code | `UI/RootView.swift:1889` `MemberAskSheet` | Share; closing it declines. `screens/member_codes.blood:225` | 1 |
| 10 | The window comes to the front for a member's ask for a code, on Windows and Linux | `desktop/…/Main.kt:106` (`state.raise`) | No call for an ask found; both shells have one for a second start (`windows/ui_shell/real_app.blood:15`, `linux/ui_shell/on_linux/once_linux.blood:9`) | 2 |
| 11 | One design for every request: bot, 2FA code, member, SSH key, agent | `UI/HomeViews.swift:143` `RequestSheet` | Each has its own. `screens/d_bots.blood`, `member_codes.blood`, `split_codes.blood`, `d_ssh.blood`, `d_agent.blood:508` | 8 |
| 12 | Shorter explanations. Of 64 texts that left the Swift and Kotlin apps in this range, 34 are in ours word for word; of the 58 that came, 5 are (some belong to rows 6 and 7) | commit `0a53348`; `i18n/words/*.json` has the translations | Help, sharing, devices, health, import, backup, browsers | 3 to 4 |
| 13 | A build attestation beside SHA256SUMS for each download | `.github/workflows/desktop.yml:445` | SHA256SUMS only. `release/build.sh:41` | 2, and the one who holds the release |

In all about 50 to 61 hours; 26 to 29 of them without row 7's locked answer and row 11's design. Rows 2, 3, 4, 5, 8, 9 and 10 are small and need no decision: 10 hours.

## Differs, or not known

| What | 26.9 | Ours | State |
|---|---|---|---|
| The inbox tray of the open list | Top right | At the foot, left. `screens/list.blood:202,210` | Differs; no decision found for it |
| Dialling again after a link ends | Commit `d443cf7` | Another design: `core/auto.blood:413`, `blood/net/road` | Not known: not comparable by reading, not run |
| The window's colour after a change of vault | Commit `46372e5` | Drawn by us | Not known: not run |

No difference in this range was found to be on purpose by a decision; decision 67 asks for what those versions offer.

## There

| What came | Ours |
|---|---|
| Card fill of CVV and name, CVV not taken for a password, a page's refusal shown at once | `blood/ext/browser/content.js` is 26.9's file byte for byte; `background.js` has its changes |
| Inbox tray at the top left of the locked home | `screens/inbox.blood:142` |
| A copied password is marked, stays on this Mac, goes at quit | The toolkit's `copy_secret`; `state.blood` `forget_copied` |
| A vault on one device can share | `core/joined.blood` `taken`: no least number of devices |
| Who is told `share_removed`, and who `share_denied` or `sync_none` | `core/shares.blood:11`; `core/auto.blood:1367,1440` |
| A lock while a member connects does not end its membership | `core/auto.blood:1432` |
| `blob_want` is answered at once, locked or open | `core/auto.blood:1402,2012` |
| A change grant answers asks for codes for 8 hours | `screens/d_bots.blood:94` (by the exact host: row 1) |
| A software key says so | `own_keys.blood` |
| The main button keeps its colour behind another app | Drawn by us |
| Watch apps | No change but the version in this range |
