# For the Mac agent: does macOS answer Blood? (topic shell)

What is asked of macOS outside the screens, from Blood with no Swift: keychain, Touch ID, Secure Enclave, camera, login item, lock
notices, and the bundle. **All of it was only type-checked and compiled to arm64 macOS objects on Linux.** Every name and type of
Apple's is unproven until you run this. Background: `reports/ui/shell-inventory.md`, `shell-keys.md`, `shell-native.md`.

**Safe to run:** the probes use only items under `org.vulti.blood.probe` and delete them. They open no vault, touch no item of the
real app or of Vulti Blood, use no network, and print yes, no and Apple's error numbers, never a value. Each probe that changes
something says so below. A crash is a result: say which probe, and the last line it printed.

**Run twice already:** `shell-mac.md` and `shell-mac-2.md`. Sections 1 to 8 are done, but for the steps that need a touch and the two
extensions in use. Your three mends are in, as you gave them. **New: section 9,** which asks for the whole of section 1 again, since the
program now links seven more frameworks.

## 1. Build

Apple silicon, Xcode's command line tools, Blood 0.0.23 (as `reports/mac/ui-assessment.md` has it), a clone of upstream at `v0.0.23`.

```sh
cd <vulti-blood>
export BLOOD_SRC=<upstream clone>
mac/ui-shell/build.sh                      # target/ui-shell/ui-shell-probe
mac/ui-shell/broken-copies.sh              # one line for each, all "caught"
strip -x -o /tmp/shell-stripped target/ui-shell/ui-shell-probe && stat -f %z /tmp/shell-stripped
```

**The link is the first result:** a function or class that Apple does not have is named there.

## 2. Without a person

```sh
P=target/ui-shell/ui-shell-probe
for w in names keychain enclave extension login lock app settings; do echo "== $w"; $P $w; echo "exit $?"; done
```

| Probe | Must print | It means |
|---|---|---|
| `names` | "all … constants are on this Mac: yes" | the looked-up constants exist. A "missing:" line names one |
| `keychain` | yes on every line. "in the login keychain (no entitlement)" is right for this unsigned program | the Swift's attributes and its two places work |
| `enclave` | yes on every line | keys of this process only: made, sign, verify, agree. Nothing is kept |
| `extension` | any answer is useful | four questions of `shell-native.md` |
| `login` | "open at login is now: …" | reads only. For a bare program `NotFound` is likely |
| `app` | the bundle identifier is "none" and "names the app group: no" (both change in the bundle); Finder yes; "(must be no)": no | which apps run, and Info.plist |
| `settings` | yes on every line | kept in `~/Library/Preferences/org.vulti.blood.probe.plist`. Afterwards: `defaults delete org.vulti.blood.probe` |
| `lock` | yes, but no on the two "(must be no)" lines | the notices of another account and of coming to the front, sent inside the program, ring the bell and are given in order. Your Mac does not sleep |

**A QR code from a picture** (made by the system, with no Swift):

```sh
osascript -l JavaScript -e 'ObjC.import("AppKit"); ObjC.import("CoreImage");
  var f = $.CIFilter.filterWithName("CIQRCodeGenerator");
  f.setValueForKey($("vulti test code").dataUsingEncoding(4), "inputMessage");
  var i = f.outputImage.imageByApplyingTransform($.CGAffineTransformMakeScale(12, 12));
  var r = $.NSBitmapImageRep.alloc.initWithCIImage(i);
  r.representationUsingTypeProperties(4, $()).writeToFileAtomically("/tmp/vulti-qr.png", true)'
$P qr /tmp/vulti-qr.png "vulti test code"      # yes, yes
$P qr /tmp/vulti-qr.png "something else"       # yes, NO: the check can fail
rm /tmp/vulti-qr.png
```

If the script does not run (it was not tried), any QR code with a known text will do.

**Keychain items across Swift and Blood.** Sign both alike first: in the login keychain an item belongs to the program that made it,
and another program makes macOS ask the person. If a window asks for the login password, **press Deny** and report it.

```sh
swiftc mac/ui-shell/keychain-swift.swift -o target/ui-shell/keychain-swift
for f in target/ui-shell/keychain-swift $P; do
  codesign --force --sign <certificate hash> --identifier org.vulti.blood.probe "$f"; done
W=target/ui-shell/keychain-swift
$P keychain-clean; $W clean                  # both must end with nothing there
$P keychain-put;  $W get                     # Swift reads Blood's
$W clean                                     # without a profile: no (-25244), and it is still there
$P keychain-clean                            # its own: yes
$W put;           $P keychain-get            # Blood reads Swift's
$P keychain-put                              # without a profile: no (-25244)
$P keychain-clean                            # without a profile: "no (-25244)", "still there". Never "yes"
$W clean                                     # its own: yes
```

**Settings across `UserDefaults` and Blood:** `defaults write org.vulti.blood.probe n -int 5`, then `defaults read` after a run of `settings`
shows that `n` is gone.

