# Blood iOS: set-up (queue entry 1)

2026-12-27, the second local agent ("Blood iOS"). Read-only survey; nothing was built, no simulator was booted
or shut down, no window was opened, nothing was signed.

## The worktree

- A separate clone of `vultisig/vulti-blood`, branch `main`, in a new folder `vulti-blood-ios` beside the first
  agent's folder. A clone and not `git worktree add`, so that nothing is written into the first agent's `.git`
  and `main` can be checked out in both. The first agent's folder, its branch and its queue file are untouched.
- Commits: author and committer `vulti-admin`, set in this clone's own config. `gh` is active as `vulti-admin`.
- `/opt/vt/env.sh` (child-rules, "Tools") does NOT exist on this Mac. No Blood compiler was looked for or
  built: the entry says build nothing.

## The Mac

| | |
|---|---|
| Machine | Mac17,6, arm64, 18 cores, 128 GB |
| macOS | 26.6 (25G72) |
| Disk | 2.3 TB free of 3.6 TB |
| Xcode | 27.2 (27B52), the only Xcode in /Applications |
| Swift | 6.4.2 |
| SDKs | iOS 27.2, iOS Simulator 27.2, watchOS 27.2, watchOS Simulator 27.2, macOS 27.2 (also tvOS, visionOS, DriverKit 27.2) |

## Simulators (`xcrun simctl list runtimes devices`)

Runtimes: iOS 27.2 (24B8117); a second iOS 27.2 (24B91016s) that carries only the iPhone Duo; watchOS 27.2
(24S118). No older runtime is installed: nothing at the app's floor (iOS 17.4, decision 30) and no older
watchOS.

| Runtime | Devices |
|---|---|
| iOS 27.2 | iPhone 18 Pro, iPhone 18 Pro Max, iPhone 17e, iPhone Air, iPhone 17; iPad mini (A20 Pro), iPad (A16), iPad Air 11 and 13-inch (M4), iPad Pro 11 and 13-inch (M5) |
| iOS 27.2 (second) | iPhone Duo |
| watchOS 27.2 | Apple Watch Series 12 (46mm), Series 12 (42mm), Ultra 4 (49mm), SE 3 (44mm), SE 3 (40mm) |

17 devices. Two were already BOOTED when I looked, by someone else: iPhone 18 Pro Max and iPhone 17e. I left
them alone and will use neither; a simulator of my own will be one of the shut-down ones (or a new one).

All five watch simulators are of this year's models. The simulator runs arm64 on this Mac, so it does not
show the arm64_32 slice that the owner's older watch needs (decision 54): that can only be shown on the watch.

## Physical devices (`xcrun devicectl list devices`, `xcrun xctrace list devices`)

| Device | System | State |
|---|---|---|
| iPhone Air (iPhone18,4) | 26.5.2 | available (paired) |
| iPhone 15 Pro Max (iPhone16,2) | 27.2 | paired earlier, unavailable now |
| iPhone 15 Pro (iPhone16,1) | 27.2.1 | paired earlier, unavailable now |

- An iPhone IS paired with Xcode: three are known, one is reachable now (the iPhone Air).
- An Apple Watch is NOT: no physical watch appears in either list, of any model, reachable or not. The owner's
  older watch (Series 6 to 8, SE 2 or first Ultra) has not been paired with this Xcode, or its iPhone has not
  been connected with the watch on the wrist and unlocked since. FOR THE OWNER: pair it (iPhone connected and
  trusted, watch near and unlocked, Developer Mode on in the watch's Settings) before a watch entry needs it.
- Not checked: whether Developer Mode is on on the iPhone Air (would need a device call; nothing was sent to
  any device).

## Signing

`security find-identity -v -p codesigning`: 3 valid identities, all "Apple Development"; no Apple Distribution
and no Developer ID identity.

| Team | Certificate | Good until |
|---|---|---|
| 243DQ8379V | Apple Development | 17 Dec 2027 |
| 5BP27CHH4Y | Apple Development | 17 Dec 2027 |
| VZ8YL6UYJY | Apple Development | 27 Nov 2027; the keychain reports this one as REVOKED |

- Team 243DQ8379V is here: a development identity with its private key, and the team is signed in to Xcode
  (Xcode knows two teams: 243DQ8379V and 5BP27CHH4Y, neither a free team).
- Provisioning profiles on disk: 30. For 243DQ8379V: 6 for macOS and 3 for iOS, and the 3 iOS ones are the
  released app's ids (phone, autofill, share; 3 devices each). There is NO profile for a "Vulti Blood" iOS
  id and none for a watch app under this team. So the first signed iOS or watch build needs Xcode to make
  profiles (`-allowProvisioningUpdates`, which registers new app ids with Apple under the team). I have not
  done that and will ask through the queue before the first time.
- I will not sign with, or install over, the released app's ids.

## What I ran, and what I did not

Ran (13 read-only commands, no failures): `sw_vers`, `sysctl`, `df`, `xcode-select -p`, `xcodebuild -version`,
`xcodebuild -showsdks`, `xcrun simctl list runtimes`, `xcrun simctl list devices`, `xcrun devicectl list
devices`, `xcrun xctrace list devices`, `security find-identity`, `security find-certificate` (subjects only),
`security cms -D` over the 30 profiles (team, platform, id, expiry, device count).

Did not: build, sign, boot or create a simulator, talk to a device, download anything, read any keychain item's
secret, open the released app or its data.

## For the coordinating session

1. No physical Apple Watch is paired; needs the owner (above).
2. No simulator runtime at the floor (iOS 17.4). Downloading one needs your word (child-rules: no downloads).
3. `/opt/vt/env.sh` is missing here; tell me where the tools are on this Mac (the first agent must have them),
   or I look in the fork's worktrees when a build entry comes.
4. The first signed "Vulti Blood" iOS or watch build will register new app ids under 243DQ8379V; say if that
   is covered by decision 31 or needs the owner.

## Added later the same day: downloads

The owner, typed to this agent after reading the above: "you can download what you need". Taken as covering
what this agent's queue entries need on this Mac (Apple's simulator runtimes and platform support from Xcode, and
tools a build entry names); not as a word for new crates or dependencies in the product, which stay with the
coordinating session. First use: Apple's iOS 17.4 simulator runtime (`xcodebuild -downloadPlatform iOS
-buildVersion 17.4`, at low priority), started; its result is reported under Done when it ends. This answers
point 2 above.

Result: NOT installed. `xcodebuild -downloadPlatform iOS -buildVersion` was tried for 17.4, 17.5 and 18.0 (3 tries);
each answered "iOS <version> is not available for download" (exit 70). The runtimes are as before: iOS 27.2 (two)
and watchOS 27.2. So no simulator at or near the floor through Xcode 27.2's command; which older versions Apple
still offers to this Xcode I have not found out. The floor can be checked on a device instead: the paired iPhone
Air runs 26.5.2, older than every simulator here.
