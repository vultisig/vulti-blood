# Quick tier, passkeys, SSH, backup

Branch `harden-quick` (local, not pushed), worktree
`/Users/dev/Dev/Vulti/worktrees/harden-quick`, 16 commits from `336499a`.
Files: `crates/vulti-core/src/{quick,passkey,ssh,backup}.rs`, their tests, and
`docs/SPEC.md` where a fix made it untrue.

**Result.** No cryptographic step, key input or stored format changed. Every
fix has a test that failed on the old code, except where the table says so.
The finding that matters most is only half fixed: the number of sites no longer
shows in the quick store's slot count, but someone who copies the store file
twice can still tell every real slot from a decoy (first item under "Reported,
not changed").

> **Do not release `harden-quick` without `sync-shared-hosting.patch`** (section
> "Shared hosting"). A fleet with one released device otherwise writes new
> records at every unlock and never settles. That holds for the IPv4 fix
> (`5d83c99e`) too: the first edition of this report said such fleets converge.
> That was reasoning, not a test, and it was wrong.

## Fixed

### quick.rs

| Was wrong | Rule now | Commit | Compatibility |
|---|---|---|---|
| `10.0.0.01` and `5.5.0.01` were both the site `0.01`, so a login kept for one was found for the other. The same for `127.1`, `0x7f.1` and other octal, hex and short forms. Reach: browsers report the plain form, so this needed an address typed, imported or stored in another form | A name of several labels that ends in a number is read as browsers read an IPv4 address | `5d83c99ee5e169d52a9589600bfb8382e4daceaa` | Stored hosts stay readable and move to the right slot at the next rebuild. A fleet with a released device settles only with `sync-shared-hosting.patch` |
| One customer's login was offered on another customer's page of `okta.com`, `wordpress.com`, `atlassian.net` and nine more | Each host under them is a site of its own; the domain itself, with or without `www.`, is another | `f6c5906597a4e5b3194d2734241a9c766f6722e5` | See "Shared hosting" |
| `bank.com..` got `bank.com`'s logins. To a browser it is another host | One trailing dot is dropped; two are refused. A name typed on the home screen may still end in any number of dots | `21e154acfbaa5724b60678023f843d367fd9b29d` | A stored host with two dots has no quick slot any more; the login stays in the vault |
| The slot count gave the number of sites. Apps padded sites to a multiple of 16, but each site name has a slot too: total = multiple of 16 + names, which is a different total for every number of sites | A rebuild asked for decoys adds more until all slots are a multiple of 16 | `2e56ceb59f5b3fb8044b9aea826d09904163ce42` | Up to 15 more random slots. Same format |
| A locked save for a site with the title of a note, card or Wi-Fi network wrote the password into that item's row, and the login was not found until the next unlock | Only login rows match | `d529ca8daf45db0eb357a9b0ab12fd0a68c7aabb` | None |
| `Debug` of `Found`, `QuickCard`, `QuickItem` printed passwords, card numbers, ID fields and notes | Shows only the kind of thing | `e5eac7c1e2153e79e44314955ca85b15ed250d05` | None |
| Rebuild, Get, locked save and slot reading freed copies of passwords, notes, codes and passkey keys unwiped; `SoftwareDeviceKey` was not wiped. `4 + len` could overflow on a 32-bit device (by reading; not run on one) | Copies are wiped, and buffers get their full size first | `50f355d103a96202d5dc8a06a2577cffd336f9f4` | Same bytes stored |

### passkey.rs

| Was wrong | Rule now | Commit | Compatibility |
|---|---|---|---|
| `127.1`, `0x7f.1` were taken as an rpId; an address may not be one | Anything that ends in a number is refused | `39c00a89e419504c9f31aa875f210e896b6f7e5d` | No browser makes such a passkey |
| A passkey saved while locked went into the slot of the page's site; sign-in looks in the rpId's. Not found until the next unlock | It goes into its rpId's site | `5cf562b4ff9db12893fc0fd1c5b211a45b1fd354` | None |
| Retired passkeys were still listed with the system, and picking one failed | Only live ones are listed | `d265aea9fb82c7d9fbbb699afdfb72daf92a278c` | The list is replaced at the next unlock |
| A credential id over 65,535 bytes was cut to 16 bits of length in the registration; an empty one was accepted | 1 to 1,023 bytes, or an error | `6bbea796e5da71f96e63e1fb8c7fb1497fd5ad63` | Vulti's own ids are 16 bytes. Sign-in is unchanged |
| The private key left copies when made, sealed and read | Wiped | `50f355d103a96202d5dc8a06a2577cffd336f9f4` | None |

### ssh.rs

| Was wrong | Rule now | Commit | Compatibility |
|---|---|---|---|
| A user name or namespace with a zero-width or right-to-left character was signable, so the approval sheet could show a name that is not the one signed | Refused (Unicode's default-ignorable characters and line separators) | `5a2ad6d31aa19cbf9a819123ccd336a38afe6fa3` | Such a name no longer signs. `jürgen`, `ольга`, `由美` still do. **If one device of the pair is old, the new one refuses** |

### backup.rs

| Was wrong | Rule now | Commit | Compatibility |
|---|---|---|---|
| A header over 256 MB was written and reported as saved, but no version could restore it (shown with a real 293,610,054-byte file: `NotBackup`) | Refused when it is made. The error is the general `Malformed`; a clear one needs `error.rs`, which is not mine | `dc535581784f097fda3d3e23febed8afd75b0d47` | Every backup that could be restored still can |
| The docs left out that the vault's public part is readable in the file and is bound to the header | Corrected | `1e25f87b68de03d0d59dfd3518e734a3b3c5df42` | Text only |

Tests only: `5f5c55bbbb15ccb59dd4f7d8ad0f33c7cd85cc20` (damaged input) and
`fac1e20a65c6e7a2d14db4208e043deb25352c65` (a test literal that would not build
once `harden-item` is merged).

## The host rule

`normalize_host`, in order:

1. Trim white space; drop one trailing dot; lowercase ASCII.
2. An IPv4 or IPv6 literal, with or without brackets: its canonical text.
3. Every label must be non-empty ASCII letters, digits or hyphens, and the
   whole at most 253 characters. Otherwise refused. This is what refuses ports,
   user names, paths, percent-encoding, zone ids, underscores and non-ASCII.
4. Several labels, the last a number (all digits, or `0x` and hex digits): read
   as IPv4 the way the WHATWG standard does. One to four numbers; octal after
   `0`, hex after `0x`; the last number fills the bytes that are left. If it is
   no address (`256.1.1.1`, `nas.01`) it stays whole.
5. A number alone (`163`) stays as it is: a name people type for 163.com.
6. Otherwise the registrable domain by the Public Suffix List, private suffixes
   included, or the whole name if there is none.
7. If that domain is in `SHARED_HOSTING`, the whole host instead; but
   `www.<domain>` is the domain.

**What it was checked against.** Node 24.22.1's `new URL()` (ada 4.0.0, Unicode
17), which implements the WHATWG standard. **Not checked, being offline: the
text of the standard itself, and Chrome, Safari or Firefox directly.**

| Typed | Browser | Core |
|---|---|---|
| `10.0.0.01`, `5.5.0.01` | `10.0.0.1`, `5.5.0.1` | same |
| `010.0.0.1` | `8.0.0.1` | same |
| `127.1`, `0x7f.1`, `0X7F.0.0.1` | `127.0.0.1` | same |
| `192.168.257` | `192.168.1.1` | same |
| `1.2.3.4.` | `1.2.3.4` | same |
| `163`, `2130706433`, `0x7f000001` | `0.0.0.163`, `127.0.0.1`, `127.0.0.1` | kept as typed |
| `256.1.1.1`, `1.2.3.4.5`, `1.2.3.08`, `foo.123` | refused | kept whole, shared with nothing |
| `foo.0x1g` | a name | same |
| `[2001:DB8::1]`, `[::ffff:1.2.3.4]` | `[2001:db8::1]`, `[::ffff:102:304]` | same address, no brackets |
| `[fe80::1%eth0]`, `[::01.2.3.4]`, `[1::2::3]` | refused | refused |
| `::1`, `[1.2.3.4]` | refused | the address |
| `bank.com.` | `bank.com.` | `bank.com` |
| `bank.com..`, `.bank.com`, `a..b.com` | accepted | refused |
| `bank.com:8443`, `jo@bank.com`, `bank.com/x` | not a host | refused |
| `a_b.com`, `a'b.com`, `a*b.com` | accepted | refused |
| `bücher.example`, `ＢＡＮＫ.com`, `b%61nk.com` | converted | refused as typed; the converted form is taken |
| Cyrillic `bаnk.com` | `xn--bnk-6cd.com` | refused as typed; the converted form is its own site, never `bank.com` |
| `xn--a.com` (invalid punycode) | accepted | accepted |

All 116 hosts are in `tests/fixtures/hosts.json`, written by `hosts.mjs` and
held by `tests/hosts.rs`.

**Larger comparison:** 867,771 distinct generated hosts (fewer than the million
planned: 1.2 million were generated and repeats dropped).

| | Before | After |
|---|---|---|
| Core and browser give a different site | 32,428 | **0** |
| Address site shared by two hosts | 2 | **0** |
| Pairs one site to the core, but ruled out by the extension's own check | 33,086 | **0** |
| Number alone, kept as typed | 33,590 | 33,590 |

## Core and extension: every kind of disagreement found

Compared with the matcher in `harden-extension-site`'s `background.js`. All 50
hosts of that branch's own table give the site it expects.

1. **The extension's own list is stricter, never looser.** Its `SHARED_SITES`
   lets a page's frames share only the very same host, so `www.wordpress.com`
   and `wordpress.com`, or `a.alice.github.io` and `alice.github.io`, are one
   site to the core and two to its frame check. Always one owner's names, so
   nothing leaks. With that list removed there is no disagreement: the core now
   separates every domain on it. Figures under "Shared hosting".
2. **Hosts a browser opens and the core refuses:** underscore and other ASCII
   punctuation, empty labels, two trailing dots, over 253 characters. The app
   answers "no site"; the extension then accepts only the very same host. No
   leak, but no login either.
3. **No browser can show these, the core keeps them:** numbers that are no
   address, `[1.2.3.4]`, a number alone. A page cannot ask for them.

## Shared hosting

### The table

`SHARED_HOSTING` in `quick.rs`. `psl` 2.1.265 was checked for all twelve: it has
none of them as a suffix, so all are needed. A test fails when a later `psl` has
one, so it can be taken out.

| Domain | In `psl` 2.1.265 | Whose names |
|---|---|---|
| `amazonaws.com` | deeper names only (`s3.…`, `*.compute-1.…`) | AWS customers |
| `windows.net` | deeper names only (`blob.core.…`, `web.core.…`) | Azure customers |
| `atlassian.net` | no | companies |
| `auth0.com` | no | companies, also two deep (`acme.eu.auth0.com`) |
| `glitch.me` | no | projects |
| `okta.com` | no | companies |
| `sharepoint.com` | no | companies |
| `squarespace.com` | no | sites |
| `tumblr.com` | no | blogs |
| `weebly.com` | no | sites |
| `wordpress.com` | no | sites |
| `zendesk.com` | no | companies |

The first two, `glitch.me` and `wordpress.com` are on the extension's list; the
other eight are new to both. The other 21 on the extension's list are in `psl`
already. Who owns names under each domain is from memory, not checked.

**Why the whole host, not one label:** with one label, `acme.eu.auth0.com` and
`evil.eu.auth0.com` would both be `eu.auth0.com`. **Why `www.` is the domain:**
the apps drop `www.` when they save a login, so a Tumblr login saved on
`www.tumblr.com` is stored as `tumblr.com`.

**To extend it:** add the domain in order, and to SPEC 6.7. Every device needs
the same table. The extension needs no copy: it asks the core, so
`SHARED_SITES` can go once the app it talks to has this rule.

### Compatibility

- **Stored logins.** The apps store the full host (without `www.`), so a login
  is offered on exactly the host it was saved for, no longer on siblings. The
  domain itself is its own site. Nothing stored becomes unreadable.
- **Quick slots** move at the next unlock's rebuild. Between the update and that
  unlock, a locked Get on `acme.okta.com` finds nothing, and one on `okta.com`
  still finds the old slot.
- **Logins already joined.** Two sites with the same username and password may
  already have become one login under the old rule. It is now offered only on
  the site it kept; the other must be added as an alternate site.

**What a user notices**

- A login saved on one customer's site is not suggested on another, and the list
  shows them as separate sites.
- One account on several names of one company (`team.atlassian.net` and
  `team-sandbox.atlassian.net`) stops working across them. The existing
  **Alternate sites** field links them, and is tested: Edit, or fill the login
  there once and it is added. An old device that edits the login drops the link.
- The host's own sign-in names are separate too. A login stored as
  `squarespace.com` is not suggested on, say, `login.squarespace.com`. Filling it
  there once links them. If the owner wants such names joined, the table needs a
  second column.
- **Android refuses a passkey** whose rpId is the domain (`okta.com`) on a
  customer's page (`acme.okta.com`): `WebAuthn.kt` compares sites. Browsers allow
  it. By reading only.

### Old and new devices together

The model runs the **real released core** (`336499a`) beside the new one, in one
program, exchanging real logs: 30 random steps (adds, locked adds and edits,
syncs) on `wordpress.com`, `atlassian.net`, plain and odd-IPv4 hosts, then syncs
until nothing changes (at most 20 rounds).

| Fleet | `harden-quick` alone | With `harden-sync` and the patch |
|---|---|---|
| old + new, 300 runs | **171 never settle** (no IPv4 hosts in this run) | 0 |
| old + new, 1,000 runs | not run | 0 |
| two old + new, 1,000 runs | not run | 0 |
| old + two new, 1,000 runs | not run | 0 |
| three new, 1,000 runs | not run | 0 |

In every settled run all devices held the same logins and the same waiting
saves; it took at most 6 rounds after the first.

**The loop.** A released Mac names `acme.okta.com`'s login by `okta.com` in a
locked Edit. A new device finds no such login and makes one; the old device folds
it back into an Edit; the new one makes it again, at every unlock.

**The fix is in files that are not mine** (`sync.rs`, `vulti-ffi/src/lib.rs`), so
it is a patch and is on no branch:
`/private/tmp/claude-501/s/599319929471/scratchpad/quick/sync-shared-hosting.patch`.
It applies to `harden-sync` with `harden-quick` merged. That folder is temporary:
apply it or copy it soon.

- Such an Edit waits for review under the login it is for.
- An early copy is folded only into a login that a released version would also
  take for the same.
- A shared member's Edit named that way is taken in only if the login is shared.
  Without this, the first point would let a member propose a change to a login
  that is not shared.

Each has a test or the model behind it; the first and third have tests that
failed without them.

**What a mixed fleet still loses.** A released device joins two sibling logins
with the same username and password into one, and drops the other's host. In
the mixed fleets 110 to 142 of 1,000 runs ended with a login only on another
host; with new devices only, none. This stops when the last device is updated.

**One password was lost, and not by this change.** In 1 of 4,000 runs (seed 833,
two old + new) a password saved unlocked on `login.bank.com` was replaced by a
newer locked save with no review. It happens the same with `harden-sync` alone,
without my branch, and not with released devices only. It belongs to
`harden-sync`: `both 833 oon` in the scratch folder replays it.

### Core against extension, again

- The extension's own functions, run against the core on 33 domains (the 12 and
  its 25, four in common), 2,970 ordered pairs of hosts. Same-site answer:
  **0** differ. Frame check: **0** looser, 86 stricter, all one owner's names; 0
  with `SHARED_SITES` removed.
