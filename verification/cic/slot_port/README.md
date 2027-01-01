# Slot save decisions: hand projections of Swift and Blood

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Flag projections written by hand in `stage.py` for both sides. From the sources: `may_run` (cut from `patient.blood`) and the newer-share comparison (from `Storage.swift` and `stored.blood`, with scalars substituted). Two Swift and seven Blood files are pinned by SHA-256; substrings must occur in order.
- **Shows:** For four pairs the two projections return the same value on all flags. For ten pairs they differ exactly on the stated flags; the README lists those ten differences.
- **Assumes:** That each projection says what its program does. The history theorem assumes that both sequences obey the same one-step rule (the two rules are the same text) on the same inputs from the same start, with the same vault; that is its conclusion for one step.
- **Does not show:** That Swift and Blood saves give the same slot contents or epochs, that writers are kept apart, crash behaviour, or whether any listed difference can be reached. Blood refuses an image that does not read back as what it was made of (`Stored.reads_back`); Swift has no such step, and no pair here compares it.
<!-- scope:end -->

[Staging](stage.py) reads Vulti Swift Storage and VaultOps at
`3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`, checked against the vault and
emergency harness pins. [Hashes](sources.sha256) cover the full reference
and Blood source files. The worker's `may_run` function is copied verbatim.
The two newer-share comparisons are extracted with scalar substitutions.
Other control flow is manually projected after checking ordered source
fragments. The kernel checks properties of the projections. Whether they match the programs is a matter of reading. Connecting them to the complete programs is a review step.

## Arbitrary-length serialized histories

[history.proof](history.proof) shows that from any equal observed epochs the
Swift and Blood epochs remain equal at every finite distance, given both
one-step postconditions and shared input traces. At each step the caller may
be a different writer with any proposed epoch, including a stale one. Either
the old image remains visible or the installed epoch is the greater of the
proposal and the old epoch. The rule compares the **share epoch** only.
A tie can replace other data. The local log is saved even if the disk
supplies the share and roster.

This applies to ordinary save of a readable, existing slot for the same
vault, with synchronized proposals and whole-image installation outcomes.
It assumes successful lock admission, no mark shortcut, and serialization
around the comparison and write. Swift's NSLock is on a store instance.
Blood's Folder and Two route slot writers to an exclusive slots.lock file.
Neither actual scheduling nor cross-process exclusion is proved. The
history excludes recreation, presealed writes and independent paths such
as rename. See also the [local storage suite](../storage/README.md).

## Which outcomes agree

Each `same_*` function compares the reference and port projections, with
nonzero flags representing true. A proved contract can require false on
particular inputs. The following distinctions describe the projections,
without assuming every input state is reachable.

| Comparison | Result |
| --- | --- |
| epoch | Equal under the history assumptions above. |
| callback | After Swift has acquired its in-process lock, its callback runs. Blood skips the slot callback if root preparation (the folder must stand, since cf290c91), opening the sentinel or exclusive locking fails. The direct worker predicate separately requires a held response for slots. |
| candidate | Confirmed absence selects local, a slot that loads selects disk only when preferred. On a read or load failure Swift falls back to local. Blood aborts, with one exception since b3ae493f: for a slot that its seal does not open, a decoy made anew takes local too. So they differ on every failure but that one. And since 78cea190, when the slot loads and holds another vault and the saver is no decoy, Blood refuses the save where Swift takes local. This concerns newer-share lookup during save, without a cached mark. |
| identity | For a strictly newer share, different decisions occur exactly when share public-key equality differs from serialized vault equality. The proof does not assume these identities are interchangeable. |
| acknowledge | Given a single changed file, otherwise successful work and matched write outcomes, only Blood additionally requires directory settlement. A rejected result does not imply rollback. |
| interleaving | For a matching companion at a common prepared epoch, a successful installation differs exactly when the slot epoch at lock acquisition is higher. |
| keep_previous | Both retain the previous share on rotation only in a real vault with other devices pending and a strict epoch increase. |
| rotate_attempt | A companion load that throws prevents Blood's real save attempt, unless the companion is damaged (its seal does not open it): since b3ae493f that is as none. Swift tries the real save first in every case. Decoy sessions do neither. A missing file is distinct from a thrown load; since 78cea190 a companion's file that cannot be read is a thrown load on the Blood side. |
| confirmed | The local pending set changes when it exists and confirmation includes all devices or overlaps pending devices. This compares successful parsing and membership, excluding reloads and epoch selection by callers. |
| rename_copy | Both skip copying in decoy mode and on identical slot tags. |
| unlink_attempt | Given the same rename authorization and destination observation, only Blood attempts deletion when the old file is already absent. This compares attempts. Swift checks existence, Blood reads the destination, and their error behavior may also differ. |
| backup_marker | When a newer share is selected Swift takes backup metadata from memory, Blood from disk via keys.others. This compares provenance even when values coincide. |
| flag | Swift copies a newer slot's flags unchanged. Blood filters out a present flag for a decoy or a mismatched epoch. Otherwise both require a current flag for a real vault. |
| prior_field | On a local save Swift checks the previous share really is older. Blood forwards the previously parsed raw field. Presence differs for a supplied non-older prior field. Both copy the disk field when disk is selected. |

## Interleaving outside the theorem

Swift DecoyOps.keep calls save, which consults newerInSlot under io.
Blood Open.mirrored calls d.sealed in the first half of a save (Open.ready);
the second half (Open.write, then Open.round) hands the sealed image to
saved_with. In a save of the app the window takes a turn between the two.
Open.keep_decoy passes its image to write_all. The critical section then
writes the supplied companion bytes without rechecking its epoch. If both start with epoch 7 and another writer publishes epoch 9
in the gap, the projected Blood write restores 7 while Swift keeps 9.
This conditional result leaves open whether the application permits this
schedule. It assumes the same vault, a readable intervening image, no
other writer after the comparison, and successful writes. There is no
claim of an observed live race, an atomic multi-slot transaction, crash
recovery, authenticated decoding, or a native compiler proof.

## Reproduction

Run `verification/cic/slot_port/run.sh "$producer" . --check` from the
project root. VULTI_RUST names the upstream clone. Use `--record`
for fresh bundles, names, locks and logs, and `--replay` for the stock
checker alone. Replay does not inspect source files.
