<p align="center"><img src="site/logo.png" alt="Vulti" width="96"></p>

# Vulti

[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue?style=flat-square)](LICENSE)

A password manager with no account, no hosted vault and no master password.
Your devices keep encrypted copies and sync with one another, directly or
through relays that carry only encrypted traffic.

It stores logins, passkeys, one-time codes, cards, IDs, files, photos,
Wi-Fi networks, notes and SSH keys.
The [site](https://vulti.org) and its [guide](https://vulti.org/docs.html)
say how it works.

**Not independently audited.** No outside cryptographer has reviewed this
app, its cryptography or the language it is written in.

## Versions

| Version | Written in | Where |
|---|---|---|
| 27 and later | [Blood](https://blood-lang.org), with thin Swift, Kotlin and C shells | This branch |
| 26.9 and earlier | Rust, Swift and Kotlin | Tags `v26.6` to `v26.9` |

The stores and the [releases page](https://github.com/vultisig/vulti/releases)
carry 26.9 until a 27 version is published there. The site, the guide and
most of `docs/` still describe 26.9.

Platforms: Mac, iPhone, Apple Watch, Android, Wear OS, Windows, Linux,
browser extensions and a wasm app. What is tested on each is in the
[ledger](reports/ledger.md).

## Layout

| Folder | What it holds |
|---|---|
| `blood/` | The core, the network and the interface, in Blood |
| `mac/`, `ios/`, `watch/`, `android/`, `wear/`, `windows/`, `linux/`, `web-demo/` | Each platform's shell and packaging |
| `release/` | Release builds: start at [release/README.md](release/README.md) |
| `checks/`, `scripts/` | Tests and tools |
| `harness*/`, `seam/`, `vectors/` | Comparisons of each module with the Rust original |
| `verification/` | [What has been proven, and what has not](verification/PORTS.md) |
| `site/`, `landing/`, `i18n/` | vulti.org, and its words in every language |
| `docs/` | Design, protocol, audits and store listings |
| `reports/` | Decisions, measurements and the work's history |

## Building and testing

The compiler is pinned in [release/pins](release/pins), and
`checks/ci/tools.sh` builds it from
[our fork of Blood](https://github.com/vultisig/blood). Release builds are in
[release/README.md](release/README.md). The comparison with the Rust
original, about 32 minutes and 5 GB on 4 cores:

```bash
scripts/check.sh
```

`--slow` adds the longer tests. [PORTING.md](PORTING.md) says how a module
is ported and measured.

## Security

Please report problems privately: see [SECURITY.md](SECURITY.md).

## Licence

Apache 2.0, see [LICENSE](LICENSE). Some files come from other projects
under their own licences, listed in [NOTICE](NOTICE).
