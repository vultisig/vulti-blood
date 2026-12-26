# Step 2: codes from an authenticator app, and the CSV of all logins

5 calls: `isCodeTransfer`, `parseCodeTransfer`, `parseCodeExport`, `planCodeImport` over `blood/code_import`, `blood/sites` and `blood/psl`; `loginsCsv` over `blood/csv`. All at 3f6bfc16.
`mac/blood-ffi/codes.blood`, `schema/13-codes.toml`, `broken/codes.txt`, `mac/differential/src/codes.rs`. Swift generated, never compiled.

`mac/differential/run.sh 1 codes`: 30,072 and 30,109 cases for seeds 1 and 2 (7,459 and 7,471 damaged arguments), on Blood's own back end and on clang: **0 wrong, 0 traps.** In that run 6 of 7
broken copies were caught and one did not build (the edit was no valid Blood); mended and run alone, it is caught too, in 3,566 cases. (This line first said 7 of 7, before the result was read.) Deepest stack 18 KiB of 512.

- The inputs are the ones of `vectors/code_import.jsonl`, each as it is and damaged (a byte, a cut, two together); the answers are vulti-ffi's, not the file's.
- `ImportedCodes` says nothing of how many parts of a transfer are missing: vulti-ffi leaves that out too.
- A shared login's "the owner has the code" goes to `loginsCsv` as the marker code, as in the Rust.
- Not checked: speed, arm64, what is left in memory after a call. The frame of the CSV and the entries read are wiped; inside the ports it is as their reports say.

For the owner: nothing.
