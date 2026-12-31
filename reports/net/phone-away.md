# What a phone may do when Vulti is not in front (decision 97, part 4)

2026-12-31. For the owner to decide. No code. The app's part is READ in our source; the systems' part is from Apple's and Google's pages (below). **Nothing was run on a phone, and no battery figure exists.**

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

## The question

**B now and C after the measurement: yes or no?** Without a word it stays at A.

Sources: Apple, [background strategies](https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app), [refresh tasks](https://developer.apple.com/documentation/backgroundtasks/bgapprefreshtask),
[background pushes](https://developer.apple.com/documentation/usernotifications/pushing-background-updates-to-your-app); Google, [periodic work](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work),
[power limits](https://developer.android.com/topic/performance/power/power-details), [service types](https://developer.android.com/develop/background-work/services/fgs/service-types), [Play's declaration](https://support.google.com/googleplay/android-developer/answer/13392821).
Ours: `blood/ui_shell/enclave.blood`, `keychain.blood`, `ios/ui_shell/main.m` (`sceneDidEnterBackground`), `DeviceKeys.java`, `Main.java` (`onStop`), `blood/ui_app/core/beside.blood`, `relay.blood`.
