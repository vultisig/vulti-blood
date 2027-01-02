# The iPhone's update in the released app's place, and its watch app

2 January 2027, the watch session, for queue 98 (e). By reading v26.9 (`fd40ba83e`) and by runs on Linux. **Nothing here was built or run on a Mac, an iPhone or a watch.** `org.vulti.app` and
real watches are not touched. No cryptographer has reviewed the core.

## Which watch app

**First: 26.9's own, built from its tag and carried in our iPhone app.** Later the Blood one, once it has been tried on watches.

| | 26.9's own, carried | the Blood one (`watch/drop-in.sh`) |
|---|---|---|
| Reads what 26.9's watch stored | it is the code that wrote it | the same Swift over another core: on Linux read, used and written back, and the Rust reads that again, the share byte for byte; 20 rounds, 900 checks, 0 wrong |
| Talks with our iPhone app | on Linux our phone engine and 26.9's watch Swift on its Rust core: 1,170 checks, 0 wrong (`phone.md`). WatchConnectivity and the radios: never | the same, 1,170 |
| Older watches, `arm64_32` | `scripts/build-ios.sh` makes both; the Mac has done it on 3f6bfc16 | a compiler of its own, not in `release/pins`; the app has never been linked |
| Lowest watchOS | 10.0, as 26.9 | 10.4: a watch on 10.0 to 10.3 could not take it |

What of it is changed: version and build number, which must be the iPhone app's, and what its first screen says of them (decision 103). In the rehearsal the names too.

## What must be so, and what now refuses it otherwise

1. **The name of the watch's key service is the app's id and `.watch`** (26.9: `org.vulti.app.watch`). The share of the vault is an item of the watch's keychain, found by that name alone, in the app's own group
   (team and id). `watch/project.py` gave every app `org.vulti.blood.watch`, the rehearsal's too; it goes with the id now, and is the name that `checks/upgrade/scratch.py` gives the scratch 26.9.
   Held by `ios/lab/watch-core.py` before the project is made, by `ios/ui_shell/watch/embed.py`, and in the built program by `release/check.py`.
2. **The same id and the same team** as 26.9. The team and the profile are the owner's.
3. **Both processors.** A watch for which the update has no program cannot run it.
4. **The iPhone keeps its identity keys and `main/roster.json` ("cosigners")** over the update: the watch answers only a phone whose key it knows. So the rehearsal's vault needs a watch in it.

The released app's id is refused everywhere without `REPLACES_RELEASED=yes`, and another id with it.

| Check, on Linux | Result |
|---|---|
| `ios/lab/check.sh` (XcodeGen 2.49.0): the phone's project without a watch, with ours, under another id, as the rehearsal with each of the two, and in the released app's place by its text alone | 0 faults; 6 wrong ones refused, each for its reason; the old fixed name is caught |
| `checks/watch/release_check.py`: made-up bundles | ours passes, 26 of 26 broken ones refused; the carried one passes under both names, 5 of 5 wrong ones refused |

## The build, in one script

`scripts/test-now/iphone-release.sh` makes 26.9's watch app from its tag, puts it into our iPhone app, signs all four with the profiles that are on the Mac, and looks at the result. It installs nothing. Without more it takes the scratch
names; with `REPLACES_RELEASED=yes` and each name given by hand, the owner's alone, the released app's. `ios/lab/watch-signed.py` holds the signed app against its names and, with `OLD`, against the kept 26.9. `checks/watch/place.py` runs the
script from end to end on Linux, with stand-ins for Apple's tools: made under both sets of names and beside a made-up old one; 26 wrong ones refused, each for its reason (team, number, keychain group, key service, processor, no watch app, profiles, each
name left out, another program than the one named).

## Which 26.9 a watch may have

- Commits have the numbers 6 to 9; **10 and 11 are in none**, so nothing here was read of their sources.
- `apple/Watch`, `apple/PhoneWatch` and the nine shared files of the watch app are **the same, byte for byte, in 26.7, 26.8, the tag v26.9 and the main branch after it.** 26.6 is without "marks", a list that its later readers take as empty when it is not there.
  The key service is `org.vulti.app.watch` in all of them. The core under it has additions since 26.7, and one changed condition of a member's saves, which no watch makes.
- So the tag's watch app reads what one of these stored: it is the same code, and for 26.6 by reading. By running: only the tag's (900 checks).
- An iPhone app whose watch app is for arm64 alone gives an older watch nothing new. What is on such a watch is then an earlier build's; whether it stays there is the system's.

## The watch knows the iPhone: what has to be there after the update

The watch answers only a phone whose identity it has kept (`owners`, in its own item), and the phone asks only watches it has in its record. By reading, 26.9 and `60619c3ce`:

| What | Where 26.9 has it | Ours |
|---|---|---|
| the phone's identity: `identity.enclave` or `identity.software`, and `identity.pq` | keychain, service `org.vulti.app`, the app's own group | `phone_store()` in `ios/ui_shell/enclave.py`: the service is `PHONE_KEYS`, in the released app's place the same. `ui_keys.identity` reads it by the same three accounts. Where a vault is and a part is missing it says "lost" and makes none |
| the record of the watch: `cosigners` in `main/roster.json` | the group's folder, `group.org.vulti.app.shared` | read there by `app.beside.kept` and `app.cosigners.read`; `beside.blood` carries the whole list over whenever it writes that file again. `Watch.look` gives the living ones to the engine |
| which vault is meant (`marks`) | worked out of the vault's own file | `app.auto.mark_of`, the same rule (`checks/watch`, 900 checks) |

