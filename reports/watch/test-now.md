# The Apple Watch app on the owner's watch: the lines for TEST-NOW.md

The page to run is `../production/TEST-NOW.md` on main; this is where its watch part comes from.

2026-12-31. For the iOS agent, from a clean checkout of the train's tree (071fb4fd0). `arm64_32`: every watch from Series 4 on runs it. `armv7k` is not
built: those watches (to Series 3) stop at watchOS 8, below the released app's own floor. Development signing only; nothing is uploaded. Test vaults only.
**On the Mac so far (31 December, the iOS agent; `../handoff/ios/QUEUE.md`, 43):** no physical watch is seen; W2's facts are as wanted; W3 and W4 ran to their end, and
Apple's linker took the core: `libvulti_blood.a` is `arm64_32`. **Next, with no watch and nothing asked of Apple's account: W4's red icon lines, then W5a.** W5 and W6 wait for
the watch and the owner's yes. On Linux: the core's `arm64_32` code under emulation (`arm64-32.md`), the text steps of `drop-in.sh` on this tree, and
the Swift wrapper compiled for a 32-bit target.

Must be there: Xcode 27.2, Python 3.11, the team 243DQ8379V signed in to Xcode, a clone of vultisig/blood and one of vultisig/vulti; the iPhone by cable, the
watch paired with it, on the wrist and unlocked, watchOS 10.4 or later, Developer Mode on (watch: Settings, Privacy & Security, Developer Mode; it restarts).

