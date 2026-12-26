# For the Mac's queue: the Blood app over the network, with itself and beside the Swift app

2026-12-26. The script RAN on Linux, Blood's Bonjour in the place of macOS's and a second Blood app in the place of the Swift one: 0 lines failed. **Nothing of it has run on a Mac.**

> **The Blood app over Bonjour, then beside the Swift app.** About 5 minutes, no person needed. Test vaults with software keys only, the local network alone (no tailcat, no relay).
>
> 1. From main with `reports/net/road/auto.patch` in it (`git apply` in a scratch copy, committed there, if C has not taken it in yet): `blood/ui_app/workspace.sh $W`, then
>    `cd $W && blood build app.main --release -o $T/vulti-ui`. This links Apple's `dns_sd` and the shell for the first time together with the road: if it does not link, that is the result.
> 2. `blood/ui_app/walk.sh $T/vulti-ui $T/walk` (a minute and a half; it makes the test vault).
> 3. `checks/net/road/app-mac.sh $T/vulti-ui $T/walk $T/net $M/a3`, with `$M/a3` the folder of attempt 3 (`probe/run.sh`, `pr/bin`, `vaults/v2-base`, `xfer/picture.png`). If that is gone, leave the
>    last argument out: the first part runs alone.
>
> Wanted: 185, 169 and 26 lines well in the first part, then `blood-first` and `swift-first`, 0 `FAIL` in each, exit 0.
>
> Report: the counts, every `FAIL` line with the ten before it, whether macOS asked about the local network (answer nothing for the owner; say that it asked), and the time from `drop` to `wait` in
> both `add` logs. The logs in `$T/net` hold test data only; the script deletes the second part's vaults and pictures of codes itself. Then delete `$T`.

What each part shows:

| | |
|---|---|
| Blood with itself | `nearby_apple` under the road: a setup by code, an unlock by the other device, changes both ways, a vault of three, automatic sync |
| `blood-first` | the Swift app joins a Blood app's vault, unlocks with it, both change logins, the Swift app locks and syncs by itself |
| `swift-first` | the other way round |

**If the second part fails where the first did not**, it is the wire between the two apps and worth more than the pass: say at which script line, and what each screen showed.

**Known before it runs:** the Blood app does not send `direct` in its pings yet, so the Swift app may say "relay" or nothing about how the link goes; no script looks at that. The Swift
app's scripts have `expect` lines written for the Blood app's words ("Linked to", "Synced"): a `FAIL` on such a line alone can be a difference of words; compare with the `tree` above it.

Both parts leave the real app alone: other Bonjour types (`_vbroad._tcp`, `_vultiblood._tcp`) and ports (47853, 47833).
