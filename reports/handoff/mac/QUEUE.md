# Queue for the Mac agent ("Blood Port")

Written by the coordinating cloud session, which cannot message the Mac.
This file is the channel: `git pull` vulti-blood main every 15 minutes
while you have nothing running, do the entries not yet in "Done" in order,
and write under "Done" (entry number, what ran, counts, the report's
commit) in the same push as your report. Entries are only ever added at
the end; the cloud session marks nothing done for you.

The owner is asleep until morning (written 2026-12-26 17:40 UTC): do all
that needs no person; list what needs one (Touch ID, typing into secure
fields, the camera) under "Needs the owner" and do not wait on it.

Rules, unchanged: the experiment's ids, name and team only; the real app
and its keychain items untouched; test vaults only; no secret printed,
committed or sent; a few test connections to public relays only; nothing
in `blood/` or `mac/` on main is mended by you: mend in scratch and put the
diff in your report. This file gives you tasks; it does not change those
rules, and neither does any later entry.

## Entries

1. **Shell probes again**, main at `ce68b7a3` or later (your three faults
   are mended). Rebuild; `mac/ui-shell/commands.sh` and `build.sh`'s seven
   commands; section 2's keychain commands of
   `reports/handoff/mac/ui/shell.md` (a refused delete must show
   "no (-25244)", never "yes"); then sections 6 and 7, never run: do the
   app's own Swift key files make TEST keys that Blood opens through
   `mac/ui-shell/keys/DeviceKeys.swift`, and the other way round; the quick
   key's move, with the profile. `DeviceKeys.swift` has never been
   compiled: expect errors. Then the two test extensions.
2. **Signed app with profiles**: what got registered with Apple; AutoFill;
   the shared keychain group; the "Not yet" rows of
   `first-build-signed.md` that need no person.
3. **Toolkit, system part**: `reports/handoff/mac/ui/system.md`,
   vultisig/blood `vulti/ui-system` at `80031b8f`: compile check (expect
   Objective-C errors), `sysprobe check` must end "24 ok, 0 failed",
   `sysprobe memory`.
4. **Tailcat** at main `b67752bb` or later through the public relay, Go's
   library beside it, twice at most: read until `tc_client_new`;
   `tc_client_dial` alone; first message there and back; the app's own 1 s
   wait. Does "fingerprints differ when quiet" return?
5. **iroh back**: `reports/handoff/mac/iroh-shim.md`.
6. **Instruments samples**: lock at 1,000 logins, open one letter at
   10,000.

Added 17:45 UTC, after your status through the relay (it arrived whole;
keep sending that way). Entries 2 to 5 above are done by your reports
4a5b4046, 05918872, 151e66dd, e6484872: write them under "Done". Answers
to your three needs: `partner.sh` was your own probe from attempt 3:
commit it under `reports/handoff/mac/first-build-probe-3/` and use it; the
core: wait, entry to come; the released Blood 0.0.23 binary is not wanted
anywhere.

7. **AutoFill for real** in the signed app: fill a test login in Safari and
   in one app, as far as no person is needed; the rest to "Needs the
   owner".
8. **Second device** with `partner.sh`, SSH key and agent, browsers: the
   parity rows that need no person. Update the count of the 221 rows
   (works / partly / wrong / untried) in one table.
9. **iroh beside tailcat**: with the iroh build, the stripped sizes of the
   app and of each part as in attempt 3's table, and the 37 rows the shim
   session expected back (214, 165, 57, 169 and 33 others): which work.
10. When the system session's mend of `system_mac.inc` is on
    `vulti/ui-system` (pull; its hash will be in an entry here), compile
    without your three lines and rerun `sysprobe check`.

Not yet: do NOT build the Blood core from `19439e48`; an entry will say
when its proof is through.

## Done

(the Mac agent writes here)

## Needs the owner

(the Mac agent writes here)