- 1,215,756 random hosts, these domains included, against Node: **0** given
  another site than the browser's, besides 43,589 bare numbers.
- `released_site` against the real released core: 2,083,527 hosts, 0 differ.

## Reported, not changed

**Needs the owner and a cryptographer**

- **Decoys can be told from real slots.** Real tags are the same at every
  rebuild and decoy tags are new. Measured: 20 sites, two rebuilds, 64 slots
  each, 40 in both, which are exactly the 20 sites and 20 names. Decoys are also
  always 296 bytes, while a passkey or a 200-letter note takes 552, so a larger
  slot is always real. A fix needs decoys that persist or are derived from the
  device key, and a choice of sizes. SPEC issue 9.
- **Client data order.** `client_data_json` writes `challenge, crossOrigin,
  origin, type`. As I remember WebAuthn, it is written `type, challenge, origin,
  crossOrigin`, and a site using the short "limited verification" would refuse
  ours. Sites that parse the JSON are fine. Used where Vulti writes the client
  data itself (Android). Check the standard before changing it.
- **User verification** is always reported as done. It is true only if every
  caller really asks; this module cannot check it.

**Needs the owner**

- **Non-ASCII hosts** (proposal below).
- **Underscore hosts** (`my_app.bank.com`) get no logins. I suggest allowing
  `_`; `harden-extension-site`'s tests pin the refusal, so both must change.
