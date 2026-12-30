# Phase 4 survey: the binding layer (vulti-ffi)

Source surveyed, read only: `/Users/dev/Dev/Vulti/worktrees/usage-overflow`.
Generated bindings read from `/Users/dev/Dev/Vulti/vulti/bindings`. Its 167
free-function names match the source's 167 exactly (names only were compared).

How counted: a script over the `uniffi` attributes in `lib.rs`, `ask_first.rs`,
`behind.rs`, `cosigner.rs`, `health.rs` (test modules excluded), cross-checked
against the symbols in `vulti_ffiFFI.h`.

## 1. Exported surface

| Item | Count |
|---|---|
| Exported free functions | 167 |
| Objects | 17 |
| Object constructors | 27 |
| Object methods | 100 |
| Callables in total (not counting foreign trait methods) | 294 |
| Records | 62 (340 fields) |
| Enums | 8 (5 carry data) |
| Error types | 1 (`VultiError`, 10 variants, 4 with payloads) |
| Foreign traits (implemented in Swift/Kotlin) | 2 (4 methods) |
| `callback_interface` | 0 |
| Async functions | 0 |

| Per file | Lines | Free fns | Records |
|---|---|---|---|
| lib.rs | 7407 | 141 | 52 |
| ask_first.rs | 451 | 6 | 6 |
| behind.rs | 177 | 1 | 1 |
| cosigner.rs | 252 | 15 | 1 |
| health.rs | 114 | 4 | 2 |

All objects and enums are in `lib.rs`. `cosigner.rs` also adds 3 methods to
`UnlockedVault`.

| UniFFI feature | Used? |
|---|---|
| Proc macros | Yes, only (`uniffi::setup_scaffolding!`). No UDL, no `uniffi.toml`, no `build.rs` |
| `Arc` objects with interior state | Yes (`Mutex`, see section 2) |
| `Result` errors | 141 of 294 callables |
| `Option` | 3 callables take one, 17 return one; 21 record fields |
| `Vec<u8>` | 95 callables take bytes (including `Vec<Vec<u8>>`), 70 return them; 29 record fields |
| `HashMap` | 9 callable signatures; 3 record fields (`FoundItem`, `Item`, `SharePackage`) |
| Strings | 63 callables take, 55 return (`String` anywhere in the type); 142 record fields |
| Records as arguments / results | 71 / 66 callables; 43 pass a `Vec<record>` |
| Records holding objects | 4 (`NewVault`, `InitiatorResult`, `RestoredPair`, `OpenedBackup`) |
| Default values | 89 record fields (`#[uniffi(default)]`), 1 function argument (`password_health` `usage = []`) |
| Custom types, async, renames, flat errors | None |
| Foreign traits | `DeviceKeyProvider` (`ecdh`), `IdentityKeyProvider` (`public_key`, `sign`, `pq_seed`), both `with_foreign` |

C header: 167 function symbols, 104 method symbols (100 plus the 4 trait
methods), 27 constructor symbols, 19 clone and 19 free symbols (17 objects plus
2 traits).

## 2. Stateful objects

UniFFI requires every object to be `Send + Sync`, so the compiler checks it.
Where there is a `Mutex`, poisoning is ignored (`into_inner`), except the
`UnlockedVault` memo, which uses `expect("not poisoned")`.

