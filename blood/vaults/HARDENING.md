# Hardening of `vaults`

Read against `crates/vulti-core/src/vaults.rs` at 336499a. No change was needed:
lengths are checked before they are used, the padded state is wiped on every
path (`tests/small_wipe.rs`, `a_vaults_state_is_not_left_behind`, passed on the
code as it was), and nothing prints a slot. `harness-vaults` is pinned to
`harden-small3` (`11be36880d641294fcc551c5f0a9710c4d901ddf`), whose `vaults.rs`
is the pin's. Against 336499a itself: 0 differences in 423 vectors and 5,000
random cases.

Blood only: a slot's key is a handle, which `derive` gives and the caller
releases when the vault locks. A trap between the two leaves the handle to
vc_release_since (seam/crypto.h).

## What a change of toolchain could break

A vault's name is lower-cased and trimmed by Unicode's rules, and the result is
hashed into the slot's place and key. A character that a later Unicode version
lower-cases differently gives another slot, and the vault seems gone. In Rust
this is the standard library's table, which changes with the compiler; in Blood
it is `tables.blood`, which does not change by itself. All 1,112,064 characters,
alone and in five surroundings (6,672,384 names), are the same in both today,
with rustc 1.100.0. The test (`every_character_is_normalised_as_rust_does`) says
so when a new compiler differs. Nothing in Vulti would.

The rest is for the owner: reports/phase-6/seam.md.
