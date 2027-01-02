# The app over 26.9 on an emulator: how the rounds are run

Test vaults and a throwaway signing key only. Everything here was written for `/root/work` of one machine: paths and the tap positions (720 x 1600, density 280) are its own.

What is run: an app built from the released source (tag of 26.9) with `Maker.kt.txt` in it makes a store under `org.vulti.app`, with that app's own code and this emulator's keystore. Ours goes over it under the same id, then the other again, then ours again.

1. **Maker.** Check out 26.9's source; `Maker.kt.txt` to `android/vault/src/main/java/com/vulti/app/Maker.kt`; into the manifest's `application`: `<activity android:name=".Maker" android:exported="true" android:theme="@style/Theme.Vulti" />`. Build as in `rel.sh` and `relg.sh` (x86_64, debug). Sign it with the same throwaway key as ours. `maker make 2 4` makes two vaults with 12 logins each; `maker check 2 6` opens both with 26.9's code and lists logins, decoy and Get. The last number is how many times the PIN is asked.
2. **Ours.** `mk.sh TREE NAME` builds the x86_64 library (stops on a fault, and points iroh at a relay on this machine); `packover.sh CODE OUT` packs it with `REPLACES_RELEASED=yes REHEARSE_UPDATE=1` under `org.vulti.app`. `REHEARSE_UPDATE` is for test builds alone. apk.sh's refusal stays.
3. **Emulator.** `avd-16.ini` is the AVD, `emun.sh` has the start options, `local.prop` the slow-hardware settings that Android 16 needs without KVM, `bootn.sh AVD PORT` does all of it. PIN 1234: `locksettings set-pin 1234`. `EMU=emulator-PORT` names the emulator for every script.
4. **Before the first start of ours**: airplane mode on (`settings get global airplane_mode_on` says 1), and the file `no_backup/vulti/local-only` is there, owned by the app. Otherwise it may call public relays.
5. **A round.** `KGS=kgt.sh TAG=16 EMU=… bash reh1.sh` makes the store and 26.9's preferences; install ours with `install -r`; `emrun.sh full16.sh 900` opens the first vault; `sv16.sh` and `op16.sh` are its parts; install the maker's app again with `install -r -d`; `maker check 2 6`; then ours once more.
6. **Kills.** `re-kill.sh` kills ours 0.2 to 6 s after its start, eight times, and counts which released files changed and which keys there are. It installs `r27/over-held.apk`: put ours there.

Times on a machine with four cores and no KVM: making two vaults about 10 minutes, one opening 5 to 15, a whole round about 90.

Faster: `wm density 80; wm size 180x400` while the app works with a spinner (the drawing takes most of the processor), and back to `wm density 140; wm size 360x800` to read and tap (halve the positions). Keep the screen on: `settings put system screen_off_timeout 2147483000`. A black screenshot is Android's own PIN prompt.

Still without a script: passkey, file, 2FA code, AutoFill, second device, the joined watch, and the identity's public keys before and after.
