# Hardening of `device`

Fixed first in the Rust, on Vulti's branch `harden-small3` (from 336499a, last
commit `11be36880d641294fcc551c5f0a9710c4d901ddf`). `harness/device` compares
with `3f6bfc16`, as the other harnesses do. Tests are in `crates/vulti-core/tests/device.rs`; each failed before
its commit.

| # | What was wrong | Showed it | Rule now | Commit | Test |
|---|---|---|---|---|---|
| 1 | A card without a number was sent, title and holder and all, though no quick store has such a card | a card with `cardholder` only | Not sent | a3bfdab | `a_card_without_a_number_stays_home` |
| 2 | An entry with an item and a file lost the file, so the locked device could not find it by its label, and the sender's own store could | a Wi-Fi network with a file | Both are kept | 2bacee1 | `an_item_with_a_file_keeps_both` |
| 3 | A file's folder was in the view, though the module says label and name only | a file in `Taxes/2025` | Left out | 122c800 | `a_files_folder_stays_home` |

Compatible: the package's format is the same, and either version opens and
rebuilds from the other's. What changes is only what is put in.

Against the unhardened 336499a the three are the only differences: of 20,000
random views 4,057 differ, and none once cards have a number, items have no file
and files no folder.

Not this module's, not changed: `vulti-ffi` turns the view into its own
`DeviceEntryNote`, which has no `alt_hosts`. The view keeps a login's alternate
sites "so the device's store finds it on them too", and there they are lost: a
locked device that rebuilt from a package does not find the login on them.
(Read in `crates/vulti-ffi/src/lib.rs`, not run.)

`entry.blood`, `quick.blood` and `sjson.blood` are copies (scripts/sync-cryp.sh);
their hardening is in blood/merge and blood/sjson.

The caller wipes packages, entries and `out`. What the library copies out of an
entry it wipes: 0 copies left, for eight kinds of secret, short and long, with
escapes, and when an entry or a domain is refused half-way.