| Object | State between calls | Secret? | Mutability | Callables (ctor + methods) | Methods by purpose | Created by |
|---|---|---|---|---|---|---|
| `KeyShare` | P-384 share, Shamir `k_j`, signing-root share, `dealt_k` | Key shares | Immutable; `dealt_k` zeroized on drop | 1+18 | persist (`from_bytes`, `to_bytes`); info (`device_id`, `epoch`, `members`, flags, `signing_epoch`); sealed key and public shares; SSH (`ssh_new_key`, `ssh_public_key`, `ssh_sealed_share`, `ssh_sign`, `ssh_cosign`); unlock (`vault_public_key`, `partial_unlock`) | storage bytes, setup/reshare finalize, enroll, `EmergencyKey.share_for`, restore |
| `SshShare` | signing-root share | Key share | Immutable | 0+5 | info, `public_key`, `sign`, `cosign` | `ssh_open_share` |
| `SshSignSession` | root share, key id, commitment, nonces | Yes | `Mutex<Option<Nonces>>`, one use | 0+2 | `commitment`, `finish` | `ssh_sign` |
| `SetupSession` | dealer polynomials, member list, context | Yes | Immutable | 3+4 | `members`, `dealing`, `share_for`, `finalize` | app, per setup |
| `ReshareSession` | dealer polynomials | Yes | Immutable | 1+2 | `dealing`, `share_for` | app, per reshare |
| `HiddenPicture` | picture key | Yes | Immutable | 3+3 | `bytes`, `seal`, `hide` | app |
| `EmergencyKey` | opened share or picture key | Yes | Immutable | 2+4 | `epoch`, `is_hidden`, `is_key_of`, `share_for` | code text or picture |
| `Vault` | `VaultPublic` | No | Immutable | 2+4 | persist, `seal_entry`, `unlock_challenge`, `unlock` | share, bytes |
| `UnlockedVault` | unlocked vault keys; memo of decrypted activity entries per vault | **Yes, the vault** | `Mutex<HashMap>` memo | 0+19 | entries (`open_entry`, `seal_entry`, `reconcile`, `resolve`); decoy (`create_decoy`, `open_decoy`, `mirror`); activity (5); member saves (2); co-signer (3); code pieces; backup (2) | `Vault.unlock`, `create_vault_unlocked`, `restore_unlock` |
| `ActivityBox` | locked activity box | Sealed data | `Mutex` | 2+2 | persist, `record` | app, bytes |
| `VaultLog` | log of sealed records | Sealed data | `Mutex` | 2+11 | persist, count/version, `add`, summaries, sketches, deltas, `apply` | app, bytes, `open_backup` |
| `QuickKeyMemo` | site point to ECDH answer | **Yes** (slot secrets) | `Mutex<HashMap>`; `clear` and `Drop` wipe | 2+4 | `copy`, `count`, `clear`, `seal`, `open` | app, one per unlocked session |
| `QuickStore` | sealed slots | Sealed data | `Mutex`; `get` clones first so the lock is not held during a biometric prompt | 5+10 | persist, `count`; lookups (`get`, `passkeys`, `find`, `find_with_files`); writes (`put`, `upsert`, `upsert_edit`, `add_decoys`) | app, bytes, rebuild |
| `SessionInitiator` | identity provider, QR, pairing state | Ephemeral keys | `Mutex<Option>`, one use | 1+2 | `qr`, `finish` | app |
| `SessionResponder` | response, pairing state | Ephemeral keys | `Mutex<Option>`, one use | 1+2 | `response`, `complete` | app |
| `SecureSession` | session keys, peer id, code | Yes | `Mutex` (ordered messages) | 0+5 | `purpose`, `peer_identity`, `confirmation_code`, `seal`, `open` | `finish`, `complete` |
| `VaultSlot` | slot key derived through the device key | Yes | Immutable | 2+3 | `tag`, `seal`, `open` | `derive`, `decoy` |

Lifetime: the foreign side owns every object through a `u64` handle. Swift frees
in `deinit`. Kotlin frees on `destroy()` (34 call sites in
`android/vault/.../engine`) or through the JNA cleaner, so an unfreed secret
object lives until garbage collection. `scripts/guard-kotlin-handles.sh`
patches the generated Kotlin because UniFFI does not count an object passed as
an *argument*: destroyed on another thread, its freed handle would reach Rust
and kill the process. A replacement generator has to solve this itself.

Whether vulti-core's own types wipe themselves on drop was not checked.

## 3. Logic versus glue

### lib.rs

