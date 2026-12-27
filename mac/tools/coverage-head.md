# Which of those calls Blood can answer

vultisig/vulti `3f6bfc16` against `blood/` at `14dbf4c`, 2026-12-26. **By reading both sources**; for what was compared by running, see
each module's report. That a call is "covered" says an export does the work, not that the app could use it as it is.

**Read this first**

- **No call in the table keeps an object.** Every export takes its state as bytes and gives it back. That is a design question of its own
  (`interface-design.md`), so it is not counted against a call here.
- **The Public Suffix List is in no Blood file.** The ports ask the host for it. Without the Rust, something else has to hold it.
- **Six ports are behind the Rust at this commit.** Their harnesses compare them with commits from before `align-core`.
  - *Shown by running* (`first-pass.md`): `totp` takes a Steam link the Rust refuses; `health` words a time, reads use records and judges a
    host by older rules.
  - *By reading*: `password_import` has the old site rule: from `bank.com/?next=https://evil.com` it takes `evil.com`, the Rust
    `bank.com`. `list_model` files a title that starts with a line break under `#`, the Rust under its letter, and says `FILE` for a file
    with no type where the Rust gives no text. `login_page` and `code_import` find a login's site by the older rule.
- **Agent tools** (`agent_tools.rs`) are not in `align-core`. Only the ask-first grants are.
- **tailcat** is not in vulti-ffi; Blood's is `blood/net`. **iroh** (`vulti-net`) is not in vulti-ffi either and is not in the Blood apps (`reports/net/without-iroh.md`).

**Status.** *Covered*: one export does it; converting records is allowed. *Export missing*: all the logic is in Blood, no single export
does it. *Logic missing*: some of it is in no Blood file. *Glue*: no logic. The worst that applies counts.
