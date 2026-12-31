# Test now: every platform's package, where it is and what to do with it

The owner, 31 December: "get all platforms ready to test as fast as possible". One page, kept by the release
session. **Test builds, for made-up vaults only**: no cryptographer has reviewed this; nothing here is signed with
the owner's identities, uploaded to a store or published beyond workflow artifacts in this repository.

Built from the train's tree `vulti-wip/app-0.0.27-d` **071fb4fd0** (Blood 0.0.27: compiler 565f42c7 `f77f9ca7…b712b`,
toolkit 7877893d). Rebuilt from main's landing commit at about 08:00 UTC on 31 December; the rows are replaced then.
A row says **awaited** where its session has not sent its package yet: that is not a package, do not go looking.

Status at 31 December 05:50 UTC: first version. Extensions built; the others awaited from their sessions.

## The packages

| Platform | Where the package is | SHA-256 | Built from | State |
|---|---|---|---|---|
| Linux .deb, .rpm, x64 | awaited (Linux session) | | | |
| Linux .deb, .rpm, arm64 | awaited (Linux session) | | | |
| Linux AppImage | awaited: whether there is one | | | |
| Windows EXE, MSI, x64 and arm64 | awaited (Windows session: workflow artifacts) | | | |
| Android APK, arm64 | awaited (Android session) | | | |
| The wasm app | awaited (wasm session: the public page) | | | |
| Wear OS | awaited (Wear session) | | | |
| Browser extensions | not downloadable: built by the commands in "Extensions" below, on any machine with git and python3 | on the release session's Linux: chrome = edge `45a93118f4877a3a0aa3b1508ab843437511a795e4a27a96041c7e4003b33e8a`, firefox `3b2b162ea3e26ae2c5fb6dd07bb05067b026e56d77d75c3ac7b624d022a761f0`, try `4902a05c60d2a68c2bad6559d6eff987aef68b740d8c1a08c4fabf40b2942b04` (a Mac's zlib may pack to other bytes; the files inside are the same) | 071fb4fd0 | built, check 0 of 52; loaded in no browser from this commit |
| Mac | built by the Mac agent: "Mac" below | | | commands awaited (shell session) |
| iPhone | built by the iOS agent: "iPhone" below | | | commands awaited (shell session) |
| Apple Watch | built by the iOS agent: "Apple Watch" below | | | commands awaited (Apple Watch session) |

## Per platform: install, try, known not to work

### Linux
Awaited.

### Windows
Awaited.

### Android
Awaited. Know before you install: a package named `org.vulti.blood` that is signed with another key than the app on
the Pixel is refused by Android as an update; it installs only after that app is removed, **and its vault and keys
go with it**. A package named `org.vulti.blood.try` installs beside it and touches nothing of it.

### The wasm app
Awaited.

### Wear OS
Awaited.

### Extensions (Chrome, Edge, Brave, Firefox)
Build, from a clean checkout of the commit above (no compiler needed):

```sh
git clone https://github.com/vultisig/vulti-blood && cd vulti-blood && git checkout 071fb4fd0
mkdir -p /tmp/ext/src && git archive HEAD:blood/ext browser | tar -xf - -C /tmp/ext/src
VB_NAME="Vulti Blood" VB_HOST=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- \
  VB_GECKO=$(sed -n 's/^pub const FIREFOX_ID: str = "\(.*\)"$/\1/p' blood/ui_app/core/extension.blood) \
  VB_EXT_VERSION=26.46.4422 SOURCE_DATE_EPOCH=$(git log -1 --format=%ct) \
  python3 -I release/extensions.py /tmp/ext/src/browser /tmp/ext
ls /tmp/ext    # vulti-blood-try-26.46.4422.zip is the one to load unpacked
```

On Linux the whole of it is `VULTI_CHROME_ID=- VULTI_EDGE_ID=- sh release/build.sh extensions OUT`, which also
searches the result. These talk to the native host `com.vulti.blood.host`, the release name: a trial app
("Vulti Blood Try", host `com.vulti.blood.try.host`) does not answer them. Which app build goes beside them on a Mac,
and the steps per browser: awaited (extensions session).

### Mac
Awaited (shell session): the exact commands for the Mac agent.

### iPhone
Awaited (shell session). Know before you build: a build under the installed app's own id goes over that app's vault
and keys and is made only with `VB_OVER_INSTALLED=yes`, on the owner's word; a build under the trial id
`org.vulti.blood.screens` (decision 84) sits beside it and touches nothing of it.

### Apple Watch
Awaited (Apple Watch session).
