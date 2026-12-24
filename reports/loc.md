# Lines of code

Written by `scripts/loc.sh`, whose header says how lines are split.

## Ported modules: Blood beside Rust

| Module | Rust rev | Rust code | Blood code | Blood / Rust | Extract | Copied | Data | Rust tests | Blood tests | Rust glue | Blood glue |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `behind` | `eabe8e01` | 262 | 250 | 0.95 | 157 | 0 | 0 | 467 | 217 | - | 229 |
| `code_import` | `6fa515bb` | 1236 | 1396 | 1.13 | 0 | 209 | 0 | 32 | 554 | - | 196 |
| `csv` | `3a7e3be2` | 268 | 254 | 0.95 | 0 | 637 | 0 | 375 | 332 | - | 116 |
| `genpass` | `65ca4bde` | 256 | 269 | 1.05 | 0 | 0 | 2054 | 258 | 230 | - | 92 |
| `health` | `d623a180` | 887 | 1115 | 1.26 | 0 | 374 | 2680 | 656 | 472 | - | 171 |
| `idscan` | `76ab7eab` | 1220 | 1504 | 1.23 | 0 | 66 | 201 | 694 | 511 | - | 91 |
| `item` | `778e8406` | 728 | 1057 | 1.45 | 0 | 0 | 98 | 432 | 333 | - | 200 |
| `list_model` | - | - | 1018 | n/a | 0 | 0 | 137 | - | 530 | - | 315 |
| `login_page` | `c9d8299b` | 445 | 580 | 1.30 | 0 | 159 | 0 | 574 | 383 | - | 75 |
| `merge` | `f20e784a` | 412 | 507 | 1.23 | 911 | 0 | 0 | 0 | 474 | - | 145 |
| `password_import` | - | - | 546 | n/a | 0 | 0 | 0 | - | 270 | - | 169 |
| `picture` | `bcfd1b8d` | 644 | 638 | 0.99 | 40 | 0 | 0 | 356 | 326 | - | 290 |
| `picture_gallery` | `b373506d` | 2493 | 2273 | 0.91 | 0 | 413 | 0 | 239 | 204 | - | 284 |
| `picture_key` | `1b34077a` | 1732 | 1578 | 0.91 | 0 | 2670 | 0 | 39 | 252 | - | 673 |
| `totp` | `5c9db351` | 562 | 748 | 1.33 | 0 | 0 | 0 | 436 | 452 | - | 120 |
| `usage` | `f4d743ba` | 320 | 494 | 1.54 | 0 | 0 | 0 | 364 | 337 | 313 | 165 |
| **Total** | | | **14227** | | **1108** | **4528** | **5170** | | | | |

- Rust code: the files the package ports, at that revision: `<module>.rs`; for behind, vulti-ffi's `behind.rs`; for picture, `picture/hidden/{conv,fft,image,par}.rs`; for picture_gallery, `gallery.rs` and `attack.rs`; for picture_key, `embed.rs`, `read.rs` and `hidden/mod.rs`.
- list_model and password_import port the apps' Kotlin and Swift, not Rust: no ratio.
- Extract: ports of parts of other Rust files, not in the ratio. Copied: counted where its owner is. Data: generated tables.
- Helpers standing in for Rust's std and serde are in Blood code.

