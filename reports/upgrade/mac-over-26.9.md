# Blood over 26.9 on a Mac: before, back, and what to switch on anew

2027-01-01. A plan. No Mac has had the real names replaced; what was seen was under scratch names (`in-place-mac.md`), one Mac alone. Every line marked ° has not been run on a Mac.
**No cryptographer has read Blood's code.** A rehearsal does not change that.

Names of 26.9 on a Mac: `/Applications/Vulti.app`; its folder `~/Library/Application Support/Vulti` (OWN); the group's `~/Library/Group Containers/<team>.org.vulti.shared` (GROUP); its settings `org.vulti.app`. The keys are in the keychain and in the Secure Enclave: they cannot be copied, and no step here writes, moves or deletes one. **A copied folder opens on this Mac alone.**

## What the build has to be

- The same team as the installed app, and the same certificate. The keychain's items and GROUP go by the team. macOS's own permissions go by what the signature says: a development build by its certificate, so with another one camera, folders and the login item are asked for again°, and an item that lies in the older login keychain may ask for the Mac's password°.
- The three ids of 26.9 (`org.vulti.app`, `.autofill`, `.safari`), its group, and a profile that has them. `bundle.sh` refuses that team today, on purpose.
- It is a release build (`REPLACES_RELEASED=yes`), with other switches than the rehearsed test builds. So it runs once under the scratch names with the release's switches before anything else.

## Before, all on one day

1. **All the vault's devices on 26.9 and level:** open them beside each other, wait until the newest login is on each. Nobody waits for an answer: nothing in the inbox, no login to review.
2. **An encrypted backup** (Settings, Backup and export), to a place that is not this Mac. Check it: on a device with no vault of its own, or in a second account of a Mac, choose Import backup and open it with its keys. A file that was never opened is not a way back.
3. **Three devices: an emergency key,** made now with all three there; then open the vault with one device and that key, once. Until one is made three devices have none. It ends when a device is added or replaced, or another key is made.
4. **Passkeys:** they are in the backup. Note which sites have one, and that each has another way in.
5. Write down: the number of entries; whether the SSH agent is on; which browsers have the extension; whether AutoFill is on.

## The copy, both apps closed

Quit Vulti by its menu. In Terminal nothing may be left of it: `pgrep -lf /Applications/Vulti.app` says nothing. Then, to a folder on this Mac's own encrypted disk:

```sh
umask 077; D=~/vulti-before-$(date +%Y%m%d-%H%M); mkdir "$D"
ditto ~/Library/Application\ Support/Vulti "$D/own"
ditto ~/Library/Group\ Containers/<team>.org.vulti.shared "$D/group"     # macOS asks whether Terminal may: yes
ditto -c -k --keepParent /Applications/Vulti.app "$D/Vulti.app.zip"     # a zip: see the end
[ ! -d /Users/Shared/Vulti ] || ditto /Users/Shared/Vulti "$D/accounts"     # what the accounts of this Mac share, if it is there
defaults export org.vulti.app "$D/settings.plist"
diff -rq ~/Library/Application\ Support/Vulti "$D/own"; diff -rq ~/Library/Group\ Containers/<team>.org.vulti.shared "$D/group"
T=$(mktemp -d); ditto -x -k "$D/Vulti.app.zip" "$T" && codesign --verify --deep --strict "$T/Vulti.app"; rm -r "$T"     # the zip is whole
```

The last two lines have to say nothing but sockets. The copy is as private as the vault. It is for days, not for keeping: taken away when the Mac has been good for a week.

## The replacing

1. Move `/Applications/Vulti.app` away (it is in the copy), put the new app there under the same name.
2. Start it. **Wait for the first page and do nothing.** It has to offer Unlock. "Add vault", or a page that says that a key changed: quit, and go to "Back". Make no new vault.
3. Unlock with the other device beside it. The number of entries as written down; five logins, a card, a file, a 2FA code by eye.
4. Save one made-up login; see it come to the other device; delete it there; see it go here.

## Before and after, without an export in the clear

No CSV of a vault in use: it would lie on the disk with every password in it. Instead, the same list twice, once in 26.9 just before and once in Blood just after, and a phone on 26.9 beside both as the witness:

1. The number of entries: of all, and of each kind (logins, cards, notes, files, passkeys). The same number on the phone.
2. The health page's figures: how many weak, reused, old. They are made from every password, so one that is damaged or missing moves them. Not wholly by the same rules: ours also flags a password that holds the login's own site or user name, so Blood's figure may be a little higher, never lower. The letters' "All" counts rows, and a site with several logins is one row, in both apps.
3. The devices and the vaults by name, and who shares.
4. Ten entries by eye, chosen before and the same after: the oldest, the newest, the longest note, one with letters beyond English, a card, one with a 2FA code (the code equal to the phone's at the same moment), one with password history, a file opened, a passkey used.
5. An encrypted backup made in 26.9 before, and one in Blood after, each opened once elsewhere with the key: the same numbers in both. They are also the way back of last resort.
6. The folders: names and sizes of both, `find . -type f -exec shasum -a 256 {} +`, before and after. Nothing that was there may be gone. Hashes of sealed files change at a save; that they changed says nothing.
7. One made-up login saved on each side comes to the other, and its deletion too. Then 1 again.

Any difference in 1 to 5: save nothing more, take no second try, go to "Back".

## Back

**First way, for anything that is wrong but where the vault still opens: the app alone.** Quit Blood, its login item too; unpack 26.9's zip and put it back under its name; start it; unlock. It reads what Blood wrote, and has what was saved meanwhile. Seen on a Mac under scratch names with one team and one certificate, and on Linux with 26.7 and 26.9. The files that Blood added (`had-vault` and locks) lie there unused.

**Second way, only if the vault does not open in either app: the folders too.** Close both apps. Move OWN aside; move what is in GROUP aside, and not GROUP itself, which is the system's; `ditto` both back from the copy; then 26.9. (`/Users/Shared/Vulti` stays as it is: both apps read it, and other accounts of the Mac may have written there since. Its copy is for a folder that is gone or damaged.) What was saved on this Mac since the copy is then only on the other devices, and comes back from them at the next meeting. For Blood such a return was run on Linux beside 26.9 and lost nothing; with 26.9 itself as the one that goes back it has not been run°.

**Third way: this Mac is lost to the vault.** The other two devices open it together and take the Mac as a new one. With only one left, the emergency key.

Never: delete the vault, press "new key", or add this Mac again, before the first two ways were tried.

What Blood writes that 26.9 then reads: this vault's slot (one file) at every save, the other slots' times, the public half (`vault.bin`), the quick copy for Get, the log beside the vault, the roster. All are in 26.9's own forms. Not read by 26.9 afterwards, or begun anew: the device's name is written again by each app.

## What to switch on again

Same id, same team, same place, same settings: most of it stays. To look at, in this order:

| | What happens | What to do |
|---|---|---|
| AutoFill (System Settings, General, AutoFill & Passwords) | the extension is another program under the same id; in the rehearsal macOS listed it only after it was told of the app again | look whether Vulti is there and on; if not, open the app once more, or log out and in° |
| Safari's extension | the same id, another extension | Safari, Settings, Extensions: tick it, allow the websites again° |
| Chrome, Edge, Brave, Arc, Vivaldi, Firefox | the app writes its own host file; the extension of 26.9 is refused by it until ours is there | remove the old one, add the one that the app's page "Browsers" shows; then one sign-in° |
| SSH agent | its switch and its socket have the same name, so `~/.ssh/config` stays | one `ssh -T` to a made-up or harmless host; a Touch ID answers° |
| Opens at login | tied to the SSH agent, in both apps | System Settings, Login Items: once, not twice° |
| The agents' helper (`vulti-mcp`) | the same path and name | **what an agent or a bot was allowed is not read: allow each again, or not** |
| Camera, Documents folder, local network, notifications | may be asked once more | as they are needed |
| Generator, save to shared, lookups' limit, help seen | read | nothing |
| iroh, if it was turned off | on again, by design | Settings, if it is to be off |

## The order of the devices, and how long both may live together

Mac, then iPhone, then Pixel. The Mac first: its folders can be copied and put back by hand, which a phone may not allow; the phones stay as they are and can open the vault without it. **The next device only after a week in which the one before opened, saved, filled and met the others every day.** Never two at once; never the last device on 26.9 before the other two have been good.

A mixed vault has no end by design: both speak one protocol, and Blood leaves out what a 26.9 does not know. What is known is shorter: runs of minutes and some hundred changes on Linux. So for as long as it is mixed: no device added, removed or replaced, no new emergency key, no renaming, no new person to share with, no co-signing watch added, and a new backup each week.

## Not shown yet

A release build of any kind over a 26.9 store; the real names; another certificate; passkeys across the change; AutoFill, Safari and the browsers after it; the Mac on Blood beside a phone on 26.9; items in the older login keychain. Queue entry 198 is for these.

## Keep an old app as a zip, not as a bundle

A kept copy of an older app has the same identifier as the installed one. macOS finds it even when its folder is named
otherwise (`.bundlecopy`), lists it under System Settings, "Set Up Codes In", and may open it for a link: an old app beside
the new one, on the same folders. So: zip the app (`ditto -c -k --keepParent`), look that the zip opens and its signature is
good when unpacked, then take the bundle away. Taking it off the system's list alone holds only until Spotlight finds it again.
For the way back: quit the browsers, then Vulti; unpack, put the one app into /Applications, open no other copy.