- **Several sites for one login:** a password changed while locked on one site
  stays old in the login's other sites until the next unlock (confirmed).
- **The quick store file can be put back to an older copy** unnoticed. It holds
  old passwords then, until the next unlock.
- **Old backups restore** like new ones; only `created_at` tells. The app should
  show the date before it restores.
- **`check_rp_id` drops any number of trailing dots.** The platform compares the
  rpId with the page before that. A public suffix as rpId is also left to the
  platform.

**In files that are not mine**

- `vault.rs`, `blob.rs`: `Credential`, `Entry` and `FileRef` have a `Debug`
  that prints secrets, and are not wiped when dropped. What `get` and `find`
  return is the caller's to wipe.
- `login_page.rs` on `harden-login_page`: its own IPv4 reader uses 32 bits, so
  `a.0xfffffffff` counts as a name; browsers refuse it. It could use `quick.rs`'s.
- `merge_wipe.rs` on `harden-merge` does not build together with `harden-item`
  ("cannot move out of type `Item`").

**Looked at, no fault found:** SSH lengths and signature parsing; SSH keys on
other curves and certificates are refused; the module holds no SSH private key;
backup blob counts, sizes and version checks; `folds` (4,000 passkeys by 4,000
logins: 29 ms).

### IDNA proposal

