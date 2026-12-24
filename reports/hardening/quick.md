# Quick tier, passkeys, SSH, backup

Branch `harden-quick` (local, not pushed), worktree
`/Users/dev/Dev/Vulti/worktrees/harden-quick`, 15 commits from `336499a`.
Files: `crates/vulti-core/src/{quick,passkey,ssh,backup}.rs`, their tests, and
`docs/SPEC.md` where a fix made it untrue.

**Result.** No cryptographic step, key input or stored format changed. Every
fix has a test that failed on the old code, except where the table says so.
The finding that matters most is only half fixed: the number of sites no longer
shows in the quick store's slot count, but someone who copies the store file
twice can still tell every real slot from a decoy (first item under "Reported,
not changed").

## Fixed

### quick.rs

| Was wrong | Rule now | Commit | Compatibility |
|---|---|---|---|
| `10.0.0.01` and `5.5.0.01` were both the site `0.01`, so a login kept for one was found for the other. The same for `127.1`, `0x7f.1` and other octal, hex and short forms. Reach: browsers report the plain form, so this needed an address typed, imported or stored in another form | A name of several labels that ends in a number is read as browsers read an IPv4 address | `5d83c99ee5e169d52a9589600bfb8382e4daceaa` | Stored hosts stay readable and move to the right slot at the next rebuild. Until all devices are updated, an old and a new one can judge a locked save on such a host differently (change or new login); they still converge through the log |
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

1. **Shared hosting.** For what a page's frames may receive, the extension
   treats two names under 25 listed hosting domains as two owners. For
   `wordpress.com`, `amazonaws.com`, `windows.net` and `glitch.me` the core says
   one site (`a.wordpress.com` and `b.wordpress.com`), because the bundled
   suffix list does not have them. So the core offers one customer's login on
   another's page. The same holds for `tumblr.com`, `okta.com`, `auth0.com`,
   `zendesk.com`, `atlassian.net`, `sharepoint.com`, `squarespace.com`,
   `weebly.com`, which neither lists. Not changed: company sign-ins on several
   names of one domain rely on it. Owner's choice.
2. **Hosts a browser opens and the core refuses:** underscore and other ASCII
   punctuation, empty labels, two trailing dots, over 253 characters. The app
   answers "no site"; the extension then accepts only the very same host. No
   leak, but no login either.
3. **No browser can show these, the core keeps them:** numbers that are no
   address, `[1.2.3.4]`, a number alone. A page cannot ask for them.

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
- After (`fac1e20`): 40 result lines, all `ok`: 411 passed, 0 failed, 6 ignored.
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
  2.1.265), or devices put one login in two places. Also used by login pages,
  sync, imports, activity, merge, the FFI and the browser host.
- Keep the JSON field order and the omitted empty fields. Padding is a 4-byte
  big-endian length, the JSON, zeros to 256.
- Pass `hosts.json` and the comparison above before anything else.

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
src/lib.rs (vulti-core): test result: ok. 98 passed; 0 failed; 3 ignored; 0 measured; 0 filtered out; finished in 430.69s
tests/activity.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.80s
tests/backup.rs (vulti-core): test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.15s
tests/cards.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/changes.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/code_import.rs (vulti-core): test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/codes.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/convergence.rs (vulti-core): test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 19.67s
tests/cosign.rs (vulti-core): test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
tests/curve_p384.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.09s
tests/device.rs (vulti-core): test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.03s
tests/emergency.rs (vulti-core): test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 6.30s
tests/flow.rs (vulti-core): test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.11s
tests/folders.rs (vulti-core): test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/frost.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.44s
tests/fuzz.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.37s
tests/history.rs (vulti-core): test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.08s
tests/hosts.rs (vulti-core): test result: ok. 2 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/import_counts.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.31s
tests/items.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.07s
tests/known_answers.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/pairing.rs (vulti-core): test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/pairing_v3.rs (vulti-core): test result: ok. 11 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
tests/passkeys.rs (vulti-core): test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/quick.rs (vulti-core): test result: ok. 17 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.46s
tests/quick_agrees.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 15.32s
tests/quick_items.rs (vulti-core): test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.08s
tests/quick_wipe.rs (vulti-core): test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/seal3.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
tests/share.rs (vulti-core): test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/sketch.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 7.46s
tests/sync.rs (vulti-core): test result: ok. 20 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.16s
tests/vault_v3.rs (vulti-core): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.32s
tests/vaults.rs (vulti-core): test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.03s
src/lib.rs (vulti-ffi): test result: ok. 69 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 5.80s
tests/device_package.rs (vulti-ffi): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
src/main.rs (vulti-host): test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
src/main.rs (vulti-relay): test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Doc-tests vulti_core: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
Doc-tests vulti_ffi: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
