# Over the released app on a real phone: the owner's steps, and the way back

2 January 2027, Android session. For the day when Blood takes the place of Vulti 26.9 on a phone (`as-update.md`). Every key in here is the owner's, and only the
owner uses it. **Not to be done yet**: `android/ui_shell/apk.sh` refuses such a build for people until the rounds are through and the security session has said yes.

What is shown so far, all on emulators: 26.9, then 27.8, then 26.9, then 27.8, with a joined watch (the Mac's emulators, `51367bc8a`). Not shown anywhere: a real
phone, StrongBox, a real fingerprint. Kills during the first start, Android 12, AutoFill, passkeys, files and a second device are in the runs that go on now.

## 0. Which key signed what is on the phone?

Android takes an update only with the same signing key. With the phone on a cable:

    adb shell pm path org.vulti.app                # the path of base.apk
    adb pull <that path> installed.apk
    apksigner verify --print-certs installed.apk   # note the SHA-256

- It is the certificate of a key that you hold: steps 1 to 4.
- It is not, for instance because the app came from Play and Play signs: only Play can update it. Then do step 5, and nothing of 1 to 4.

If anything below ends in `INSTALL_FAILED_UPDATE_INCOMPATIBLE`: **stop, and never remove the app to get past it.** Its vaults and their keys go with it.

## 1. Beforehand, before the phone is touched

1. A backup of each vault, saved off the phone, and the key or the second device that opens it at hand. Opened once elsewhere, so that it is known to work.
2. Three packages, all signed with that one key and all with the version code **5408**:
   - **Ours**: 27.8, id `org.vulti.app`, `REPLACES_RELEASED=yes`.
   - **The way back**: Vulti 26.9 from the same source as the one on the phone, with nothing changed but the version code.
   - With a watch: both for the watch too, with its own code **1000005408**.
3. `apksigner verify --print-certs` on each: the SHA-256 from step 0. `aapt2 dump badging` on each: the id and 5408.

The equal number is what makes the way back possible: Android takes an equal one, and refuses 26.9 at its own number (`VERSION_DOWNGRADE`, and then nothing has changed).

First on a phone with a made-up vault only. A phone with real vaults comes after that, as a day of its own.

## 2. Forward

    adb install -r ours.apk            # never with -d, never an uninstall

Look, in this order, and stop at the first thing that is not so:

1. It starts from the icon, and once from the recent apps. No black page.
2. "Get" finds a login, after the fingerprint.
3. The vault opens, and the number of logins is the one from before. A second vault, if there is one, too.
4. A 2FA code is right; a file opens; a passkey signs in on a test page.
5. Settings: AutoFill and passkeys still name Vulti, and a page is filled.
6. The other devices: one unlock with each, and a change goes over.
7. The watch opens the vault without a new pairing. After a way back and forth it asks for notices again: that is expected.
8. Save one new login, "takeover test".

## 3. Back

    adb install -r 26.9-at-5408.apk

The same look as in 2, and "takeover test" is there.

## 4. Forward again

`adb install -r ours.apk`, and the same look once more. Then it may stay.

## 5. If Play signed it

Internal testing in the Play Console, with the bundle of ours and a version code above every one that Play has. The way back is then a second upload: 26.9's source
with a version code higher still. Play never goes down, and it does not take an equal number. Have that bundle built and uploaded as a draft before the first one goes out.

## What to write down

Phone, Android version, whether it has StrongBox, each package's SHA-256, and for each line of 2 yes or no. A picture of whatever was not so. No vault names and no logins.
