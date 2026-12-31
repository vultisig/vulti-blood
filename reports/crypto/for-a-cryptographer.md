# For a cryptographer to read

One list, so that nothing is looked for when a person is found. No cryptographer has read any of the Blood code. Each row says what is asked, not that something is wrong.

| What | Where | The question |
|---|---|---|
| The core as a whole | `blood/`, compared with the Rust by numbers only (`reports/crypto/`, `reports/fork/move-0.0.27/`) | A reading by a person; the numbers prove the same results, not that a design is right |
| Iroh's direct ways: the path number in the nonce, as iroh 1.7.0 has it | `path-nonce.md` of the iroh session (on its branch until iroh direct lands) | Is our reading of it right? Off in release builds until answered (decision 95) |
| Linux: the session with the desktop's keyring, our own code written anew on 31 December for its licence; the group, HKDF and cipher are the desktop service's | `vulti-wip/keyring-session` a26baa41f | A reading. Read by two sessions; 0 wrong against OpenSSL; planted faults and leaks found |
| 32-bit ARM: time that does not follow a secret | `reports/fork/move-0.0.27/targets.md` | Looked at by one session under an emulator, not on a watch |
| A P-384 build for speed in the browser, a third less time | not built | Would it be worth its proof anew? |