**The caller check.** Two terminals, or `&`. The probe is signed as above; use one socket path for all.

```sh
Q=$PWD/$P; s=$(mktemp -d)/s
serve() { rm -f $s; $P peer-serve $s "$1" "$2" & sleep 1; }
serve "$Q" org.vulti.blood.probe;       $P peer-call $s; wait   # let in: yes
serve /bin/ls org.vulti.blood.probe;    $P peer-call $s; wait   # let in: no  (another place)
serve "$Q" org.vulti.blood.other;       $P peer-call $s; wait   # let in: no  (another identifier)
serve "$Q" org.vulti.blood.probe;       nc -U $s </dev/null; wait   # let in: no  (another program)
cp $P /tmp/probe-adhoc; codesign --force --sign - --identifier org.vulti.blood.probe /tmp/probe-adhoc
serve /tmp/probe-adhoc org.vulti.blood.probe; /tmp/probe-adhoc peer-call $s; wait   # let in: no  (right place, not our team)
rm /tmp/probe-adhoc
```

"signed by a team" must be yes in each, or the test says nothing. **"Started by a browser" must be no in all five.** Any wrong "yes" is
serious: stop and report it first. The yes for a browser needs a helper that a browser starts, and waits for the helpers' own socket.

**Does Security open a CryptoKit key?** The question of `shell-keys.md`, way D. Decision 36 has chosen way A, so this is only to know. A test key only:

```sh
swiftc mac/ui-shell/cryptokit-key.swift -o target/ui-shell/cryptokit-key
d=$(mktemp -d); target/ui-shell/cryptokit-key $d/blob $d/public && $P cryptokit $d/blob $d/public; rm -rf "$d"
```

A "no" with a number is a good answer. **Even a yes changes nothing:** it goes to the owner and a cryptographer.

Way C, the same: does CryptoKit's list of names have the ones a C file would call?

```sh
grep -o "[\$_a-zA-Z0-9]*SecureEnclaveO4P256O7SigningO10PrivateKeyV[a-zA-Z0-9_]*" \
  "$(xcrun --show-sdk-path)/System/Library/Frameworks/CryptoKit.framework/CryptoKit.tbd" | sort -u | xcrun swift-demangle | head -40
```

## 3. The bundle

```sh
mac/ui-shell/bundle.sh --exe $P --out target/ui-shell/app --name "Vulti Blood Probe" --id org.vulti.blood.probe --sign <certificate hash>
A="target/ui-shell/app/Vulti Blood Probe.app/Contents/MacOS/vulti-blood"
"$A" keychain; "$A" enclave; "$A" login; "$A" app
"$A" group 243DQ8379V.org.vulti.blood.screens.shared     # an empty file is written there and removed
```

- The script ends with five checks, each "yes". It installs and registers nothing, and refuses the real app's id, name and team, an Applications folder, and a folder that is not its own.
- Running the program registers the bundle with Launch Services, by its path too (seen in `shell-mac-2.md`). Afterwards: `lsregister -u <the .app>`.
- **For the app of the screens: always `--screens`, never a name or an id by hand.** It is then "Vulti Blood Screens", `org.vulti.blood.screens`, with a folder, sockets, keychain items, app group, settings, login item and browsers' host of
  those names, all from one file, `blood/ui_app/core/own_name.blood`. In a bundle of any other id the program says so and ends (code 3) before it touches anything. `--exe` is their program; add `--words`, `--core`, `--icon`, and `--helper` for each of the two programs of `blood/helpers`. `mac/ui-shell/helpers.sh --folder "Vulti Blood Screens"` makes those two; `--screens` refuses helpers made for another folder.
- **`--extension` takes the folder `extension/` of vultisig/vulti and makes the copy the experiment's own:** the id `giombcnemgpojlaibciioemelcgpcjmm` (Firefox: `vulti-blood@vulti.app`), the
  host `com.vulti.blood.screens.host`, the name "Vulti Blood Screens". The id is the first experiment app's too, so a browser holds one of the two extensions at a time. The script takes the bundle away again if the real app's host or ids are anywhere in it. **A bundle made before this has the real extension's key and host: do not load
  its extension in a browser, and remove it from any browser that has it.** `mac/ui-shell/extension/test.sh <extension>` shows that the check can fail.