| Blood file | Lines | Code | Tests | Glue | Code counts as |
|---|---:|---:|---:|---:|---|
| `blood/behind/behind.blood` | 250 | 250 | 0 | 0 | code |
| `blood/behind/behind_tests.blood` | 172 | 0 | 172 | 0 | - |
| `blood/behind/lib.blood` | 157 | 157 | 0 | 0 | extract lib.rs |
| `blood/behind/lib_tests.blood` | 45 | 0 | 45 | 0 | - |
| `blood/behind/seam.blood` | 229 | 0 | 0 | 229 | - |
| `blood/code_import/casing.blood` | 91 | 91 | 0 | 0 | copied idscan |
| `blood/code_import/code_import.blood` | 1061 | 1061 | 0 | 0 | code |
| `blood/code_import/code_import_tests.blood` | 263 | 0 | 263 | 0 | - |
| `blood/code_import/error.blood` | 12 | 12 | 0 | 0 | copied totp |
| `blood/code_import/fixtures_tests.blood` | 97 | 0 | 97 | 0 | - |
| `blood/code_import/fuzz_tests.blood` | 194 | 0 | 194 | 0 | - |
| `blood/code_import/json.blood` | 183 | 183 | 0 | 0 | code |
| `blood/code_import/seam.blood` | 196 | 0 | 0 | 196 | - |
| `blood/code_import/text.blood` | 152 | 152 | 0 | 0 | code |
| `blood/code_import/totp.blood` | 33 | 33 | 0 | 0 | copied totp |
| `blood/code_import/vault.blood` | 73 | 73 | 0 | 0 | copied merge |
| `blood/csv/csv.blood` | 254 | 254 | 0 | 0 | code |
| `blood/csv/csv_tests.blood` | 282 | 0 | 282 | 0 | - |
| `blood/csv/entry.blood` | 390 | 390 | 0 | 0 | copied merge |
| `blood/csv/login_page.blood` | 213 | 213 | 0 | 0 | copied login_page |
| `blood/csv/login_page_tests.blood` | 50 | 0 | 50 | 0 | - |
| `blood/csv/quick.blood` | 34 | 34 | 0 | 0 | copied merge |
| `blood/csv/seam.blood` | 116 | 0 | 0 | 116 | - |
| `blood/genpass/bip39_english.blood` | 2054 | 2054 | 0 | 0 | data |
| `blood/genpass/genpass.blood` | 241 | 241 | 0 | 0 | code |
| `blood/genpass/genpass_tests.blood` | 230 | 0 | 230 | 0 | - |
| `blood/genpass/rng.blood` | 28 | 28 | 0 | 0 | code |
| `blood/genpass/seam.blood` | 92 | 0 | 0 | 92 | - |
| `blood/health/common.blood` | 628 | 628 | 0 | 0 | data |
| `blood/health/genpass.blood` | 106 | 106 | 0 | 0 | copied genpass |
| `blood/health/health.blood` | 941 | 941 | 0 | 0 | code |
| `blood/health/health_tests.blood` | 424 | 0 | 424 | 0 | - |
| `blood/health/helpers_tests.blood` | 48 | 0 | 48 | 0 | - |
| `blood/health/seam.blood` | 171 | 0 | 0 | 171 | - |
| `blood/health/shape.blood` | 154 | 154 | 0 | 0 | code |
| `blood/health/text.blood` | 20 | 20 | 0 | 0 | code |
| `blood/health/usage.blood` | 128 | 128 | 0 | 0 | copied usage |
| `blood/health/vault.blood` | 140 | 140 | 0 | 0 | copied merge |
| `blood/health/words.blood` | 2052 | 2052 | 0 | 0 | data |
| `blood/idscan/casing.blood` | 201 | 201 | 0 | 0 | data |
| `blood/idscan/idscan.blood` | 1328 | 1328 | 0 | 0 | code |
| `blood/idscan/idscan_tests.blood` | 454 | 0 | 454 | 0 | - |
| `blood/idscan/item.blood` | 66 | 66 | 0 | 0 | copied item |
| `blood/idscan/item_tests.blood` | 23 | 0 | 23 | 0 | - |
| `blood/idscan/seam.blood` | 91 | 0 | 0 | 91 | - |
| `blood/idscan/text.blood` | 176 | 176 | 0 | 0 | code |
| `blood/idscan/text_tests.blood` | 34 | 0 | 34 | 0 | - |
| `blood/item/casing.blood` | 98 | 98 | 0 | 0 | data |
| `blood/item/item.blood` | 614 | 614 | 0 | 0 | code |
| `blood/item/item_tests.blood` | 333 | 0 | 333 | 0 | - |
| `blood/item/json.blood` | 279 | 279 | 0 | 0 | code |
| `blood/item/seam.blood` | 200 | 0 | 0 | 200 | - |
| `blood/item/text.blood` | 164 | 164 | 0 | 0 | code |
| `blood/list_model/file_tree.blood` | 179 | 179 | 0 | 0 | code |
| `blood/list_model/file_tree_tests.blood` | 104 | 0 | 104 | 0 | - |
| `blood/list_model/list_model.blood` | 549 | 549 | 0 | 0 | code |
| `blood/list_model/list_model_tests.blood` | 426 | 0 | 426 | 0 | - |
| `blood/list_model/seam.blood` | 315 | 0 | 0 | 315 | - |
| `blood/list_model/tables.blood` | 137 | 137 | 0 | 0 | data |
| `blood/list_model/text.blood` | 290 | 290 | 0 | 0 | code |
| `blood/login_page/health_url.blood` | 21 | 21 | 0 | 0 | copied health |
| `blood/login_page/helpers_tests.blood` | 37 | 0 | 37 | 0 | - |
| `blood/login_page/login_page.blood` | 538 | 538 | 0 | 0 | code |
| `blood/login_page/login_page_tests.blood` | 346 | 0 | 346 | 0 | - |
| `blood/login_page/quick_host.blood` | 138 | 138 | 0 | 0 | copied merge |
| `blood/login_page/seam.blood` | 75 | 0 | 0 | 75 | - |
| `blood/login_page/text.blood` | 42 | 42 | 0 | 0 | code |
| `blood/merge/activity.blood` | 23 | 23 | 0 | 0 | extract activity.rs |
| `blood/merge/entry.blood` | 650 | 650 | 0 | 0 | extract vault.rs |
| `blood/merge/entry_tests.blood` | 57 | 0 | 57 | 0 | - |
| `blood/merge/merge.blood` | 507 | 507 | 0 | 0 | code |
| `blood/merge/merge_tests.blood` | 380 | 0 | 380 | 0 | - |
| `blood/merge/quick.blood` | 238 | 238 | 0 | 0 | extract quick.rs |
| `blood/merge/quick_tests.blood` | 37 | 0 | 37 | 0 | - |
| `blood/merge/seam.blood` | 145 | 0 | 0 | 145 | - |
| `blood/password_import/password_import.blood` | 469 | 469 | 0 | 0 | code |
| `blood/password_import/password_import_tests.blood` | 242 | 0 | 242 | 0 | - |
| `blood/password_import/seam.blood` | 169 | 0 | 0 | 169 | - |
| `blood/password_import/text.blood` | 77 | 77 | 0 | 0 | code |
| `blood/password_import/text_tests.blood` | 28 | 0 | 28 | 0 | - |
| `blood/picture/conv.blood` | 86 | 86 | 0 | 0 | code |
| `blood/picture/conv_tests.blood` | 25 | 0 | 25 | 0 | - |
| `blood/picture/fft.blood` | 179 | 179 | 0 | 0 | code |
| `blood/picture/fft_tests.blood` | 123 | 0 | 123 | 0 | - |
| `blood/picture/image.blood` | 303 | 303 | 0 | 0 | code |
| `blood/picture/image_tests.blood` | 130 | 0 | 130 | 0 | - |
| `blood/picture/libm.blood` | 15 | 15 | 0 | 0 | code |
| `blood/picture/par.blood` | 55 | 55 | 0 | 0 | code |
| `blood/picture/par_tests.blood` | 37 | 0 | 37 | 0 | - |
| `blood/picture/rng.blood` | 40 | 40 | 0 | 0 | extract picture/mod.rs |
| `blood/picture/rng_tests.blood` | 11 | 0 | 11 | 0 | - |
| `blood/picture/seam.blood` | 265 | 0 | 0 | 265 | - |
| `blood/picture/tools/tasks-forward.blood` | 25 | 0 | 0 | 25 | - |
| `blood/picture_gallery/attack.blood` | 345 | 345 | 0 | 0 | code |
| `blood/picture_gallery/attack_tests.blood` | 99 | 0 | 99 | 0 | - |
| `blood/picture_gallery/base/image.blood` | 303 | 303 | 0 | 0 | copied picture |
| `blood/picture_gallery/base/libm.blood` | 15 | 15 | 0 | 0 | copied picture |
| `blood/picture_gallery/base/par.blood` | 55 | 55 | 0 | 0 | copied picture |
| `blood/picture_gallery/base/rng.blood` | 40 | 40 | 0 | 0 | copied picture |
| `blood/picture_gallery/gallery.blood` | 1911 | 1911 | 0 | 0 | code |
| `blood/picture_gallery/gallery_tests.blood` | 105 | 0 | 105 | 0 | - |
| `blood/picture_gallery/libmf.blood` | 17 | 17 | 0 | 0 | code |
| `blood/picture_gallery/seam.blood` | 284 | 0 | 0 | 284 | - |
| `blood/picture_key/base/conv.blood` | 86 | 86 | 0 | 0 | copied picture |
| `blood/picture_key/base/fft.blood` | 179 | 179 | 0 | 0 | copied picture |
| `blood/picture_key/base/image.blood` | 303 | 303 | 0 | 0 | copied picture |
| `blood/picture_key/base/libm.blood` | 15 | 15 | 0 | 0 | copied picture |
| `blood/picture_key/base/par.blood` | 55 | 55 | 0 | 0 | copied picture |
| `blood/picture_key/base/rng.blood` | 40 | 40 | 0 | 0 | copied picture |
| `blood/picture_key/embed.blood` | 184 | 184 | 0 | 0 | code |
| `blood/picture_key/gallery/attack.blood` | 328 | 328 | 0 | 0 | copied picture_gallery |
| `blood/picture_key/gallery/gallery.blood` | 1617 | 1617 | 0 | 0 | copied picture_gallery |
| `blood/picture_key/gallery/libmf.blood` | 47 | 47 | 0 | 0 | copied picture_gallery |
| `blood/picture_key/mod.blood` | 306 | 306 | 0 | 0 | code |
| `blood/picture_key/mod_tests.blood` | 183 | 0 | 183 | 0 | - |
| `blood/picture_key/read.blood` | 1088 | 1088 | 0 | 0 | code |
| `blood/picture_key/read_tests.blood` | 69 | 0 | 69 | 0 | - |
| `blood/picture_key/seam.blood` | 673 | 0 | 0 | 673 | - |
| `blood/totp/crypto_tests.blood` | 72 | 0 | 72 | 0 | - |
| `blood/totp/error.blood` | 14 | 14 | 0 | 0 | code |
| `blood/totp/seam.blood` | 120 | 0 | 0 | 120 | - |
| `blood/totp/text.blood` | 37 | 37 | 0 | 0 | code |
| `blood/totp/text_tests.blood` | 20 | 0 | 20 | 0 | - |
| `blood/totp/totp.blood` | 490 | 490 | 0 | 0 | code |
| `blood/totp/totp_json.blood` | 207 | 207 | 0 | 0 | code |
| `blood/totp/totp_json_tests.blood` | 73 | 0 | 73 | 0 | - |
| `blood/totp/totp_tests.blood` | 287 | 0 | 287 | 0 | - |
| `blood/usage/seam.blood` | 128 | 0 | 0 | 128 | - |
| `blood/usage/tools/checker-false-refusal.blood` | 37 | 0 | 0 | 37 | - |
| `blood/usage/usage.blood` | 494 | 494 | 0 | 0 | code |
| `blood/usage/usage_tests.blood` | 337 | 0 | 337 | 0 | - |

