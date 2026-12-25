# Shared brief: experimental cryptography in Blood, tested against Rust

You are writing an experimental cryptographic primitive in the Blood language (pre-alpha, v0.0.22, compiler at ~/.blood/bin/blood) and testing it byte-for-byte against the Rust libraries the Vulti core uses. Nothing here ships; the experiment is to learn whether Blood can carry this code.

## Rules
FIRST read /private/tmp/claude-501/s/599319929471/scratchpad/RULES.md and follow it: never push, no downloads or installs, no network at all, never modify /Users/dev/Dev/Vulti/vulti or anything under /Users/dev/Dev/Vulti/worktrees (READ only), every git command as `git -C <abs path>`, never launch the real apps, never touch the real vault/keychain/~/.ssh, never use mcp__vulti__* tools, never print secrets.
ONE EXCEPTION, given by the owner for this experiment: RULES.md says agents never write a cryptographic primitive. Here you do, but only in the new folders named in your task; you change no existing cryptographic code, format or parameter anywhere.
- Work only in /Users/dev/Dev/Vulti/vulti-blood, only in the NEW directories your task names. Other agents are working in this repo now: do NOT edit the root Cargo.toml, Cargo.lock, workspace files, or any existing file or another agent's folder. Do NOT commit anything.
- The Rust harness is a standalone crate: its Cargo.toml has its own empty `[workspace]` table; build with `cargo --offline` only, with crates from the local cargo cache at the versions in /Users/dev/Dev/Vulti/worktrees/align-core/Cargo.lock. If an offline build cannot resolve, stop and report; do not fetch.
- Put build output under /Users/dev/Dev/Vulti/vulti-blood/target/m-<yourname>. `blood test` leaves a ~100 MB compiler store at `<package>/.blood`: add a `.gitignore` in your package folder that ignores `.blood/`.

## How to find things
- Std API: from inside a Blood package dir, `~/.blood/bin/blood map std.crypto --file std/crypto/<file>.blood --kind fn --sig --all` (files: aead aes aes_gcm argon2 blake2b chacha20_poly1305 ct ed25519 hkdf hmac sha1 sha256 sha3 sha512 x25519 secret), `blood show <sym>`, `blood guide std|bytes|ffi|testing|traps|perf|ownership`. Note std.crypto's ed25519 exposes only keygen/sign/verify: no field, scalar or point arithmetic. `std.crypto.ct_*` has constant-time select/compare/carry helpers; `std.u64.Wide` exists for 128-bit products.
- A finished example of exactly this kind of work, to copy the mechanics from (C exports, static linking into a Rust test binary, build script, differential test, bench, report layout): /Users/dev/Dev/Vulti/vulti-blood/blood/xchacha/, /Users/dev/Dev/Vulti/vulti-blood/harness-xchacha/, /Users/dev/Dev/Vulti/vulti-blood/reports/crypto/xchacha.md. Read them first. Another in progress: blood/mlkem/.
- Known Blood traps from that work: `try f() catch {…}` is rejected, write `try { f()? } catch {…}`; a trapped export returns 0, so the harness must read `blood_last_trap_code()` after calls; with a `.a` and `.dylib` in one folder the linker picks the dylib, keep them apart; traps skip `defer`, so wipes are not guaranteed on a trap; the compiler may keep secrets in registers that cannot be wiped; `blood build --emit ir` refused a library package (disassemble the release static library instead, e.g. `otool -tv` / `objdump -d`).

## Constant time (the main thing this experiment is to learn)
No branch, array index, table lookup, division, `%`, or early exit that depends on secret data. Use masks and the ct helpers. Variable-time code is allowed only where every input is public (e.g. signature verification), and you mark it so in the source. Wipe secrets before memory is returned. Then PROVE what you can: disassemble the optimized arm64 library, and for each secret-handling function report conditional branches, udiv/sdiv, and loads indexed by secret values, saying which are on public data. If Blood has a local constant-time checker (`blood test --help`, `--guard`, anything ctgrind-like), use it. Say plainly what you checked and what you could not.

## Testing
- Blood tests in the package: published known-answer vectors (use vector files already on disk in the cached crate sources under ~/.cargo/registry/src/*/ where they exist; vectors typed from memory must be cross-checked against the Rust crate in the harness before you trust them), edge cases, malformed inputs refused.
- Differential harness against the Rust crate, deterministic seeded RNG so failures replay, at least the case counts your task names, exact byte equality. Report mismatches as 0 or list them.
- Prove the harness can fail: build 2-3 deliberately broken copies in your scratch folder (not in the repo) and show each is caught.
- Speed (release, median of several runs, same machine, Blood vs Rust) and added binary size.

## Report
Write `reports/crypto/<yourname>.md` (plain language, result first) and hand back: what was written (files, line counts), test counts, differential numbers, constant-time findings, speed table, compiler bugs or std gaps hit, what you could not verify, and your judgement of fitness to stand in for the Rust library inside the experiment (never production). Report failures and unfinished parts as such; do not soften. If the whole scope does not fit, finish and fully test a smaller part rather than leaving everything half done, and say exactly where you stopped.