Columns: *types* = records, enums, object declarations, `From` conversions,
helpers; *wrap* = exported functions and impls that mostly delegate to
vulti-core; *logic* = protocol, merge and format code that lives only here.
Classification is per top-level item (name list plus script), so a large `impl`
counts wholly on one side (`impl UnlockedVault` and `impl KeyShare` count as
logic though they hold some thin methods). Read the numbers as approximate.

| Section | From line | types | wrap | logic | tests | total |
|---|---|---|---|---|---|---|
| prelude, errors, helpers | 1 | 106 | 22 | 0 | 0 | 128 |
| Credential record | 130 | 27 | 0 | 0 | 0 | 27 |
| passkeys | 155 | 103 | 105 | 0 | 0 | 208 |
| TOTP, code import | 363 | 178 | 91 | 0 | 0 | 269 |
| passwords, quick find | 632 | 89 | 107 | 0 | 0 | 196 |
| Entry, labels, history, items, files | 830 | 371 | 217 | 15 | 0 | 603 |
| URL helpers | 1438 | 0 | 35 | 0 | 0 | 35 |
| key share, SSH share | 1466 | 47 | 24 | 408 | 0 | 479 |
| SSH agent | 1945 | 34 | 110 | 0 | 0 | 144 |
| dealer helpers | 2089 | 0 | 9 | 63 | 0 | 72 |
| vault setup | 2161 | 23 | 0 | 115 | 0 | 138 |
| reshare | 2299 | 9 | 24 | 109 | 0 | 142 |
| emergency key | 2441 | 21 | 330 | 25 | 0 | 376 |
| Vault, UnlockedVault | 2817 | 18 | 64 | 624 | 0 | 706 |
| pending saves, uses/recent/device/decoy records | 3527 | 171 | 37 | 197 | 0 | 405 |
| activity | 3928 | 68 | 101 | 0 | 0 | 169 |
| sharing | 4097 | 30 | 0 | 1078 | 0 | 1108 |
| unsynced note, share and device packages | 5205 | 57 | 0 | 566 | 0 | 623 |
| contents, VaultLog, sync packing | 5831 | 80 | 160 | 0 | 0 | 240 |
| quick tier | 6068 | 27 | 238 | 106 | 0 | 371 |
| pairing | 6439 | 90 | 249 | 22 | 0 | 361 |
| vault slots, QR | 6799 | 30 | 107 | 0 | 0 | 137 |
| backup, restore | 6936 | 60 | 48 | 49 | 0 | 157 |
| tests (inline) | 7096 | 0 | 0 | 0 | 313 | 313 |
| **Total** | | **1639** | **2078** | **3377** | **313** | **7407** |

Other tests: `big_vault_tests.rs` 225, `shared_tests.rs` 2057, `ssh_tests.rs`
437, `v3_tests.rs` 541, `tests/device_package.rs` 475.

**vulti-ffi is not a thin binding.** Roughly 3,400 lines of behaviour are only
here, so replacing UniFFI alone does not let Blood (or anything else) drop this
crate. The logic includes wire formats for shares and dealings (serde JSON),
setup and reshare assembly, `reconcile`'s record filtering and merging, the
decoy `mirror` loop, the sharing record's merge rules, and the share and device
package formats.

### The four side files

| File | Lines | What it does | Depends on | Crypto | Secrets | Pure? |
|---|---|---|---|---|---|---|
| `behind.rs` | 177 (about 66 non-test) | What each device is missing from its sync watermark; which unseen devices to ask about | `DeviceSeen` only (`now` is an argument) | None (tests only) | None | **Yes** |
| `health.rs` | 114 | Converts to and from `vulti_core::health` and `usage`; breach prefixes; change-password URL | vulti-core | SHA-1 inside core | Takes passwords | Yes. All glue; porting it means porting core `health` |
| `ask_first.rs` | 451 | Ask-first bot sharing: splits a member's logins, adds health, builds grants; seals and opens grants | `shared_logins`, `member_share`, `password_health` | Only `seal_login_grant` / `open_login_grant` (RNG, device key) | Passwords, secret keys | All but seal/open |
| `cosigner.rs` | 252 | Co-signer enrollment, unlock partials, proofs | `vulti_core::cosign`, `unlock`, P-384, `KeyShare`, `UnlockedVault`, device key | Yes | Key shares | No (only the 3 id functions) |