```sh
# W0. Set the first three; run all of W0 to W6 in this one shell, from the checkout's root
export T=$PWD BLOOD=/path/to/vultisig/blood VULTI=/path/to/vultisig/vulti
export W=$HOME/vulti-watch-now V=$HOME/vulti-watch-now/vulti; mkdir -p $W/seed

# W1. Which watch: physical ones alone, never a simulator. Expect one line with watchOS 10.4 or later and developer mode enabled
xcrun devicectl list devices --json-output $W/devices.json >/dev/null; xcrun simctl list devices --json > $W/simulators.json
python3 - $W/devices.json $W/simulators.json > $W/watch.txt <<'P'
import json, sys
sims = {d["udid"] for all in json.load(open(sys.argv[2]))["devices"].values() for d in all}
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    h, p = d.get("hardwareProperties", {}), d.get("deviceProperties", {})
    if h.get("platform") != "watchOS" or h.get("reality", "physical") != "physical" or {h.get("udid"), d.get("identifier")} & sims: continue
    print(h.get("udid"), h.get("productType"), (h.get("cpuType") or {}).get("name"), "watchOS", p.get("osVersionNumber"), "developer mode", p.get("developerModeStatus"))
P
cat $W/watch.txt; export WATCH=$(head -1 $W/watch.txt | cut -d' ' -f1)
[ -n "$WATCH" ] && echo "watch: $WATCH" || echo "NO APPLE WATCH IS SEEN BY THIS MAC (simulators do not count). W2 to W4 and W5a go on without one; W5 and W6 do not."
# Not seen? Watch on the wrist, unlocked, near the iPhone; iPhone unlocked, by cable, trusted; Bluetooth and one Wi-Fi for all three; Xcode, Window, Devices and
# Simulators open on the iPhone: the watch comes under it, and asks to trust the Mac. Only then has the watch its Developer Mode switch. Then W1 again

# W2. The SDK's facts, a minute. Keep the output. Stop only if "floor 10.4" is refused, timespec is not 8 with tv_nsec at 4, or getentropy does not link
git fetch origin vulti-wip/watch-phone; mkdir -p $W/look/watch; git show FETCH_HEAD:watch/arm64-32-mac.sh > $W/look/watch/arm64-32-mac.sh
sh $W/look/watch/arm64-32-mac.sh $W/look/out sdk 2>&1 | tee $W/sdk.txt

# W3. The compiler for this target (once; not the app's compiler). One already built from 58cbbf01 (with the perl line) or 7db3d811
#     does as well for this test: go on with W4. For the next build: git -C $BLOOD worktree remove --force ${W:?W0 first}/src; rm -rf ${W:?}/bin ${W:?}/std ${W:?}/cache ${W:?}/cache-seed ${V:?}, then W3 and W4
curl -fL -o $W/seed.tgz https://github.com/anomalyco/blood/releases/download/v0.0.27/blood-0.0.27-macos-arm64.tar.gz
echo "cc95dee3f8a31e936fe7514a99278d6b0498cbb72079a117b37cb08515e1ce2a  $W/seed.tgz" | shasum -a 256 -c && tar xzf $W/seed.tgz -C $W/seed
git -C $BLOOD fetch origin vulti/targets-watch && git -C $BLOOD worktree add --detach $W/src 826127a618393ef7feab27199bdf5f9004081d37
unset BLOOD_STD_STORE BLOOD_DB BLOOD_CPU BLOOD_LTO BLOOD_CC BLOOD_RELEASE_CC BLOOD_LIBLLVM; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
mkdir -p $W/bin; (cd $W/src && BLOOD_CACHE_DIR=$W/cache-seed $W/seed/blood build --release blood.drive.main -o $W/bin/blood)
(cd $W/src && BLOOD_CACHE_DIR=$W/cache $W/bin/blood build --std-store $W/std)

# W4. The watch app's sources with the Blood core in them (a fresh copy each time)
git clone $VULTI $V && git -C $V checkout --detach fd40ba83ed9e228facafff53b1f6b2c90b1c0f21
(cd $T && PATH=$W/bin:$PATH BLOOD_STD_STORE=$W/std BLOOD_CACHE_DIR=$W/cache VB_BLOOD=0.0.27 FLOOR=10.4 watch/drop-in.sh $V watchos-arm64_32)
lipo -info $T/target/watch/device/libvulti_blood.a        # arm64_32
# The red icon and signs, not the released app's gold: a tree from before has it not in its drop-in.sh; done twice it does no harm
git fetch origin vulti-wip/watch-phone; git show FETCH_HEAD:watch/brand-watch.py > $W/look/brand-watch.py; python3 $W/look/brand-watch.py $V $T
git fetch origin main; mkdir -p $W/look/checks; for f in brand.py brand.sh; do git show FETCH_HEAD:checks/$f > $W/look/checks/$f; done
sh $W/look/checks/brand.sh $V/apple/Watch/Assets.xcassets/AppIcon.appiconset/icon-1024.png        # "0 faults". A fault: STOP, the icon is gold

# W5a. With no watch: does it compile and link? Unsigned, for no device. (With a watch, skip it)
(cd $V/apple && xcodebuild -project Vulti.xcodeproj -scheme VultiWatch -configuration Release -destination generic/platform=watchOS -derivedDataPath $W/dd-unsigned \
   ARCHS=arm64_32 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build) 2>&1 | tee $W/build-unsigned.txt | tail -20
lipo -info $W/dd-unsigned/Build/Products/Release-watchos/VultiWatch.app/VultiWatch        # arm64_32
# What a release may not hold, and what a watch app must say. "0 found, 0 other faults"; else the whole output. The word is for the one slice
VB_REHEARSAL=yes python3 $T/release/check.py watch $W/dd-unsigned/Build/Products/Release-watchos/VultiWatch.app

# W5. Build and sign for development: org.vulti.blood.watch, companion org.vulti.blood
# ONLY the scheme VultiWatch: VultiPhone in the same project makes an iPhone app under org.vulti.blood, which would replace the installed one
. $T/release/version
(cd $V/apple && xcodebuild -project Vulti.xcodeproj -scheme VultiWatch -configuration Release -destination "platform=watchOS,id=${WATCH:?no watch: W1}" -derivedDataPath $W/dd \
   ARCHS=arm64_32 ONLY_ACTIVE_ARCH=NO DEVELOPMENT_TEAM=243DQ8379V MARKETING_VERSION=$VERSION CURRENT_PROJECT_VERSION=$BUILD \
   -allowProvisioningUpdates -allowProvisioningDeviceRegistration build) 2>&1 | tee $W/build.txt | tail -20
export APP=$W/dd/Build/Products/Release-watchos/VultiWatch.app
lipo -info $APP/VultiWatch; codesign -dv $APP 2>&1 | grep -E "Identifier|Team"; nm $APP/VultiWatch | grep -c vb_mac_; nm $APP/VultiWatch | grep -c uniffi_vulti      # arm64_32; org.vulti.blood.watch; more than 0; 0
python3 $T/watch/words-watch-local.py $V --check $APP

# W6. Onto the watch, and start it
xcrun devicectl device info apps --device ${WATCH:?no watch: W1} --bundle-id org.vulti.blood.watch | tee $W/installed.txt        # what was there, into the RESULTS
xcrun devicectl device install app --device $WATCH $APP
xcrun devicectl device process launch --device $WATCH org.vulti.blood.watch
```