- **`--links` makes the app claim `otpauth:` links. Leave it out unless the owner asks for it:** the released app claims them too, and once Vulti Blood was opened macOS may hand them to it. After a trial with it, or if a bundle of main `0a0f7032` was opened: `lsregister -u <the .app>`, then `open 'otpauth://totp/x?secret=JBSWY3DPEHPK3PXP'` must open what it opened before. Say so if not.
- **`--screens` offers files to the app, in "Open With" and on its Dock icon, by the released app's own list** (the owner, 27 December: "Yes turn file associations on", decision 44). `--no-files` leaves it out; a probe never has it. `--links` stays off. The app is an
  alternate for every type, so no default may change; only a file that no other program opens may then open here by a double click. The check:

  ```sh
  L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister; APP="target/ui-shell/app/Vulti Blood Screens.app"
  F=$(mktemp -d); for e in txt pdf png zip csv; do echo x > $F/a.$e; done
  # before the first start and again after it: the same program for each
  for f in $F/a.*; do osascript -l JavaScript -e 'function run(a){ObjC.import("AppKit");return a[0].split(".").pop()+" "+$.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.fileURLWithPath(a[0])).path.js}' $f; done
  open "$APP"; open -a "$APP" $F/a.txt      # locked: "Unlock to add the file."
  ```

  A person: "Open With" of `a.txt` in Finder lists Vulti Blood Screens once and the first Vulti Blood and Vulti as before; `a.txt` dropped on its Dock icon does what `open -a` does. **If a default changed, say so at once.**
  Every bundle that was started stays registered with its path, so one that is thrown away or built again elsewhere would leave a second entry in the menu: `$L -u <the .app>` before it goes, then `$L -dump | grep -c <its path>` must say 0.
- **The menus' words:** `mac/ui-shell/menu-words.py` compares "Enter Full Screen", and what else it finds, with AppKit's own tables, in ten languages. It starts nothing and changes nothing. Send its lines; "Hide Vulti" and the like have the app's name in them and are in no table.
- An icon: `xcrun actool` makes the `.icns` from the app branch's `Assets.xcassets`.

**With a provisioning profile** for `org.vulti.blood.probe` (needs the owner's Apple account in Xcode, still missing in
`first-build-signed.md`; **do not make one without the owner**), add `--profile FILE`, then:

```sh
G=243DQ8379V.org.vulti.blood.screens.shared
"$A" keychain $G; "$A" keychain; "$A" cosigner; "$A" enclave-kept $G
```

Now `keychain` must say "yes" with no word of the login keychain. **Without a profile,** run `"$A" cosigner` and `"$A" enclave-kept`
too: I expect -34018 from both, which is what `shell-keys.md` says and has not been seen. `cosigner` also needs a Mac with a password set.

## 4. With a person

| Probe | What to do | Must print |
|---|---|---|
| `touch` | touch, or type the password | "allowed: yes". Again with Cancel: "allowed: no", and the program ends normally. **Is the app's name in the window right, from the bundle?** |
| `enclave-touch` | macOS asks when the key signs, perhaps once for each use | yes on every line. Cancelled: a "no" with a number, no crash |
| `enclave-grant GROUP` | needs the profile. **Touch once** | yes for both uses, and no second question |
| `camera` | allow the camera; hold up any QR code that is not private | "a code was read: yes"; the light goes off. Then again, refusing it: "the camera is allowed: no". Then with a browser's passkey code: "seen and passed over" |
| `login change` | from the bundle. **Changes the login items for a moment:** only if the person agrees | on, then off again. macOS shows a notice |

From Terminal the camera's question names Terminal; from the bundle it should name the app. If it still names Terminal, `open -a` is
needed, and then `lsregister -u` afterwards.

**The camera's picture in a window** needs the toolkit of `vulti/ui-system` (99a0da10), so it belongs to the screens. The call, which
type-checks against that branch and has not run; on the main thread, `host` being the window's handle:

```blood
let made: Option<ui_shell.cf.Own> = try scan.preview_view()
if move made is .Some(v) {
    let shown = ui.MacUnsafeHost.surface_attach(host, CAMERA, v.address()) != 0
    v.drop()                                                     // the slot keeps it
}
// before scan.stop(): ui.MacUnsafeHost.surface_attach(host, CAMERA, 0)
```

with `v.surface("camera", CAMERA, w, h)` in the view. To see: the picture is mirrored, fills the slot without being stretched, and
follows when the window changes size.

## 5. Extensions with no Swift

The question: does macOS load a class written in Objective-C over Blood where the app has a Swift one? **These are test extensions with
their own ids and an own socket name. They hold no login but made-up ones.**

```sh
E=target/ui-shell/extensions
mac/ui-shell/extensions/build.sh --sign <certificate hash>           # add --profile FILE for AutoFill
mac/ui-shell/bundle.sh --exe $P --out target/ui-shell/app --name "Vulti Blood Probe" --id org.vulti.blood.probe \
  --sign <certificate hash> --plugin $E/VultiSafari.appex            # and, with profiles, --profile FILE --plugin $E/VultiAutoFill.appex
L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
$L -f "$PWD/target/ui-shell/app/Vulti Blood Probe.app"               # first: without it macOS takes no extension of it
pluginkit -a "target/ui-shell/app/Vulti Blood Probe.app/Contents/PlugIns/VultiSafari.appex"
pluginkit -m -i org.vulti.blood.probe.safari                         # listed: macOS accepts the bundle
```