- **Crate:** `idna` 1.1.0 (MIT or Apache-2.0). Not in Vulti's lock file. It
  brings `idna_adapter`, `smallvec`, `utf8_iter` and ICU4X data crates
  (`icu_normalizer`, `icu_properties` and what they need).
- **Change:** in `normalize_host`, a host with non-ASCII characters goes through
  `idna::domain_to_ascii_cow(host, AsciiDenyList::URL)` before step 1. ASCII
  hosts keep today's path, so nothing already stored moves.
- **Gain:** `bücher.example` typed or imported finds its login. Pages are not
  affected: browsers already send punycode.
- **Tried** in a scratch program outside the repository, with the copy already
  in this Mac's cargo cache, on the non-ASCII hosts of the comparison: 71,567
  agree with the browser and 27,322 are refused by both. Not agreeing: 1,864
  refused that a browser takes (the samples mix in `%2e`), 1,236 with another
  site (the samples are a number alone, or a space at the end), 38,259 kept that
  a browser refuses (the samples end in a number that is no address).
- **For Blood:** the mapping tables would have to be ported or called.

## Fuzzing

Seeded, no new crates; `VULTI_FUZZ` sets the count. No panic or broken rule in
any run. **It found no bug, in the old code either (20,000 inputs each there).**

| Reader | Release | Debug, overflow checks on |
|---|---|---|
| Hosts, rpId and Get query | 2,000,000 | 1,000,000 |
| Passkey records | 2,000,000 | 1,000,000 |
| SSH messages, keys, signatures, agent frames | 2,000,000 | 1,000,000 |
| Backup files | 2,000,000 | 1,000,000 |
| Quick store slots, before and after sealing | 2,000,000 | 1,000,000 |