### Pure candidates for an early port, ranked

| Rank | Piece | Size | Why / caveat |
|---|---|---|---|
| 1 | `behind.rs` (`of_devices`, `unseen_devices`) | about 66 lines | Integers and strings, no secrets, already tested. `of_devices` is internal: port it with its caller's data |
| 2 | `usage_line`, `second_factor_label` | 28 and 15 lines | String building, no secrets. Good first generator targets |
| 3 | `pending_password` | 24 lines | Pure comparison; handles passwords |
| 4 | `share_kind`, `photo_ids`, `shareable_kinds`, `shared_logins` | about 150 lines | Pure filtering; needs `Entry` across the boundary, so it tests record framing hard |
| 5 | `recent_entry`, `uses_entry`, `device_entry`, `decoy_entry` | about 20 to 25 lines each | Pure record builders, but write JSON into `notes`: bytes must match serde_json |
| 6 | Sharing merge (`SharedNote`, `Mark`, `OwnNote`, `AskNote`, `merge_shared`, `member_share`) | several hundred lines | Largest pure block with no password or RNG use. Highest value, highest risk: JSON round trip and merge determinism across devices |
| 7 | `ask_first` `member_logins`, `running_grants`, `grant_item` | about 250 lines | Pure, but sits on health and sharing: port after them |

`shared_digest` is pure but ends in `vulti_core::share::digest` (a hash).

## 4. Shapes a plain C boundary cannot express

| Shape | Count here | Plain-C equivalent | What the generated wrapper must do to keep call sites unchanged |
|---|---|---|---|
| Long-lived objects (most hold secrets) | 17 objects; 35 callables take one as an argument; 45 return one | `u64` handle: index plus generation in a fixed table, never a pointer; `x_free(handle)` | Keep a class of the same name. Swift `deinit`; Kotlin `AutoCloseable`, `destroy()`, cleaner. Count calls in progress on *arguments too*; `free` waits for them. A stale handle returns an error, never crashes |
| Callbacks (foreign traits) | 2 traits, 4 methods; 21 callables take one (18 `DeviceKeyProvider`, 3 `IdentityKeyProvider`) | Do not call back. Split into *plan* and *finish*: core returns the inputs it needs, the wrapper calls the provider, then passes the answers in | Keep the `protocol`/`interface` in the generated code and run the loop inside the wrapper. See below |
| Errors with payloads | 1 type, 10 variants, 4 with payloads; 141 fallible callables | `i32` status; on error, a framed `{variant, fields}` written to the out buffer (safer than a global "last error"; if last-error is used it must be per thread) | Rebuild `VultiError.X(...)` / `VultiException.X` with the same names, so `catch VultiError.StaleShare` still compiles |
| Nested records | 19 of 62 records contain records | One framed buffer, fields in declared order | Generate the structs/data classes with the same names, mutability, defaults, `Equatable, Hashable` / `copy()`, plus encoders and decoders |
| Optional fields | 21 record fields; 17 optional results, 3 optional arguments | `u8` presence then value | `T?` |
| Maps | 3 record fields; 9 signatures | `u32` count, then key/value pairs | `[K: V]` / `Map<K, V>`. Rust `HashMap` order is random, so do not compare bytes |
| Large byte buffers | 95 callables take, 70 return (files, pictures as RGBA, backups, deltas) | Input: pointer and length, no copy. Output: see "Result size" | `Data` / `ByteArray` |
| Strings | 63 take, 55 return; 142 fields | UTF-8, `u32` length; validate on entry | `String` |
| Enums with data | 5 of 8 | `u32` tag then fields | Swift `enum` with associated values; Kotlin `sealed class` |
| Objects inside records | 4 records | Handle as `u64` in the frame | Wrap each handle in its class on decode; free all of them if decoding fails |
| Panics | UniFFI turns them into `InternalException` | Blood/C side must return a status | Map to the same internal error |

