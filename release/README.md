# Release builds

One command per platform makes, from a clean checkout, the package the owner signs and uploads. Nothing here signs
for distribution, notarizes, uploads or publishes: those steps are the owner's, in
`reports/production/release-steps.md`. Nothing here says the apps are ready: that is the ledger's to say.

    sh release/build.sh linux-amd64 /somewhere/new

| File | What it is |
|---|---|
| `version` | **the one place** for the version and the build number of every app, extension and package |
| `pins` | **the one place** for the compiler, the toolkit and every downloaded tool, each with its SHA-256 |
| `lib.sh` | read by every build script: the version, the pins, the switch, the names |
| `tools.sh` | fetches what `pins` names, and refuses a file with another SHA-256 |
| `build.sh` | the one command; ends with the check |
| `check.py`, `forbidden.tsv` | searches what was built, packages inside packages too, for everything of a test or a lab |
| `names.py` | writes the version and, in a release build, the app's names into a workspace |

## The switch

`VB_KIND=release` (set by `build.sh`; anything else builds with `test`, the default). Honoured by:

- **the Blood code**: `blood/ui_app/workspace.sh`, where every platform's workspace begins, lays
  `blood/ui_app/in_release/*.blood` over the app's files of the same name, the way `on_mac/` is laid for a Mac.
  `in_release/by_words.blood` calls no driver, so the compiler leaves the driver out (walks, the window over a test
  folder with its key in a file, the tests' network names); `in_release/build_kind.blood` hears no test variable.
  A platform adds its own `in_release/` beside its workspace script.
- **every packaging script**, through `lib.sh`: version from `version`; names from the environment; the commit's
  time on every file.

Then `check.py` proves it on what was built. A release build that still holds a needle of `forbidden.tsv` fails.
`check.py --must-find N` is the check of the check: a test build must show at least N.

## What a release build takes from the environment

No default. A value that is missing, a lab's (`…screens`, `.lab`, `preview`, a personal team) or the released
app's (decision 73) stops the build with a message.

| Variable | Is | Used by |
|---|---|---|
| `VULTI_APP_NAME` | the name people see | all |
| `VULTI_BUNDLE_ID` | the app's identifier; extensions, groups and keychain names are made from it | Apple, Windows |
| `VULTI_HOST_NAME` | the browsers' native messaging host | desktop apps, extensions |
| `VULTI_TEAM` | the Apple team | Mac, iPhone, watch |
| `VULTI_ANDROID_ID` | the application id | Android, Wear |
| `VULTI_CHROME_ID`, `VULTI_EDGE_ID` | the extension's ids as the two stores gave them at the first upload (`-`: not in that store); the app's host file allows them | desktop apps |
| `VULTI_WINDOWS_UPGRADE_CODE` | the MSI's upgrade code | Windows |

Signing identities, keystores, passwords and notary profiles are never read by a release build: the owner's
signing step takes the unsigned package.

## Same inputs, same bytes

A release build is of a commit (`build.sh` refuses a checkout with changes), with the pinned compiler (checked by
SHA-256 on Linux x86-64) and tools, and `SOURCE_DATE_EPOCH` = the commit's time. What was built twice and compared
is in `reports/production/release.md`, with what is not reproducible and why.

## Rehearsal

`VB_REHEARSAL=1` lets `build.sh` run with a compiler that is not the pinned one, to try the scripts while main is
still on an older compiler. The packages are then named `REHEARSAL-…` and are for nobody.