## vulti-core/src by tier

All at `f4d743baa0a32152b3b5b44be741cd1b16d13138` (2026-12-24, Use history: a record whose start could not be read gets one again at its next use), the pin of `harness/`.

| Module | Lines | Code | In-file tests |
|---|---:|---:|---:|
| **Tier 1: plain logic, no crypto library** | | | |
| `idscan` | 1308 | 1022 | 286 |
| `item` | 834 | 566 | 268 |
| `usage` | 684 | 320 | 364 |
| `code_import` | 643 | 611 | 32 |
| `login_page` | 412 | 208 | 204 |
| `merge` | 258 | 258 | 0 |
| `csv` | 234 | 106 | 128 |
| `error` | 75 | 75 | 0 |
| *Subtotal* | *4448* | *3166* | *1282* |
| **Tier 1b: the picture key's signal processing** | | | |
| `picture/hidden/gallery` | 1829 | 1829 | 0 |
| `picture/hidden/read` | 977 | 977 | 0 |
| `picture/hidden/tests` | 472 | 0 | 472 |
| `picture/hidden/attack` | 320 | 320 | 0 |
| `picture/hidden/fft` | 277 | 173 | 104 |
| `picture/hidden/mod` | 259 | 259 | 0 |
| `picture/hidden/image` | 228 | 228 | 0 |
| `picture/hidden/embed` | 214 | 214 | 0 |
| `picture/hidden/conv` | 91 | 63 | 28 |
| `picture/hidden/par` | 62 | 62 | 0 |
| `picture/mod` | 41 | 41 | 0 |
| *Subtotal* | *4770* | *4166* | *604* |
| **Tier 2: needs only hashes or randomness** | | | |
| `health` | 847 | 613 | 234 |
| `totp` | 555 | 409 | 146 |
| `genpass` | 339 | 211 | 128 |
| *Subtotal* | *1741* | *1233* | *508* |
| **Tier 3: storage and protocol built on crypto calls** | | | |
| `sync` | 1793 | 1793 | 0 |
| `quick` | 1166 | 1166 | 0 |
| `activity` | 838 | 838 | 0 |
| `passkey` | 627 | 456 | 171 |
| `ssh` | 613 | 421 | 192 |
| `backup` | 323 | 323 | 0 |
| `vaults` | 231 | 231 | 0 |
| `device` | 159 | 159 | 0 |
| `share` | 153 | 153 | 0 |
| `blob` | 130 | 130 | 0 |
| *Subtotal* | *6033* | *5670* | *363* |
| **Tier 4: the cryptography itself** | | | |
| `vault` | 932 | 932 | 0 |
| `emergency` | 759 | 725 | 34 |
| `pairing` | 747 | 747 | 0 |
| `sharing` | 463 | 463 | 0 |
| `frost` | 325 | 325 | 0 |
| `cosign` | 287 | 287 | 0 |
| `group` | 235 | 235 | 0 |
| `seal3` | 230 | 230 | 0 |
| `vault3` | 207 | 207 | 0 |
| `pq_share` | 156 | 129 | 27 |
| `unlock` | 124 | 124 | 0 |
| `pq_identity` | 121 | 121 | 0 |
| `seal` | 118 | 118 | 0 |
| `rng` | 31 | 31 | 0 |
| *Subtotal* | *4735* | *4674* | *61* |
| **Other: the crate root** | | | |
| `lib` | 70 | 70 | 0 |
| *Subtotal* | *70* | *70* | *0* |
| **Total (Rust files)** | **21797** | **18979** | **2818** |

Data files in `src`, not counted above:

- `words/bip39-english.txt`: 2048 lines

## The rest of the workspace

| Part | Files | Lines | Code | Tests |
|---|---:|---:|---:|---:|
| `vulti-core/tests` | 31 | 11368 | 0 | 11368 |
| `vulti-ffi/src` | 10 | 11664 | 7981 | 3683 |
| `vulti-ffi/tests` | 1 | 475 | 0 | 475 |
| `vulti-net` | 4 | 704 | 704 | 0 |
| `vulti-relay` | 1 | 474 | 337 | 137 |
| `vulti-host` | 1 | 226 | 226 | 0 |
