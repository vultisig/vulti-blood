# Over the released app on a real phone: the owner's steps, and the way back

2 January 2027, Android session. For the day when Blood takes the place of Vulti 26.9 on a phone (`as-update.md`). Every key in here is the owner's, and only the
owner uses it. **Not to be done yet**: `android/ui_shell/apk.sh` refuses such a build for people until the rounds are through and the security session has said yes.

What is shown so far, all on emulators: 26.9, then 27.8, then 26.9, then 27.8, with a joined watch (the Mac's emulators, `51367bc8a`). Not shown anywhere: a real
phone, StrongBox, a real fingerprint. Kills during the first start, Android 12, AutoFill, passkeys, files and a second device are in the runs that go on now.

## 0. Before anything is installed: two looks

**A fresh backup of each vault**, saved off the phone, and opened on the Mac: the same number of logins there as on the phone. The key or the second device that opens it
is at hand. Without that, nothing below is begun.

**The signing key, read only.** Android takes an update only with the key that signed what is there. With the phone on a cable:

    adb shell pm path org.vulti.app                # the path of base.apk
    adb pull <that path> installed.apk
    apksigner verify --print-certs installed.apk ours.apk      # one after the other; and 26.9-at-5410.apk

The SHA-256 of the certificate has to be the same for all three. If it is not, stop here.

If anything below ends in `INSTALL_FAILED_UPDATE_INCOMPATIBLE`: **stop, and never remove the app to get past it.** Its vaults and their keys go with it.

## 1. The packages, signed beforehand

They come unsigned from the release session, with their SHA-256, and are not built on a Mac. The owner signs them.

All with the key from step 0 and all with the version code **5410**:

- **Ours**: 27.10, id `org.vulti.app`, `REPLACES_RELEASED=yes`.
- **The way back**: Vulti 26.9 from the same source as the one on the phone, with nothing changed but the version code.
- With a watch: both for the watch too, with its own code **1000005410**.

`aapt2 dump badging` on each says the id and the number.

The equal number is what makes the way back possible: Android takes an equal one, and refuses 26.9 at its own number (`VERSION_DOWNGRADE`, and then nothing has changed).

There is no rehearsal on a real phone with a made-up vault (the owner's decision, 2 January): the emulators with the genuine 26.9 stand for it. What they cannot show
is StrongBox and a real fingerprint, so lines 2 and 3 below are the ones to look at most closely.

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

    adb install -r 26.9-at-5410.apk

The same look as in 2, and "takeover test" is there.

## 4. Forward again

`adb install -r ours.apk`, and the same look once more. Then it may stay.

## What to write down

Phone, Android version, whether it has StrongBox, each package's SHA-256, and for each line of 2 yes or no. A picture of whatever was not so. No vault names and no logins.

## Note: an app that came from Play

Play's own key signs it, so nothing can be installed over it by cable. It goes by internal testing in the Play Console: the bundle of ours with a version code above every
one that Play has. The way back is then a second upload, 26.9's source with a version code higher still: Play never goes down and takes no equal number. That bundle is
built and lies there as a draft before the first one goes out.
