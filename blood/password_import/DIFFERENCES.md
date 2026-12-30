# Password import: what this is a port of

vulti-core's `password_import.rs` at `3f6bfc16`, and of `sites.rs` what it calls
(`sites.blood`). `harness/password_import` compares the two directly.

It was first a port of the apps' own importers (`PasswordImport.kt` and
`PasswordImport.swift`, before the core had one), and keeps their order. The core
and those apps part on the site rule alone, as decided in
`reports/alignment/sites.md`; `harness/password_import/src/bin/apps.rs` counts it.

## Not in the port, asked of the caller

- **The Public Suffix List**: the caller gives `sites::site_of_login` of each
  host. From that answer the port knows whether a host has the same site without
  its `www.` (`sites.blood`, `without_www`): it does when the site is shorter
  than the host, and when neither is a host at all.
- **One-time codes**: `parse_otpauth` or `Totp::from_secret` of each line `ask`
  gives, and `Totp::from_secret` of the codes in the vault.
- **The login page**: `normalize_login_url` of the `page` and `host` given.
- **Random bytes**: 16 for each row. The Rust draws them for new logins only; the
  k-th new login has the k-th 16 here too.

The caller leaves files and deleted entries out of the vault it gives.

## Of an exchange's rows

The Rust never says "no row has a password" of them, nor refuses them as empty;
`plan` says both of any rows, and the caller of an exchange does not look.