The iPhone app with the watch app inside, as the released one: after W5 (it registers the watch, whose profile this build needs too), in the same shell, from a
checkout that has `scripts/test-now/iphone.sh`. `W` and `BLOOD_SRC` are said for that script alone: it uses the name `W` for its own folder.
While no physical watch is seen, leave this out and build the iPhone app without `VULTI_WATCH`: signing the watch app inside may want a registered watch.

```sh
export VULTI_WATCH=$V VB_WATCH_ARCHS=arm64_32 VB_WATCH_FLOOR=10.4
W=$HOME/vulti-test-now BLOOD_SRC=$BLOOD sh scripts/test-now/iphone.sh DEVICE        # "inside" has to name Watch/VultiWatch.app
# after the iPhone's two devicectl lines, the watch gets the app from inside the one just installed (in place of W6; PHONE_APP: the "app" line's path)
xcrun devicectl device install app --device $WATCH $PHONE_APP/Watch/VultiWatch.app
xcrun devicectl device process launch --device $WATCH org.vulti.blood.watch
```

## Check first

1. The icon on the watch is the red shield, and the key on the first screen is red: nothing is gold. The watch app starts and says "Add on your iPhone", not "Set a passcode" (then the watch has none), and is still there after 10 s.
2. iPhone app `org.vulti.blood` of the same tree, a test vault open: Add device shows "Apple Watch".
3. Choose it: the watch asks "Help … unlock?"; yes: "Added", then "Ready"; the iPhone says "… added".
4. Lock, Unlock, the name, both apps in front: "Unlocked with … (UWB)" or "(Bluetooth)". Seconds from the tap to the list, three times.
5. The same more than 3 m away: the code to scan comes after about 3 s, and the vault does not open.
6. A login with a 2FA code, vault locked: Get on the iPhone shows the code, "from …"; the same as another authenticator's at that moment? The watch itself shows no code, only "Code sent":
   it gives its piece, and the iPhone makes the code by its own clock.
7. Watch off the wrist, or its app closed: no answer.
8. Quit the watch app, start it again: "Ready", and it still helps.
9. On the watch, stop helping: it goes from the iPhone's list.
10. Anything that ends the watch app: its crash log whole, from Xcode, Devices.

## Known not to work, or not known

- Without the iPhone app of this tree, under `org.vulti.blood`, the watch app shows its first screen and nothing more. The iPhone app now on the owner's phone has no watch part.
  It may be replaced (decision 89, under decision 82's conditions). Until it is, W6 shows checks 1 and 10 alone. W0 to W6 install nothing on the phone.
- The core is a library for `arm64_32` on the Mac, but no app has been linked with it yet (W5a says), and it has never run on a watch.
- Blood's own time of day is off by 179 years in what the Mac's present watch compiler makes (58cbbf01, 7db3d811); 826127a6 has it right. The watch app does
  not use it: all its dates come from the Swift.
- A processor fault in the core ends the app with no message of ours.
- After new keys the watch is left out and has to be added again. "This device, a watch and a QR code" at setup is in the app from
  `vulti-wip/watch-setup` on; tested on Linux with a stand-in for the watch, never on an iPhone.
- The speed on a watch is not known. The released Vulti app and its watch app are other apps, and are not touched.