**Result size.** A caller-provided buffer cannot simply be "call again with a
bigger one": many calls are randomised (`seal_*`), one-shot (`finish`,
`complete`) or change state (`VaultLog.apply`). Either the core parks the
oversized result for a `take_result` call, or the schema gives each function a
true upper bound. This needs Blood to keep state between calls, or a
Rust/C shim that does it. **Open question; settle it before writing the
generator.** The same applies to the handle table: whether Blood can hold
global mutable state has not been verified (no toolchain yet, see
`reports/archive/early/phase-0.md`).

**Callbacks in detail.**

| Use | Can it be split? |
|---|---|
| `IdentityKeyProvider.public_key`, `pq_seed` | Yes: they are inputs; pass them as arguments |
| `IdentityKeyProvider.sign` | Two-phase: core returns the transcript, wrapper signs, core finishes. Needs a core API change in `pairing` |
| `DeviceKeyProvider.ecdh`, single (`get`, `open_*`) | Feasible: `quick.rs` derives the point by hash-to-curve from the name, so it is known before the key is used. Needs a core API split |
| `ecdh`, batched (`QuickStore.rebuild*`, thousands of operations) | One *plan* call returns all points, one *finish* takes all answers; the memo becomes the filter for the plan. Changes how approval counting sees the calls (`Quick.kt` `Limited` wraps the provider), so keep the wrapper calling the provider once per point |

A C function pointer with a context is the other option. It depends on Blood
supporting it, which is not the default. Until decided, leave all 21 on UniFFI.

## 5. How the apps consume it

Swift compiles `bindings/swift/vulti_ffi.swift` and links
`VultiFFI.xcframework` into several targets (`apple/project.yml`). Android
(`app`, `vault`) and desktop compile the same `vulti_ffi.kt`; 51 Android and 40
desktop source files mention `uniffi.vulti_ffi`.

| # | Site | Call | Shape |
|---|---|---|---|
| 1 | `apple/Shared/Core/QuickTier.swift:958` | `QuickStore.rebuildWith(key:memo:entries:decoys:)` | callback, object argument, record list |
| 2 | `apple/Shared/Core/Storage.swift:366` | `KeyShare.fromBytes(bytes:)` | secret bytes to handle |
| 3 | `apple/Shared/Core/Unlock.swift:176` | `SessionResponder(qr:identity:allowedPeers:)` | constructor, callback, optional list |
| 4 | `apple/Shared/Core/Unlock.swift:406` | `vault.unlock(publicShares:partials:)` | handle method returning a handle |
| 5 | `apple/Shared/Core/VaultOps.swift:104` | `unlocked.reconcile(vault:log:now:)` | two handles, large nested record out |
| 6 | `apple/Shared/Core/Sharing.swift:217` | `sealSharePackage(memberKey:package:)` | nested record in, bytes out |
| 7 | `apple/Shared/Core/HealthModel.swift:87` | `passwordHealth(entries:now:ranges:usage:)` | non-throwing, list and map in |
| 8 | `android/vault/src/main/java/com/vulti/engine/Engine.kt:418` | `vault.unlock(...)`, catches `VultiException.StaleShare` | typed error |
| 9 | `android/vault/src/main/java/com/vulti/engine/Quick.kt:283` | `QuickStore.fromBytes(it)` | handle constructor |
| 10 | `android/vault/src/main/java/com/vulti/engine/Emergency.kt:105` | `own.partialUnlock(challenge)`, `emergency.partialUnlock(challenge)` | secret partials as bytes |
| 11 | `android/vault/src/main/java/com/vulti/engine/Health.kt:84` | `passwordHealth(entries, now, ranges, usage)` | same as 7 |