For Safari the build must say "it has the class …: yes" and "it links Swift: no". Compiler errors in the two `.m` files are likely the first
result: they were checked against headers I wrote from memory, not Apple's.

**Safari** (a person; the first run needs no app):

1. Safari > Settings > Extensions: switch on Vulti Blood Probe. Press its button in the toolbar.
2. "Answer: no, Vulti app did not start" means **Objective-C and Blood ran inside Safari's extension.** "No native side" means they did not: send what `log show --last 5m --predicate 'process == "VultiSafari"'` says.
3. With something to answer, press again. It must say "Answer: yes":

```sh
python3 - <<'PY'
import os, socket, struct
p = os.path.expanduser("~/Library/Group Containers/243DQ8379V.org.vulti.blood.screens.shared/safari-probe.sock")
if os.path.exists(p): os.unlink(p)
s = socket.socket(socket.AF_UNIX); s.bind(p); s.listen(1); s.settimeout(120)
c, _ = s.accept(); n = struct.unpack("<I", c.recv(4))[0]; print("asked:", c.recv(n) == b'{"type":"probe"}')
c.sendall(struct.pack("<I", 11) + b'{"ok":true}'); os.unlink(p)
PY
```

**AutoFill: the real one now** (a person, and two profiles that only the owner can have made: for `org.vulti.blood.probe`, with the keychain group
`243DQ8379V.org.vulti.blood.screens.shared`, and for `org.vulti.blood.probe.autofill`, with that group and AutoFill). The rules, the lookup, the passkeys and
the texts are Blood's; the class in Objective-C asks and shows. It looks in the app group's folder under this Mac's quick key, so a program beside it
first makes a vault of made-up logins there. **It does nothing where a vault or a slot is already: then stop and say so.** Nothing of the real app is named anywhere.

```sh
export BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<its std>      # as for the app: blood/ui_app/workspace.sh
mac/ui-shell/extensions/build.sh --sign <certificate hash> --profile <autofill's> --words <vulti>/i18n/words
mac/ui-shell/bundle.sh --exe $E/fill-stock --out target/ui-shell/app --name "Vulti Blood Probe" --id org.vulti.blood.probe \
  --sign <certificate hash> --profile <the app's> --plugin $E/VultiAutoFill.appex
F="target/ui-shell/app/Vulti Blood Probe.app/Contents/MacOS/vulti-blood"
```

The build must say "60 of 60 checks", "the Objective-C reads: yes", "it has the class VultiAutoFill: yes", "a name of the real app is in it: no" and, new and right,
"it links Swift: YES": the one file that CryptoKit needs. **Send every compiler message:** the class was read here over declarations I wrote by hand. Then register the bundle as above, switch on
Vulti Blood Probe in System Settings > General > AutoFill & Passwords, and serve a page with a login form on `localhost`.

| | Do | Wanted |
|---|---|---|
| 1 | before any vault: choose the provider on the password field | a panel of 380 by 320: a blue shield, "Vulti", "No vault on this device. Open Vulti and set one up first.", Cancel. No Touch ID. Escape closes it |
| 2 | `"$F" make` | Touch ID once, "a vault of made-up logins is there: yes" |
| 3 | the password field on `localhost` | Touch ID at once ("Get localhost"), then `test-name` and its password are in the form with nothing pressed |
| 4 | the same, and Cancel in Touch ID | the panel stays, with `localhost` in its field and Get to press |
| 5 | in the panel: type `bank`, Return | Touch ID, two rows, ada and bob, "bank.com" under each. A click fills; try also Tab and Space, and VoiceOver: "ada, bank.com" |
| 6 | type `nothing`, Return, six times | "None found. …", and then "Too many tries. Wait 10 minutes." with no Touch ID |
| 7 | a field with `autocomplete="one-time-code"`, on a page of a host that `/etc/hosts` calls `otp.example` | a code of six digits. If macOS does not offer the provider there, say so |
| 8 | the same on `half.example` | "Send the code from your other device", a spinner, Cancel. `notifyutil -1 243DQ8379V.org.vulti.blood.screens.shared.codes-out`, started before, ends |
| 9 | make a passkey on webauthn.io with a made-up name, provider Vulti Blood Probe; then sign in with it | "Save a passkey", Site, Account; Return saves after Touch ID; the site takes it. Signing in asks once and works. Then making it again under the same name is refused |
| 10 | macOS in German for one of them | the panel in German |
| 11 | a picture of 1, 5 and 8, light and dark, beside the Swift app's if it is there | nothing cut off, the rows scroll, 16 points at the sides |
| 12 | `"$F" clean` | "it is gone: yes". A second time: "no: nothing here was made by this program" |

Rows 7 and 8 need a page over https or macOS may offer nothing: a no there is no fault of the panel. **Switch the provider off afterwards**, and delete the passkey's account at the site.

Clean up: switch both off, `pluginkit -r <each .appex>`, `lsregister -u` for the app.

## 6. The three device keys through the one Swift file (decision 36)