Another team or group makes the first two "not there", and the watch is then refused: what `watch-signed.py` looks at. **That it holds on a phone is not shown yet:** step 5 of the pair below.

## Profiles

The script says the kind of each of the four before the long part, and takes development ones alone: a store's goes onto no phone directly. The watch app asks for no right of its own, so the team's general one does for it, or its own. **A watch takes a development build only if it is among
the devices of that profile.** If it is not, Xcode will, with "Automatically manage signing" and the watch connected through its iPhone with Developer Mode on, offer to register the device and make a new profile. That changes the team's account: the owner's, never the script's.

## The keychain, and a copy of the folders

A copy of an app's folders has no keychain item in it. It is a way back only with the keys that the vault's files are sealed and found by. What our iPhone app does with the released app's items, by reading `60619c3ce` (`blood/ui_keys/keys.blood`, `core/device_keys.blood`,
`core/net_identity.blood`, `core/throttle.blood`, `ios/ui_shell/enclave.py`):

| Item | Ours |
|---|---|
| `identity.enclave`, `identity.software`, `identity.pq` | read. Added only where none is and the phone has no vault; **never changed, never deleted** |
| `quickkey.enclave`, `quickkey.software` (the vault's files are found and opened with it) | the same |
| `sshkey.…` | a new one is stored under its own name. **Deleted when a person deletes that SSH key in our app**: a copy of the folders does not bring it back |
| `tailcat.identity`, `tailcat.identity.iroh` (the device's addresses on the net, no vault's key) | read; **may be written again**, in the released app's form, as the released app does too |
| `get.throttle` (the count of lookups) | **written again at lookups**, in the released app's form |
| the watch's items, on the watch | our iPhone app cannot reach them. 26.9's watch app handles them as before |

So: the keys of the vault stay as they are, and two small items do not, whose loss costs no vault. No SSH key is deleted while the way back is to stay open. Two things this does not show: that the folders can be put back at all (never tried), and that the other devices take a phone
that went back in time; after any change of keys or members since the copy it is not to be used.

## For the Mac: the simulators' pair

**The pair runs arm64 alone: it says nothing of the arm64_32 part, which only an older watch runs.** Its radios are stand-ins that always say "near". Between simulators our iPhone app has to wait fourteen seconds, as 26.9 does there: `vulti-wip/watch-sim-wait`, `bbffd59f7`.

A pair of simulators of your own, made-up data, signed ad hoc. `K` is the folder for all of it. Stop at the first thing that is lost, keep the simulators, and write it.

```sh
T=$PWD VULTI=/path/to/vultisig/vulti K=$HOME/vulti-watch-upgrade; mkdir -p $K
# 1. 26.9 as the scratch app, iPhone and watch
python3 $T/checks/upgrade/scratch.py $VULTI $K/old && (cd $K/old && sh scripts/build-ios.sh)
# 2. 26.9's watch app for our iPhone app: the same names, our number. The core is that of step 1: scratch.py changes no Rust
git clone $VULTI $K/carried && git -C $K/carried checkout --detach fd40ba83ed9e228facafff53b1f6b2c90b1c0f21
VB_TRIAL=upgrade python3 $T/watch/project.py $K/carried --rust      # "... the watch's keys are org.vulti.blood.upgrade.watch"
mkdir -p $K/carried/bindings/ios && cp -R $K/old/bindings/ios/VultiFFI.xcframework $K/carried/bindings/ios/
(cd $K/carried/apple && xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release -sdk watchsimulator ARCHS=arm64 CODE_SIGNING_ALLOWED=NO SYMROOT=$K/w OBJROOT=$K/wo build | tail -3)
# 3. Our iPhone app with it, by the build of the day's compiler (BLOOD_SRC, BLOOD_STD_STORE, WORDS as always)
VB_TRIAL=upgrade VB_WATCH_CORE=released VB_WATCH_APP=$K/w/Release-watchsimulator/VultiWatch.app sh $T/ios/ui_shell/build.sh sim $K/new
```

4. Install step 1's iPhone app (scheme VultiPhone; its watch app comes with it) on the pair. A vault "This device, a watch and a QR code"; its code kept; the watch "Ready". A login with a 2FA code. Lock, unlock by the watch.
5. **Our iPhone app over it.** Before anything is pressed: is the watch app still on the watch, and which number does it say? Then: unlock by the watch, a locked Get's code. Nothing is added again.
6. 26.9 over it again (step 1 with `--number` above ours), the watch once more. Then ours once more.
7. **Without a watch app:** the same from step 4 with step 3's `VB_WATCH_APP` left out. What becomes of the app on the watch, at once and after both have started again? Then the iPhone app of step 3 over that: does the watch still help, or has
   it to be added? A simulator may differ from a watch here: write it as the simulator's.
8. Steps 4 to 6 with the Blood watch app in step 2's place: `VB_TRIAL=upgrade watch/drop-in.sh <a fresh checkout> watchos-sim-arm64`, its `VultiWatch`, and step 3 without `VB_WATCH_CORE`.

For a device project, later and on the owner's word: `VB_WATCH_CORE=released VULTI_WATCH=$K/carried` to `ios/lab/project.sh`; then `VB_TRIAL=upgrade python3 release/check.py watch-released <the iPhone app>/Watch`.

## Open

- What iOS and watchOS do with a watch's app and its stored items when the phone's app has none any more: no word of Apple's was found; developers report both. Step 7 asks the simulators.
- The real keychain, a team's signing, WatchConnectivity and the radios between the two: only the Mac, and then a watch.
- An update while the watch is out of reach: the watch gets its app later. Until then old watch app and new iPhone app talk, which is the pair of the second row above.