**Errors.** Swift: `throws`, with `do/catch VultiError.<Variant>` and `switch`
over variants (`Unlock.swift:407`, `:440`), and `try?` where failure means
"skip" (`Storage.swift:135`). Kotlin: `catch (e: VultiException.<Variant>)`
(`Controller.kt:1208`, `Emergency.kt:40`). Providers throw
`VultiError.DeviceKey` back into the core (`DeviceKeys.swift`).

**Threads.** Every export is synchronous and runs on the caller's thread, and
so do the callbacks: a biometric-gated `ecdh` blocks that thread. Swift has 117
`Task.detached` and 96 `@MainActor` mentions under `apple/`, so calls come both
from the main actor (small ones) and from background tasks (`AppModel.swift`).
Android calls from coroutines and from its own single-thread executors
(`VaultSession.kt:364`, `PictureLink.kt:134`). These are text counts; which
thread each call site runs on was not traced. The generated API must stay
thread-safe.

**Wiping secrets returned to the app.** None found. Searches for
`fill(0`, `resetBytes`, `memset` and `zero(` in `apple/Shared/Core`, the Android
engine and `android/shared` found nothing that clears core results. Desktop has
a `ByteArray.wipe()` helper (`platform/common/Ec.kt:175`); its use on core
results was not traced. Passwords cross as `String`, which cannot be wiped, and
the generated Swift contains no zeroing when it frees its transfer buffers. A
new boundary can do better for one buffer (wipe the out buffer after decoding)
but not for `String` call sites.

## 6. Size and build facts

| Generated file | Lines |
|---|---|
| `vulti_ffi.swift` | 16,990 |
| `vulti_ffiFFI.h` | 4,073 |
| `vulti_ffi.kt` | 21,293 |

| Script | Builds | Targets | Packaging |
|---|---|---|---|
| `build-bindings.sh` | debug library, both bindings (`uniffi-bindgen --library`), handle guard, Swift and Kotlin smoke tests | host | `bindings/{swift,kotlin}` |
| `build-ios.sh` | release static libs | `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `aarch64-apple-darwin`, `x86_64-apple-darwin`, `aarch64-apple-watchos`, `aarch64-apple-watchos-sim`, and `arm64_32-apple-watchos` when `rust-src` is present | `VultiFFI.xcframework`, 5 slices: ios-arm64, ios-arm64 simulator, macOS universal, watchOS (arm64 + arm64_32), watchOS arm64 simulator |
| `build-android.sh` | release via `cargo ndk` | arm64-v8a, armeabi-v7a, x86_64 | `bindings/android/jniLibs`. `vault` ships arm64-v8a and x86_64; `watch` arm64-v8a and armeabi-v7a |
| `build-desktop.sh` | release, host and cross (`cargo zigbuild`) | macOS host, Linux x86_64 and aarch64 (glibc 2.28), Windows x86_64 GNU | `desktop/native/<jna prefix>/` as classpath resources for JNA |

Library sizes in the built copy (unknown build, unstripped `.a`):
`.so` 8.2M (arm64-v8a), 6.3M (armeabi-v7a), 9.0M (x86_64); `.a` 71M per
single-arch iOS/watch-simulator slice, 144M macOS universal, 133M watchOS.
Release profile: `lto = true`. The scripts say nothing about how long binding
generation takes, and it was not timed. The library and `bindings/kotlin` must
come from the same build (UniFFI checksum at startup).

## 7. Recommendation

Write one schema file (`ffi.toml` or JSON) and two generators (Swift, Kotlin).
Move **one function at a time**: remove its `#[uniffi::export]`, add its C
export and schema entry, and generate a function with the same name and
signature in the same module. Both mechanisms live in one library (C symbols
prefixed `vb_`); app code does not change.

Coexistence rules:

1. Records and `VultiError` stay **declared by UniFFI** while any UniFFI
   function uses them; the new generator emits only encoders and decoders for
   them. It takes over the declaration when the last UniFFI user moves. Two
   declarations of `Entry` would not compile.
2. Objects move **whole**: a UniFFI object and a C handle are different
   tables, so an object and every function that takes it move together. Start
   with free functions.
3. Callback functions stay on UniFFI until section 4's question is decided.
4. The schema carries its own checksum export, checked at startup, as UniFFI
   does.

The schema needs only: types (`bool u8 u32 u64 str bytes`, `option<T>`,
`list<T>`, `map<K,V>`), `record` (ordered fields with defaults), `enum`
(variants with fields), `error` (an enum), `handle`, and `fn` (name, args,
result, `fallible`, optional `on = <handle>`, `ctor`, `once`, `max_out`).

C convention:

```
int32_t vb_<name>(const uint8_t *in, size_t in_len,
                  uint8_t *out, size_t out_cap, size_t *out_len);
/* 0 ok; 1 error frame in out; 2 too big: fetch with vb_take_result; 3 internal */
```

All arguments are framed in `in` in declared order (little-endian integers,
`u32` length or count prefixes). Large byte arguments may be passed as an extra
pointer and length. If Blood cannot export `size_t *out_len`, prefix the output
with its length. (`phase-0.md` records Blood's `[u8]` as pointer and length with
an `i32` result, not yet checked against a toolchain.)

### Schema for five real functions

```toml
[record.SealedFile]
fields = [["blob", "bytes"], ["blob_id", "str"], ["key", "str"]]

[handle.KeyShare]
secret = true

# 1. Plain string in and out, fallible. lib.rs:1453
[fn.normalize_host]
args     = [["host", "str"]]
returns  = "str"
fallible = true

# 2. Large bytes in, record with bytes out, randomised. lib.rs:1322
[fn.seal_file]
args     = [["plaintext", "bytes"]]
returns  = "SealedFile"
fallible = true
once     = true          # never re-run to size the buffer

# 3. Map and byte lists in, secret handle out. lib.rs:2424
[fn.reshare_finalize]
args = [
  ["device_id", "u8"],
  ["old_public_shares", "bytes"],
  ["participants", "bytes"],
  ["dealings", "list<bytes>"],
  ["shares_for_me", "map<u8,bytes>"],
]
returns  = "handle<KeyShare>"
fallible = true
once     = true
# Moves only when KeyShare moves (rule 2).

# 4. Nested records both ways, with optionals. lib.rs:780
#    Entry and FoundLogin are declared like SealedFile, e.g.
#    ["totp", "option<Totp>"], ["password_history", "list<PastPassword>", "[]"]
[fn.quick_find_in_entries_ranked]
args     = [["entries", "list<Entry>"], ["recent", "list<str>"], ["query", "str"]]
returns  = "list<FoundLogin>"
fallible = true

# 5. Handle method with a foreign provider, two-phase. lib.rs QuickStore.get
[fn.get]
on       = "QuickStore"
args     = [["key", "provider<DeviceKeyProvider>"], ["host", "str"]]
returns  = "list<Credential>"
fallible = true
[fn.get.provider]
plan   = "vb_quick_store_get_plan"    # (store, host) -> list<bytes> peer points
call   = "ecdh"                       # once per point, in the wrapper
finish = "vb_quick_store_get_finish"  # (store, host, list<bytes> answers)
```

Function 5 keeps `store.get(key:host:)` unchanged for callers, but needs the
plan/finish split in `vulti-core/src/quick.rs`, and is the last kind to move.

**Suggested order:** `second_factor_label` and `usage_line` (prove the
generators), `unseen_devices` (first record list), `normalize_host` (errors),
then `quick_find_in_entries_ranked` (`Entry` framing, checked differentially
against the UniFFI path while both exist). Objects come last, since most are
passed to each other. `VaultSlot` is a reasonable first one (5 callables, never
passed as an argument), once the provider question is settled.