**Test keys only, under three test services** (`org.vulti.blood.probe.keys.swift`, `….blood` and `….shared`). No other name can be given to these programs. The checkout of
vultisig/vulti is only read; the script stops if its key files are not those of `3f6bfc16`.

```sh
mac/ui-shell/keys/build.sh --vulti <checkout at 3f6bfc16>
K=target/ui-shell/keys
for f in $K/vulti-real-keys $K/ui-keys-probe; do codesign --force --sign <certificate hash> --identifier org.vulti.blood.probe "$f"; done
$K/vulti-real-keys clean; $K/ui-keys-probe clean   # each deletes what it made
$K/vulti-real-keys make      # the app's own unchanged Swift makes the three keys
$K/ui-keys-probe open        # Blood, through the small Swift file, opens them
$K/ui-keys-probe make        # and the other way round
$K/vulti-real-keys open
$K/ui-keys-probe open-touch  # a person: one touch for the quick key and the SSH key
d=$(mktemp -d); G=243DQ8379V.org.vulti.blood.screens.shared
$K/ui-keys-probe move $d $G  # last, since it takes the quick key away from where `make` put it
$K/vulti-real-keys moved $G
$K/vulti-real-keys clean     # first: these are its own, and only it can delete them without a profile
$K/ui-keys-probe clean $G; rm -r "$d"
```

- **`move`, for a program without the group's entitlement** (these two have none): "the key moved to the shared group: **no**", the files moved, the key in one place only and still the same, and the last line yes. `moved` then says no. That shows that no key is lost.
- **With the entitlement** the answer is yes. It needs each program in a bundle of its own with the profile and the same identifier: `bundle.sh --exe $K/ui-keys-probe …` and `bundle.sh --exe $K/vulti-real-keys --name "Vulti Blood Probe Swift" --id org.vulti.blood.probe --profile …`. **Never with `--helper`:** that gives another identifier, and macOS asks for the login password.
- Every line of the others must say yes, and every key must be in the Secure Enclave. **`open` is the one that decides:** it says whether existing keys keep working.
- `open-touch` must ask **once**. Then once more with Cancel: "allowed: no", and nothing else is asked.
- `otool -L $K/ui-keys-probe | grep -i swift` lists the system's Swift libraries. That is expected; none is bundled.
- The Swift files were never compiled, so compiler or linker errors may come first. Fix only what the compiler asks for in `DeviceKeys.swift`, no call and no flag, and report each change.

## 7. A helper through the app's door

```sh
mac/ui-shell/helpers.sh --folder "Vulti Blood Probe"
mac/ui-shell/bundle.sh --exe $P --out target/ui-shell/app --name "Vulti Blood Probe" --id org.vulti.blood.probe \
  --sign <certificate hash> --helper target/ui-shell/helpers/vulti-mcp --helper target/ui-shell/helpers/vulti-native-host
M="$PWD/target/ui-shell/app/Vulti Blood Probe.app/Contents/MacOS"
D="$HOME/Library/Application Support/Vulti Blood Probe"; mkdir -m 700 "$D"
"$M/vulti-blood" door "$D/agent.sock" "$M/vulti-mcp" org.vulti.blood.mcp & sleep 1
echo '{"jsonrpc":"2.0","id":1,"method":"ping"}' | "$M/vulti-mcp"; wait
```

- The probe must say that a caller was let in, that no browser started it, and that it sent something. The helper then gets no answer and says so: right, since the probe gives none.
- Before the last line, try a stranger: `echo hello | nc -U "$D/agent.sock"` must come back at once, and the door must go on waiting.
- Clean up: `rm -r "$D"`. **Do not use the folder `Vulti Blood`:** the Swift experiment app's own sockets are in it.

## 8. The screens app beside the first Vulti Blood

Answers finding 1 of `screens-mac.md`. Leave the signed "Vulti Blood" running all the time, with its SSH agent on; nothing here may disturb it. Without `isolation.diff`. Test vault alone. **Before the first start, read `own_name.blood` and
the bundle's Info.plist, and start it only if both say `screens`.**

```sh
mac/ui-shell/helpers.sh --folder "Vulti Blood Screens"
mac/ui-shell/bundle.sh --screens --exe <vulti-ui> --out target/ui-shell/app --sign <certificate hash> --words <vulti>/i18n/words \
  --helper target/ui-shell/helpers/vulti-mcp --helper target/ui-shell/helpers/vulti-native-host
A="target/ui-shell/app/Vulti Blood Screens.app/Contents/MacOS/vulti-blood"; O="$HOME/Library/Application Support/Vulti Blood"; N="$O Screens"
```

