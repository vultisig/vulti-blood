# Hardening of `blob`

Fixed first in the Rust, on Vulti's branch `harden-small3` (from 336499a, last
commit `11be36880d641294fcc551c5f0a9710c4d901ddf`, which `harness/blob` is
pinned to). Each test failed before its commit.

| # | What was wrong | Showed it | Rule now | Commit | Test |
|---|---|---|---|---|---|
| 1 | `{:?}` of a `FileRef` printed the file's key | `format!("{f:?}")` | All but the key | 334aefc | `tests/folders.rs`, `a_printed_file_reference_does_not_show_its_key` |
| 2 | A blob whose length is not the entry's `size` was decrypted, then refused, and the plaintext stayed in freed memory | an entry with `size` one more | Refused before decrypting, with the same error (`Decrypt`). A key with bad digits (`Malformed`) is still found first | 77e6396 | `tests/small_wipe.rs`, `a_file_of_another_length_is_not_left_decrypted` |
| 3 | Half a key that turned out not to be one stayed on the stack | `key` with 63 good digits | Wiped | 77e6396 | read, not measured |

Compatible: no format and no answer changed. Against the unhardened 336499a, the
333 vectors and 5,000 random cases have 0 differences.

Blood only: the key's bytes are never in Blood's memory. It is a handle; its hex
digits go from Rust straight into the caller's buffer.

Read and left alone: the largest file is checked on both ways in; an id is
checked (`is_blob_id`) before it names a file; `folder_path` drops `..`, but
leaves `\` and control characters. It is a folder shown in the app, not a path
on disk.

The caller wipes the file, the entry's key digits and `out`. The digits of the
key are left at one place on the stack by a seal (measured; none off it).
