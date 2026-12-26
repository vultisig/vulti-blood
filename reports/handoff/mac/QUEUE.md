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

Not yet: do NOT build the Blood core from `19439e48`; an entry will say
when its proof is through.

## Done

(the Mac agent writes here)

## Needs the owner

(the Mac agent writes here)