| | Do | Must be |
|---|---|---|
| 1 | `ls -li "$O"/*.sock` and `shasum` of the browsers' `com.vulti.blood.host.json`, before 2 and after 7 | the same inodes, the same sums |
| 2 | `"$A"` **with no argument** (since `69ecadc3` that is the real app; `window <folder>` is the same app over a test folder with test keys), make a test vault, unlock, Get once, SSH agent on | `lsof -p` names nothing under `$O/` or `Group Containers/243DQ8379V.org.vulti.blood.shared`; the sockets are in `$N` |
| 3 | the same command again while it runs | "it runs already", exit 0, the first window comes to the front, its sockets answer still |
| 4 | quit it. `nc -lU "$N/agent.sock" &`, start it again | the first screen says "Another app already answers your browser, agents or ssh. …"; `nc`'s socket has the same inode after the app's end |
| 5 | quit it, kill `nc` (its socket stays), start again | **the line is still there** (since 27 December: a socket that is not the app's own is never taken, dead or not). `rm "$N/agent.sock"`, start again: no line, a new socket |
| 5a | `kill -9` the app itself, start again | no line; both sockets are new. Beside each lies a `.lock`, 0600, which stays |
| 6 | `bundle.sh` with `--name "Vulti Blood Wrong" --id org.vulti.blood.wrong` in place of `--screens`, start that | "this program is for a bundle of the identifier org.vulti.blood.screens …", exit 3, no window, nothing new in `$N` |
| 7 | SSH agent off, quit | "Vulti Blood Screens" is not in Login Items; the first app still is, if it was |

With no argument the vault is in `$N` and in `Group Containers/243DQ8379V.org.vulti.blood.screens.shared`, and its keys are in the keychain under `org.vulti.blood.screens`.

**Both apps have the Bonjour type `_vultiblood._tcp`, on purpose:** the phones' Vulti Blood has it too. Read, not run: they see each other and connect, and with vaults that do not know each other the handshake is refused and nothing of a vault is sent.
Say if either shows the other as a device, or asks anything, without a code having been scanned: neither may. Both want port 47823 while a code is on screen; the second takes another.

## 9. Files, pictures, dates, other programs and macOS's own windows

Do this after section 1. `B` is the bare program, `A` the one in the bundle of section 3.

```sh
B=target/ui-shell/ui-shell-probe
for w in apple jobs files shared notice others words; do echo "== $w"; $B $w; echo "exit $?"; done
```

| Probe | Must print | It means |
|---|---|---|
| `apple` | "all 57 methods are on this Mac: yes" | **Run it first.** A "missing:" line is a name I remembered wrongly: the app would end there. Skip the probe that uses it |
| `jobs` | five times yes | jobs beside the window: each answer comes once. On Linux it ran 40 times with threads of its own |
| `files` | yes, but no on the five "(must be no)" lines | what macOS shows as one file, bookmark, coordinated write, Trash. **One small file named `a` stays in your Trash.** If macOS asks whether the program may use a folder, say which |
| `shared` | yes, but no on the two "(must be no)" lines | a file that the accounts of this Mac share, whose it is, no link followed. In `/Users/Shared/Vulti Blood Probe`, which it takes away again. Another account: below |
| `notice` | (now by a pipe of macOS's) yes, but no on the two "(must be no)" lines | the notice that the AutoFill extension sends |
| `network` | **a person, or `networksetup -setairportpower <en0> off` and `on`:** yes, no on the "(must be no)" line, "told after … ms" soon after each switch, yes | macOS tells of another network, by the notice the app's road waits on since 27 December. Then the same with the real app open and a device linked: `log` and the screen must show it back within a second or two of the network, not after five |
| `others` | your browsers; Finder yes; nobody's program no; the extension "unknown" or "no" | reads only |
| `words` | see below | dates, sizes, numbers |

**Words, beside the Swift.** The first 32 lines must be the same:

```sh
swiftc mac/ui-shell/words-swift.swift -o target/ui-shell/words-swift
$B words 2>&1 | head -32 > /tmp/w1; target/ui-shell/words-swift | head -32 > /tmp/w2; diff /tmp/w1 /tmp/w2 && echo same
for l in de_DE ja_JP ar_SA en_GB fr_FR es_ES pt_BR; do
  $B words -AppleLocale $l -AppleLanguages "($l)" 2>&1 | head -32 > /tmp/w1
  target/ui-shell/words-swift -AppleLocale $l -AppleLanguages "($l)" | head -32 > /tmp/w2; diff /tmp/w1 /tmp/w2 && echo same $l; done
```

A difference is a result, not a fault of yours: send the lines.

**A picture.** Any photo that is not private and has a word in it, best one from a phone, turned on its side (HEIC and JPEG, one each):

```sh
$B picture PHOTO WORD
```

Yes on every line but the last, "(must be no)". The two sides of "at most 512" must be those of the photo **as you see it**, not lying down.

**The web: `$B fetch`.** The only probe that uses the network: vulti.org, github.com, self-signed.badssl.com, and Have I Been Pwned with five digits of
nobody's password. Yes, but no on the four "(must be no)" lines. Then once with the network off: no on every line but the last, and it ends. A yes for the untrusted
certificate or for "without https" is serious: report it first. Run it from the bundle too (`"$A" fetch`): there macOS's own rule against http applies as well.

**Bonjour, the system's through Blood** (`blood/net/nearby_apple`):

```sh
mac/ui-shell/nearby/mac.sh /tmp/vb-nearby       # about 25 s after the builds; a new folder each time
```

Wants 16 lines `ok` and "all as expected"; if one fails, send what the script prints. For half a minute four made-up names of the type `_vbprobe._tcp` are seen on the local
network, and nothing listens on their ports. If macOS asks whether the terminal may use the local network, allow it. If you can, once more with "Don't Allow" (System
Settings, Privacy & Security, Local Network): the file `one` should then say "failed" with a number, which is wanted; allow it again afterwards.

**A PDF:** `$B page FILE.pdf` says the first page's size, its longer side 560 or 1120, and that something is written on it. One with a password: "drawn: no".

**The reminder** (a person; from the bundle: a bare program has none). It asks once whether it may notify; either answer is right:

```sh
"$A" remind                    # yes on every line. The 14 reminders are taken back at once
```

**macOS's windows** (a person). A small empty window comes, and in it what is named. Try each once with an answer and, for the first six, once with
Cancel ("the answer: cancelled"; for photos "0 photos"; for touch "no"). "The window went on meanwhile" must be yes.

```sh
for w in open image folder save photos touch share share-away; do echo "== $w"; "$A" windows $w; done
"$A" windows look /etc/hosts            # Quick Look: close it; "the answer: yes" must come only then
"$A" windows look-lock /etc/hosts       # do nothing: it must close by itself after about three seconds
"$A" windows locks                      # two minutes, see below
"$A" windows camera                     # "the answer: the camera runs", and its light goes off again
"$A" windows iphone                     # needs an iPhone of the same Apple account near by
"$A" others site; "$A" others reveal    # example.com in your browser; /etc/hosts in Finder
"$A" others camera; "$A" others autofill    # two pages of System Settings
"$A" others page                        # each browser's extensions page, in that browser
```

- `locks`: within its two minutes lock the screen, come back, choose Sleep in the Apple menu, wake the Mac after ten seconds, and switch to another account if there is one. Wanted: "came: ScreenLocked",
  "came: Sleep", "came: OtherAccount", each "locks: yes", and "came: Front, locks: no" when you click its window; and after Sleep **"the Mac was awake until the app was done: yes"**, though the screen may be
  dark by then. A no there means that a vault could stay open through a sleep: report it first. The Mac should fall asleep about three seconds later than usual, not thirty.
- All of them now also say "the bell rang": yes.
- `open`: only CSV and text files can be chosen. `image`: only pictures, with the line "Choose any photo" and the button "Scan".
- `save` writes "a test file" where you say; delete it. Say whether the panel is a sheet on the window.
- `photos`: choose two. It must ask for **no** permission.
- `iphone`: a menu with one item, "Import from iPhone or iPad", and under it "Take Photo" for each phone. Take a photo of nothing private: "a photo came: yes". **The least certain of all:** if the item stays empty or grey, say so; nothing else depends on it.
- `share` holds a made-up code, "vulti-test-code-of-nobody". **Open it and close it with Escape or a click beside it; which service to choose is the owner's to try.** The menu must open right under a spot at the **top left** (its lower edge is 50 points under the title bar, so about 80 under the window's top: what `screens-mac-2.md` saw is right), not at the bottom of the window, and then "the answer: cancelled". **If no answer comes after it is closed, say so: that is the least certain part.**
- `share-away`: touch nothing. The menu must go by itself after three seconds, as when the vault locks.
- `"$A" overwritten`, with no window: "macOS has the text: yes", "and nothing of it once it is over: yes". A no in the second line means that macOS made a copy of its own.

**The list for AutoFill** (needs section 5's AutoFill extension in the bundle, switched on): `"$A" listing`, yes on every line. It writes and empties
only this test app's own list. Without the extension: no on every line. `"$A" others safari` opens Safari's settings at the test extension, if section 5 put it there.

**The SSH agent's door** is another one: any program of this account may come in, as the Swift has it.

```sh
s=$(mktemp -d)/s; $P account-door $s & sleep 1; SSH_AUTH_SOCK=$s ssh-add -l; wait     # "came in: ssh-add (…)", with your shell's name
```

`ssh-add` then says that the agent refused or closed: right, since the probe answers nothing. Another account's program is not tried here; if the Mac
has a second account that you may use, `sudo -u <it> nc -U $s` must not come in (the socket's mode alone keeps it out, all but root).


**Two accounts of one Mac** (row 149; a person with a second account, or one made for it, on the owner's word). The probe has to lie where both can start it: `cp $B "/Users/Shared/blood-probe"; chmod 755 "/Users/Shared/blood-probe"`.

| | Account | Do | Must print |
|---|---|---|---|
| 1 | first | `/Users/Shared/blood-probe shared lay` | as `shared` alone, without the last line |
| 2 | second | `/Users/Shared/blood-probe shared look` | five times yes: another account's file, read, that account named, one written beside it, that one its own |
| 3 | first | `/Users/Shared/blood-probe shared clean`, then `rm /Users/Shared/blood-probe` | "nothing is left: yes" |

**The app itself shares through `/Users/Shared/Vulti Blood Screens`** (`app.own_name.ACCOUNTS`, one line). `/Users/Shared/Vulti` is the released app's and `/Users/Shared/Vulti Blood` the first experiment app's: before the first start and after any with that row, `ls -laR` of both must be the same.

## 10. The app's device keys and its disk

The layers the app will use, under names of their own: the keychain service `org.vulti.blood.probe.device` and a folder you give. The app itself does not use them yet.

```sh
export BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<its std>
mac/ui-shell/device/build.sh && D=target/ui-shell/device-probe
$D keys                                  # Touch ID ONCE ("try its keys"), and yes on every line; "both are in the Secure Enclave" may be no on a Mac without one
$D places /tmp/vulti-places              # a folder that is not there yet; takes 6 seconds
stat -f '%SB %Sm %N' -t %s /tmp/vulti-places/own/slots /tmp/vulti-places/own/slots/* /tmp/vulti-places/group/*; rm -r /tmp/vulti-places
security dump-keychain | grep -c org.vulti.blood.probe.device    # 0
```

- `keys`: **a second question, or a key that works unasked or after the lock, is the one thing to report first.** If a line is no and it stops, `$D clean` deletes what it made. Try it once more and refuse Touch ID: "you said yes" and what follows are no, and nothing is left.
- `stat`: the two times of `slots`, `slots/a`, `slots/b`, `quick.bin` and `activity.bin` are one and the same number, all ten. Those of `vault.bin` are another, a second or more later.
- The app's own build: `VB_FOR=macos blood/ui_app/workspace.sh <folder>` compiles the Swift file by itself on a Mac; then `blood build app.main` there must link. Send the linker's words if not.

## 8. What to send back

1. The linker's words, if any, and the stripped size. The number to compare with is `shell-mac.md`'s.
2. Every line that is not what the tables say, with its number.
3. The answers of `extension`, `cryptokit`, the two cross readings, the five caller checks, and all of sections 6, 7 and 9, whatever they are.
4. `security dump-keychain | grep -c org.vulti.blood.probe` afterwards: 0. It reads attributes only.

## Not tried by anyone

A sandbox, an Intel Mac, a Mac without a Secure Enclave or a camera, a second display, macOS other than yours. `ui`'s own loop beside
these calls: Touch ID and the camera wait on the thread that calls them, so **the screens must call them from a task, never from the
main thread.**

## 11. The bundle's size and the start (decision 45)

What is behind it: `reports/ui/shell-size-start.md`. A whole bundle: `--screens` with both helpers, `--words`, `--core`, `--extension`, `--icon` and both extensions as `--plugin`. Quit nothing of the owner's; test vault.

```sh
APP="target/ui-shell/app/Vulti Blood Screens.app"
find "$APP" -type f -exec stat -f '%z %N' {} + | sort -rn | head -20; find "$APP" -type f -exec stat -f %z {} + | awk '{s+=$1}END{print s}'; du -sk "$APP"
ls -l <vulti-ui> "$APP/Contents/MacOS/vulti-blood"        # before and after strip -x
```

| | Do | Say |
|---|---|---|
| 1 | the commands above | the whole beside the Swift app's 57,768,072; what `strip -x` took off each program |
| 2 | the start, five times each, as `baseline-times.md` did it (from the kernel's start time to the window at the window server), at a load under 2: ours with no argument, ours with `window <folder>`, the Swift app | the median of each. The Swift app had 0.157 s to the window and 0.197 s to its home drawn |
| 3 | the same after a restart of the Mac, once each | the first start ever is what a person remembers |
| 4 | `xcrun xctrace record --template 'Time Profiler'` over one start of ours, or `sample` from its first moment | how long until the first frame, and of it: `runningApplicationsWithBundleIdentifier`, `containerURLForSecurityApplicationGroupIdentifier`, `NSHost`, `SecItemCopyMatching`, Metal's library and pipelines, fonts |
| 5 | build with `--lto full`, and 1 and 2 again, and the speed cases of `speed-mac-3.md` | bytes and times beside the plain build |
| 5a | with `--words` in the bundle and **no** VULTI_WORDS or VULTI_LANGUAGE: `open "$APP"`, then `open "$APP" --args -AppleLanguages "(de)"`, and `(fr-CA, en)`, `(sv, en)`, `(zh-Hant-TW, ja)` | the first in the Mac's own language, then German, French, English, Japanese. **Until 27 December it was always English** |
| 6 | in the AutoFill extension, by a line of log: can it open `../../Resources/words/de.json` from its own bundle's folder? | yes or no. With yes, its own copy (1.3 MB) goes |