## Test runs

`cargo test --offline --release --workspace -j 6`. The sums are mine; each line
is one test program.

- Before (`336499a`): 37 result lines, all `ok`: 391 passed, 0 failed, 4 ignored.
- After (`f6c5906`): 41 result lines, all `ok`: 419 passed, 0 failed, 6 ignored.
- `harden-sync` + `harden-quick` + the patch, `vulti-core` and `vulti-ffi`,
  picture tests skipped: 43 result lines, all `ok`: 426 passed, 0 failed, 3 ignored.
- The ignored 293 MB backup test, by hand: failed before, passes after.
- Merged in a scratch clone with `login_page`, `extension-site`, `item`,
  `merge`, `totp`, `behind`, `code_import` and `csv`: `vulti-core` passes,
  picture tests skipped and `merge_wipe.rs` left out (above). `health`, `apps`
  and `hashes` each merge cleanly with this branch alone, but conflict with the
  others (`docs/SPEC.md`, `totp.rs`).

Not run: the apps, Android, the extension in a browser, any 32-bit device.

## Porting notes

**quick.rs.** State: one map of tag to sealed blob, both hex text. No clock.
- Cryptography, through `vc_*`: `blind_z` (hash to P-256, blind, the device
  key's ECDH, unblind), `expand` (HKDF-SHA-256), `read` and `write`
  (XChaCha20-Poly1305), and random bytes for nonces and decoys.
  `SoftwareDeviceKey` is P-256 too, for tests and devices without hardware.
- `blind_slot` is shared with `vaults.rs`.
- `normalize_host` needs the Public Suffix List at the same version (`psl`
  2.1.265) and the same `SHARED_HOSTING`, or devices put one login in two places. Also used by login pages,
  sync, imports, activity, merge, the FFI and the browser host.
- Keep the JSON field order and the omitted empty fields. Padding is a 4-byte
  big-endian length, the JSON, zeros to 256.
- `released_site` is the old rule, kept only for matching locked Edits in sync.
- Pass `hosts.json`, `shared_hosting.rs` and the comparison above before anything else.

**passkey.rs.** Pure functions over a record.
- `vc_*`: key generation, the public point, ECDSA P-256 signing (deterministic,
  DER), SHA-256, random credential id.
- CBOR is written by hand and only written; the key order is fixed. The counter
  is always 0. The AAGUID and flags are constants.

**ssh.rs.** Pure functions, no secrets.
- `vc_*`: the P-256 point check in `ecdsa_p256_blob` and `key_type`, reading the
  DER signature, SHA-256 for fingerprints. Signing is in `frost.rs`.
- Both devices must parse the bytes they sign with this same code; port the
  refusals exactly, the list of hidden characters too.

**backup.rs.** Reads a head, then blobs by length.
- `vc_*`: `seal_authored` and `open_authored` (`vault.rs`), `blob_id` (SHA-256),
  reading a P-384 point.
- Check all lengths before allocating: head up to 256 MB, public part up to
  4,096 bytes.

**Shared types:** `Entry`, `Credential`, `Totp`, `Passkey`, `FileRef`, `Item`,
`VaultLog`, `VaultPublic`, `Error`.

## Exact result lines

Before:

```
src/lib.rs (vulti-core): test result: ok. 95 passed; 0 failed; 3 ignored; 0 measured; 0 filtered out; finished in 413.86s
tests/activity.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.95s
tests/backup.rs (vulti-core): test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.15s
tests/cards.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/changes.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/code_import.rs (vulti-core): test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/codes.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.07s
tests/convergence.rs (vulti-core): test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 10.50s
tests/cosign.rs (vulti-core): test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
tests/curve_p384.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.08s
tests/device.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.03s
tests/emergency.rs (vulti-core): test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.45s
tests/flow.rs (vulti-core): test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
tests/folders.rs (vulti-core): test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/frost.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.15s
tests/history.rs (vulti-core): test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.09s
tests/import_counts.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 5.56s
tests/items.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.07s
tests/known_answers.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/pairing.rs (vulti-core): test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/pairing_v3.rs (vulti-core): test result: ok. 11 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
tests/passkeys.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/quick.rs (vulti-core): test result: ok. 11 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
tests/quick_agrees.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.85s
tests/quick_items.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.07s
tests/seal3.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
tests/share.rs (vulti-core): test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/sketch.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.14s
tests/sync.rs (vulti-core): test result: ok. 20 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.26s
tests/vault_v3.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.75s
tests/vaults.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
src/lib.rs (vulti-ffi): test result: ok. 69 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 5.59s
tests/device_package.rs (vulti-ffi): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
src/main.rs (vulti-host): test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
src/main.rs (vulti-relay): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Doc-tests vulti_core: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Doc-tests vulti_ffi: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

After:

```
src/lib.rs (vulti-core): test result: ok. 98 passed; 0 failed; 3 ignored; 0 measured; 0 filtered out; finished in 336.27s
tests/activity.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.98s
tests/backup.rs (vulti-core): test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.13s
tests/cards.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/changes.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/code_import.rs (vulti-core): test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/codes.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/convergence.rs (vulti-core): test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 12.25s
tests/cosign.rs (vulti-core): test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
tests/curve_p384.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.09s
tests/device.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
tests/emergency.rs (vulti-core): test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 4.50s
tests/flow.rs (vulti-core): test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.12s
tests/folders.rs (vulti-core): test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/frost.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.16s
tests/fuzz.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.27s
tests/history.rs (vulti-core): test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.09s
tests/hosts.rs (vulti-core): test result: ok. 2 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/import_counts.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 6.24s
tests/items.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.07s
tests/known_answers.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
tests/pairing.rs (vulti-core): test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/pairing_v3.rs (vulti-core): test result: ok. 11 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
tests/passkeys.rs (vulti-core): test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/quick.rs (vulti-core): test result: ok. 17 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.31s
tests/quick_agrees.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 10.07s
tests/quick_items.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/quick_wipe.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/seal3.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/share.rs (vulti-core): test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/shared_hosting.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/sketch.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 6.33s
tests/sync.rs (vulti-core): test result: ok. 20 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.15s
tests/vault_v3.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.21s
tests/vaults.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.03s
src/lib.rs (vulti-ffi): test result: ok. 69 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 4.33s
tests/device_package.rs (vulti-ffi): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
src/main.rs (vulti-host): test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
src/main.rs (vulti-relay): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Doc-tests vulti_core: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Doc-tests vulti_ffi: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

## The patch for sync.rs and vulti-ffi

On `harden-sync` with `harden-quick` merged. A copy, since the scratch folder is
temporary.

````diff
From 76cff4d0cf070486de7b60ee3e8c31af38efffbe Mon Sep 17 00:00:00 2001
From: x <x@example.invalid>
Date: Thu, 24 Dec 2026 22:28:36 +0400
Subject: [PATCH] Sync: a locked Edit from a released version finds its login
 on a shared host

A released version names acme.okta.com's login by okta.com. Such an Edit
became a new login here, which that version folded back into an Edit, and
so on at every unlock of either device. It now waits for review under the
login it is for. A member's one is taken in only if that login is shared.

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
---
 crates/vulti-core/src/sync.rs             | 73 +++++++++++++++++++--
 crates/vulti-core/tests/released_sites.rs | 78 +++++++++++++++++++++++
 crates/vulti-ffi/src/lib.rs               | 15 ++++-
 crates/vulti-ffi/src/shared_tests.rs      | 33 ++++++++++
 4 files changed, 192 insertions(+), 7 deletions(-)
 create mode 100644 crates/vulti-core/tests/released_sites.rs

diff --git a/crates/vulti-core/src/sync.rs b/crates/vulti-core/src/sync.rs
index 139bc6b..d5d2e88 100644
--- a/crates/vulti-core/src/sync.rs
+++ b/crates/vulti-core/src/sync.rs
@@ -30,7 +30,7 @@
 //! it, [`VaultLog::apply`] the result.
 
 use crate::error::{Error, Result};
-use crate::quick::normalize_host;
+use crate::quick::{normalize_host, released_site};
 use crate::vault::{
     clean_label, with_note_line, Entry, PastPassword, RetireSig, UnlockedVault, VaultPublic,
     PASSWORD_HISTORY,
@@ -1578,10 +1578,17 @@ impl UnlockedVault {
                 continue;
             };
             // The login it was for: the newest of the others (then the lowest id).
-            let Some(&login) = ids.iter().filter(|&&i| i != early).max_by(|&&a, &&b| {
-                (live[a].updated_at, std::cmp::Reverse(&live[a].id))
-                    .cmp(&(live[b].updated_at, std::cmp::Reverse(&live[b].id)))
-            }) else {
+            // Only one a released version takes for the same login: it would
+            // take the Edit made of the copy in as a new login again.
+            let site = released_site(&live[early].host);
+            let others = ids.iter().filter(|&&i| i != early);
+            let Some(&login) = others
+                .filter(|&&i| released_site(&live[i].host) == site)
+                .max_by(|&&a, &&b| {
+                    (live[a].updated_at, std::cmp::Reverse(&live[a].id))
+                        .cmp(&(live[b].updated_at, std::cmp::Reverse(&live[b].id)))
+                })
+            else {
                 continue;
             };
             let (copy, to) = (&live[early], &live[login]);
@@ -1635,6 +1642,59 @@ impl UnlockedVault {
         Ok(())
     }
 
+    /// The locked Edits that name a site as a released version reads it
+    /// (`okta.com` for the login on `acme.okta.com`), taken out of `groups`
+    /// and put under the login that version means: with none on the site
+    /// itself, the newest it would match. Taken in as a new login on
+    /// `okta.com` instead, that version would fold it back into an Edit at
+    /// its next unlock, this one would take it in again, and so on for good.
+    fn edits_of_released_sites(
+        &self,
+        groups: &mut BTreeMap<(String, String), Vec<Version>>,
+        by_login: &BTreeMap<(String, String), Vec<usize>>,
+        live: &[Entry],
+    ) -> Vec<((String, String), Vec<Version>)> {
+        let mut by_released: Option<BTreeMap<(String, &str), &(String, String)>> = None;
+        let mut out = Vec::new();
+        for (key, group) in groups.iter_mut() {
+            let names_site = |v: &Version| {
+                v.entry.edit_of.is_some()
+                    && v.entry.item.is_none()
+                    && released_site(&v.entry.host).is_some_and(|s| s == v.entry.host)
+            };
+            if by_login.contains_key(key) || !group.iter().any(names_site) {
+                continue;
+            }
+            let logins = by_released.get_or_insert_with(|| {
+                let mut newest: BTreeMap<(String, &str), (&Entry, &(String, String))> =
+                    BTreeMap::new();
+                for (k, at) in by_login {
+                    for e in at.iter().map(|&i| &live[i]) {
+                        let Some(site) = released_site(&e.host) else {
+                            continue;
+                        };
+                        let to = newest.entry((site, &e.username)).or_insert((e, k));
+                        if (e.updated_at, &e.id) > (to.0.updated_at, &to.0.id) {
+                            *to = (e, k);
+                        }
+                    }
+                }
+                newest.into_iter().map(|(s, (_, k))| (s, k)).collect()
+            });
+            let (edits, rest) = std::mem::take(group).into_iter().partition(names_site);
+            *group = rest;
+            for v in edits {
+                let k = (v.entry.host.clone(), key.1.as_str());
+                match logins.get(&k) {
+                    Some(login) => out.push(((*login).clone(), vec![v])),
+                    None => group.push(v),
+                }
+            }
+        }
+        groups.retain(|_, g| !g.is_empty());
+        out
+    }
+
     /// Read the whole vault and tidy the log. Run after every full unlock,
     /// after syncing, and after every save, delete or [`Self::resolve`].
     ///
@@ -1808,8 +1868,9 @@ impl UnlockedVault {
             .collect();
         let deleted: BTreeMap<&str, u64> =
             dead.iter().map(|e| (e.id.as_str(), e.updated_at)).collect();
+        let released = self.edits_of_released_sites(&mut groups, &by_login, &live);
         let mut relabel: Vec<(String, String)> = Vec::new();
-        for (key, mut group) in groups {
+        for (key, mut group) in released.into_iter().chain(groups) {
             let matches: Vec<&Entry> = if key.0 == "\u{1}note" {
                 by_id
                     .get(&key.1)
diff --git a/crates/vulti-core/tests/released_sites.rs b/crates/vulti-core/tests/released_sites.rs
new file mode 100644
index 0000000..732132d
--- /dev/null
+++ b/crates/vulti-core/tests/released_sites.rs
@@ -0,0 +1,78 @@
+//! Locked saves in a fleet where one device still reads sites as released
+//! versions do (`acme.okta.com` is `okta.com`): both must end with one vault.
+
+mod common;
+
+use common::{locked_save, login, save, setup};
+use vulti_core::rng::OsRng;
+use vulti_core::sync::VaultLog;
+use vulti_core::vault::Entry;
+
+const NOW: u64 = 1000;
+
+fn edit(host: &str, pw: &str) -> Entry {
+    Entry {
+        edit_of: Some("jo".into()),
+        changes: vec!["password".into()],
+        ..login("z", host, "jo", pw, 20)
+    }
+}
+
+/// A released version names the login's site its own way in a locked Edit.
+/// Taken in as a new login, it would be folded back into an Edit there,
+/// taken in here again, and so on at every unlock.
+#[test]
+fn an_edit_that_names_the_released_site_waits_for_its_login() {
+    let (vault, u) = setup();
+    for (host, released) in [("acme.okta.com", "okta.com"), ("10.0.0.01", "0.01")] {
+        let mut log = VaultLog::default();
+        save(&vault, &u, &mut log, &login("a", host, "jo", "old", 10));
+        locked_save(&vault, &mut log, &edit(released, "new"));
+        let got = u.reconcile(&vault, &mut log, NOW, &mut OsRng).unwrap();
+        assert_eq!((got.entries.len(), got.accepted), (1, 0), "{released}");
+        assert_eq!(got.pending.len(), 1);
+        assert_eq!(got.pending[0].matches, ["a"]);
+        let before = log.clone();
+        u.reconcile(&vault, &mut log, NOW + 1, &mut OsRng).unwrap();
+        assert!(log == before);
+    }
+}
+
+/// Only then: a login on the domain itself is the one meant, a full host is
+/// one customer's, and with no login at all the Edit is kept as a new one.
+#[test]
+fn an_edit_for_one_customer_is_never_put_on_another() {
+    let (vault, u) = setup();
+    let mut log = VaultLog::default();
+    save(
+        &vault,
+        &u,
+        &mut log,
+        &login("a", "acme.okta.com", "jo", "old", 10),
+    );
+    locked_save(&vault, &mut log, &edit("evil.okta.com", "new"));
+    let got = u.reconcile(&vault, &mut log, NOW, &mut OsRng).unwrap();
+    assert_eq!((got.accepted, got.pending.len()), (1, 0));
+
+    let mut log = VaultLog::default();
+    save(
+        &vault,
+        &u,
+        &mut log,
+        &login("a", "acme.okta.com", "jo", "old", 10),
+    );
+    save(
+        &vault,
+        &u,
+        &mut log,
+        &login("p", "okta.com", "jo", "old", 9),
+    );
+    locked_save(&vault, &mut log, &edit("okta.com", "new"));
+    let got = u.reconcile(&vault, &mut log, NOW, &mut OsRng).unwrap();
+    assert_eq!(got.pending[0].matches, ["p"]);
+
+    let mut log = VaultLog::default();
+    locked_save(&vault, &mut log, &edit("okta.com", "new"));
+    let got = u.reconcile(&vault, &mut log, NOW, &mut OsRng).unwrap();
+    assert_eq!((got.accepted, got.entries.len()), (1, 1));
+}
diff --git a/crates/vulti-ffi/src/lib.rs b/crates/vulti-ffi/src/lib.rs
index ff44cc3..661a49e 100644
--- a/crates/vulti-ffi/src/lib.rs
+++ b/crates/vulti-ffi/src/lib.rs
@@ -3244,7 +3244,20 @@ impl UnlockedVault {
                     .is_some_and(|h| h == target.0)
                 && e.username == target.1
         });
-        existing.is_none_or(|e| shared.ids.contains(&e.id))
+        if let Some(e) = existing {
+            return shared.ids.contains(&e.id);
+        }
+        // An Edit that names the site as a released version reads it is for
+        // a login on another host (`UnlockedVault::reconcile`): shared too.
+        let released = vulti_core::quick::released_site;
+        let named = released(&save.host).filter(|s| save.edit_of.is_some() && *s == save.host);
+        named.is_none_or(|site| {
+            entries
+                .iter()
+                .filter(|e| !e.deleted && e.file.is_none() && e.username == target.1)
+                .filter(|e| released(&e.host).as_ref() == Some(&site))
+                .all(|e| shared.ids.contains(&e.id))
+        })
     }
 
     /// The id the locked save `sealed` (a member's) will have if it is
diff --git a/crates/vulti-ffi/src/shared_tests.rs b/crates/vulti-ffi/src/shared_tests.rs
index 1c48105..711457b 100644
--- a/crates/vulti-ffi/src/shared_tests.rs
+++ b/crates/vulti-ffi/src/shared_tests.rs
@@ -2055,3 +2055,36 @@ fn a_grant_syncs_stays_ended_and_gives_the_vaults_values_of_now() {
     state.members[0].grants[0].ended = true;
     assert!(run(&state, 500).is_empty(), "ended");
 }
+
+/// A member's released app names `acme.okta.com`'s login by `okta.com`: the
+/// owner's unlock puts that Edit under the login, so it must be shared.
+#[test]
+fn a_members_edit_named_by_the_released_site_is_for_a_shared_login_only() {
+    let p = Pair::new();
+    let login = |id: &str, host: &str| Entry {
+        id: id.into(),
+        host: host.into(),
+        username: "jo".into(),
+        password: "old".into(),
+        ..Entry::default()
+    };
+    let save = |edit_of: Option<String>| {
+        let e = Entry {
+            edit_of,
+            password: "new".into(),
+            changes: vec!["password".into()],
+            ..login("fresh", "okta.com")
+        };
+        p.vault.seal_entry(e).unwrap()
+    };
+    let entries = vec![login("a", "acme.okta.com"), login("b", "bank.com")];
+    let allowed = |edit_of: Option<&str>, ids: &[&str]| {
+        let sealed = save(edit_of.map(str::to_owned));
+        p.unlocked
+            .member_save_allowed(sealed, entries.clone(), sharing(false, ids, &[]))
+    };
+    assert!(!allowed(Some("jo"), &["b"]));
+    assert!(allowed(Some("jo"), &["a"]));
+    // A new login for the domain itself changes none of them.
+    assert!(allowed(None, &["b"]));
+}
-- 
2.54.0 (Apple Git-157)

````
