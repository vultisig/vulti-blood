# For the Mac agent: a share between the Swift app and the Blood app (rows 145 to 148, 152)

The Blood side was written by **reading** `ShareSession.swift`. Its tests have a stand-in for the other device that I wrote from the same
reading, so they prove that the two halves agree with me, not with the Swift app. This is the real check: each app opens a package that
the other one made.

**Test vaults only, on one Mac, local network only** (`VULTI_NET=l`: no relay). The Swift app is the **scratch build** with its own bundle
id and `_vultiblood._tcp` (`first-build-signed.md`), never the real app. Made-up entries.

**Never write down:** the code's text, a package, a key. Of the entries only the made-up names below.

## 0. Both sides

```sh
D=<scratch>/share; mkdir $D
VULTI_NET=l VULTI_KIND=_vultiblood._tcp VULTI_PORT=47833 VULTI_NAME="Blood Mac" vulti-ui window $D
```

`vulti-ui` from vulti-blood main with "a member in automatic sync" in its log. Each app has a vault of its own, of **different names**, both
on one device with a key. Blood's has: a login `ant.example` / `bob`; a login `zebra.example` / `ada`; a note "A made-up note"; a card; a
text file of some lines.

## 1. The Blood app shares, the Swift app joins (can run now)

| # | Do | Must be |
|---|---|---|
| 1 | Blood: Settings, Sharing: Notes and Files on; on the page of `ant.example`, Shared on. Show share code | "Scan with their device", a code |
| 2 | A picture of that screen, cut to the code, dropped in the Swift app's Scan; approve | Blood asks "Share with <the Mac's name>?" |
| 3 | Share | Swift: its new shared logins. Blood: "Confirm on ...", then "Shared with ..." |
| 4 | Swift, locked: Get `ant`, Get `zebra`, Get `made-up`, open the file | the first is there with its password, the second is **not**, the note is there, the file opens and is the same (`shasum` of an export) |
| 5 | Blood: Settings, Sharing | the member says "Up to date" |
| 6 | Swift: Edit `ant.example` from Get (another password); Add `new.example` saved to the shared logins. Then scan a new code as in 1 and 2 | Blood asks nothing; both are in its vault, `new.example` is Shared |
| 7 | Leave both open. Blood: a new password for `ant.example` | within a minute Swift's Get has it, with no scan (automatic sync) |
| 8 | Blood: the member's page, Remove | Swift: the shared logins are gone the next time they meet |

## 2. The Swift app shares, the Blood app joins

Not built in Blood yet (row 148). Same table with the sides changed; I add it here when it is.

## If a step fails

Say which, what each screen says, and what the Swift app logged with `-v` or Console. The record of names and lengths (`screens-c.md`, the
patch) shows whose message was not the one expected; the values are not needed.

## Report

`reports/handoff/mac/screens-c-share.md`: the table with what was seen, both commits, macOS's version.
