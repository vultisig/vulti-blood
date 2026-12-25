# Owner's decisions

2026-12-24, late: "for your questions to me - i will go with your
recommendations". The recommendations were the ones in
`reports/rust-core-alignment.md` and in the coordinator's messages:

1. **File and folder order:** one fixed order on every platform (no
   collation crate).
2. **Look-alike usernames** (é as one or two code points): different
   usernames, as Kotlin already treats them; Apple becomes strict.
3. **Unicode hosts / IDNA:** not now (would need a new crate).
4. **Search:** by code point.
5. **A title starting with an invisible space:** filed under its letter.
6. **Agent tools:** the user confirms in the app before the first fill on
   a site the login did not have when it was allowed (`vulti_set_site`,
   `vulti_start_rotation`, `vulti_check_signin`).
7. **`vulti-agent` in Rust:** yes, after the agent tools are in the core.
8. **WebAssembly in the extension:** no. **Watch apps:** nothing new.
9. **Shared hosting:** the core separates customers of shared-hosting
   suffixes (agreed earlier the same day).
10. **Push:** to the public repository, as `vulti-admin`, new branches
    only (agreed earlier; the owner knows it discloses the extension fix).

Not covered by this, still open: everything listed as "needs the owner
and a cryptographer" in `reports/hardening/*.md` and `reports/phase-7/*`.
Those were reports, not recommendations to change code, and no
cryptographic behaviour, format or parameter is to be changed on the
strength of this message.

## 2026-12-25, to the cloud coordinating session

11. **Wipes of secrets returned by value in the Blood ports** (found in
    `blood/seal`, `reports/crypto/seal.md`): "wait for scrub". The ports are
    not reshaped; the fix is the compiler fork's `vulti/scrub`. Each port's
    report states what copies of secrets are left.

12. **Agent tools, confirmed by the owner on 2026-12-25 ("Confirm both
    rules"):** (i) only the user may discard a pending save that a page may
    have received; (ii) `vulti_set_site` asks for confirmation in the app at
    the move. Both may be coded, in all three paths.

13. **Speed (owner, 2026-12-25):** "Don't accept slow modules. Ask for
    optimisations to target rust speed or better." A Blood port with a public
    operation slower than the Rust is not done. How, and what may not change
    for it: `reports/handoff/cloud/BLOOD-SPEED.md`.
