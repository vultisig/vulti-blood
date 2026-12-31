# What a phone may do when Vulti is not in front (decision 97, part 4)

2026-12-31. Decided, and built as far as the end of this page says. First the options as they were put. The app's part is READ in our source; the systems' part is from Apple's and Google's pages (below). **Nothing was run on a phone, and no battery figure exists.**

**Recommendation: B now, and C once its cost to the battery is measured. Not D, E or F.** With B and C a phone usually has the news before it is opened; opening it, with
the goal of under a second, stays what makes it certain.

## What is at hand while the vault is locked

A locked phone can already take part in a sync: it proves which device it is, and takes in and passes on sealed changes. It learns whose they are, when, and how many; no site, name or password.
It cannot open the vault: that needs another device or the person. Nothing below changes this.

| | iPhone | Android |
|---|---|---|
| Vault locked, phone unlocked (another app in front) | the keys for a session can be used | the same |
| **Phone locked** | **they cannot**: made as "when unlocked, this device only". No session at all | they can: the keystore's keys for it have no such limit |

## Options

| | What it gives | Battery | Privacy | Effort |
|---|---|---|---|---|
| **A. As now** | iPhone: a pairing, share or unlock under way may finish. Else nothing until it is opened | none | none | none |
| **B. Finish on leaving**: the vault locks at once as today; what was just saved here still goes out, for some 20 s at most | "Saved on the phone, there on the Mac" without waiting. The commonest case | small: only after a change | none new | small |
| **C. Look now and then**: locked, some 20 s, when the system lets us | News is often there already. iOS picks the times by how the app is used, and only times with the phone unlocked help us; Android 15 minutes apart at best, later in Doze | **to be measured**: some wakes of the radio a day | relays see this device's address at times when nobody uses it, so where it roughly was | medium |
| **D. Always connected, Android alone**: a service with a lasting notification | News in seconds | highest: a connection kept all day | the same, all day; the notification shows that Vulti is there | medium, and Google must approve its use |
| **E. Woken by a push** | News within minutes, not promised: Apple advises at most two or three an hour | small | **Apple or Google learn when a vault changes**, and it needs a server of ours, which holds a list of devices. Vulti has neither | large |
| **F. iPhone keys usable while the phone is locked** (after its first unlock) | C would work at night too | as C | **weaker**: a stolen, locked iPhone could be made to use its device key | small, but wants a cryptographer |

## If the owner says yes to B and C

- The vault is never open for it, and nothing is shown: no switch, no notification. The systems' own switches for background use hold.
- C runs only if the vault has another device; it stops at the first round that brings nothing.
- **Before C lands:** a day and a night on a real iPhone and a real Android phone, with it and without. Proposed limit: 1 % of the battery a day. Over that, C is dropped.
- It asks for a background mode on iOS, which the store's answers then have to name (`reports/production/store-rules.md` says "none").

## Decided (decision 97), and built

**B is built** (`blood/ui_app/core/leaving.blood`). The vault locks as before; what goes then is the sealed log and the sealed saves, as from any locked device. It begins only after a change made on
this phone, once for each, never alone in a vault, and ends when every other device has said that it holds all of it, or after 20 s.

- iPhone: in the time iOS gives on leaving, which may be less than 20 s. **If the phone itself is locked at once, its keys go within seconds, and with them what is left of the time.**
- Android: a service of the app's own, `Leaving`, without a notification or a permission, 25 s at the most. It does not keep a phone awake whose screen was turned off: then it goes on for as long as the phone does.

**C is built and off** (`VB_LOOKS=1`; a release build refuses it). It looks only while the app is still in memory: a phone that has put it away, or has started anew, looks no more until it is opened. That is the first
version on purpose: the measurement says how often it happens.

### To measure C

Two nights and two days for each phone, one with the switch and one without; the same phone, charged to 100 % at the start, then off the cable; another device of the vault left on and locked, and one login changed on it a few times.
Leave the app by the home gesture; do not swipe it away.

| | iPhone | Pixel |
|---|---|---|
| Build | `VB_LOOKS=1` before `ios/lab/project.sh` (`ios/ui_shell/build.sh` alike) | `VB_LOOKS=1` before `workspace.sh` and again before `apk.sh` |
| Force one, to see that it works | in Xcode's debugger: `e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"<the app's id>.look"]` | `adb shell cmd jobscheduler run -f <the app's id> 97` |
| What came of each | `Library/Caches/looks.txt`, from the app's container in Xcode's Devices window | `adb exec-out run-as <the app's id> cat files/looks.txt` |
| What it took | Settings, Battery: the app's share, in the background | `adb shell dumpsys batterystats --charged <the app's id>` |

A line has the time, the battery, and one of: `left`, `back` (iPhone), `looked 3 s, 1 there, news`, `nothing`, `phone locked`, `in front`, `not in memory`, `no use`, `cut off`. No device, address or name is in it.

**It lands** at 1 % of the battery a day or less, the difference between the two days of the same phone.

### Before C is ever switched on for people

From the secure session's reading, which found nothing against C as it is, built and off:

- **For the owner:** a look each quarter of an hour tells the relay when the phone is awake and on which network it is. That belongs to the decision, beside the battery.
- iPhone: a look must also end when the phone is locked in the middle of it (`protectedDataWillBecomeUnavailable`). Today that is asked only as it begins.
- What a look brings changes files beside the vault while nobody uses the phone. The comparison of the kept files, that no one can tell the two vaults apart by them, is still to be made for that.

### What the stores are told, if C lands

- **Apple:** the background mode `fetch` and one task name in Info.plist; `reports/production/store-rules.md` says "no background modes" and changes. Nothing new for the privacy answers: no data is collected.
- **Google:** nothing. A job of the system's scheduler has no declaration, and there is no foreground service.
- **B** changes no answer at either.

### What ran

The shared part, on Linux, with devices in memory: for each of the two systems' rules, with the other device open and locked; nobody there; the app in front again; a vault on one device; nothing of the open vault left in the app's state
at any second of it. **Not run: a phone, an emulator, iOS's or Android's own part, a real network, any battery, and no look at a phone's memory after the lock.** `main.m`'s part has not met Apple's compiler. Android's packages were
built: the release build has B's service and neither C's job nor a new permission, and a release build with `VB_LOOKS=1` is refused.

Sources: Apple, [background strategies](https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app), [refresh tasks](https://developer.apple.com/documentation/backgroundtasks/bgapprefreshtask),
[background pushes](https://developer.apple.com/documentation/usernotifications/pushing-background-updates-to-your-app); Google, [periodic work](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work),
[power limits](https://developer.android.com/topic/performance/power/power-details), [service types](https://developer.android.com/develop/background-work/services/fgs/service-types), [Play's declaration](https://support.google.com/googleplay/android-developer/answer/13392821).
Ours: `blood/ui_shell/enclave.blood`, `keychain.blood`, `ios/ui_shell/main.m` (`sceneDidEnterBackground`), `DeviceKeys.java`, `Main.java` (`onStop`), `blood/ui_app/core/beside.blood`, `relay.blood`.
