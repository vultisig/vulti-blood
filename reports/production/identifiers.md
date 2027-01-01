# Identifiers of the separate apps (decision 73), for the owner

2026-12-30, release session. Read at main `63c1edf` and at the released app `vultisig/vulti` `v26.9`; nothing was
registered. The Blood apps take nothing from the released app. Every name below is **the owner's to choose and
register**; the right column is a proposal. A release build takes each from the environment (variable in
brackets) and stops when one is missing, is a lab's, or is the released app's (`release/lib.sh`).

## Decided (decision 82, 2026-12-30)

The owner: "tell them org.vulti.blood is their's, they own it". **`org.vulti.blood` is the Blood apps' identifier on
Mac, iPhone and Android.** What follows from it, in the rows below: the extensions `org.vulti.blood.autofill`,
`.share`, `.safari`, the watch `.watch`; the groups `group.org.vulti.blood.shared` (iPhone, watch) and
`<team>.org.vulti.blood.shared` (Mac, keychain); Android's application id `org.vulti.blood`, the Wear app's the same.
The lab's other names go: "Vulti Blood Screens", `org.vulti.blood.screens`, `com.vulti.blood.preview`, `.lab`.
An Apple bundle id belongs to one team: the release team must be the one that holds `org.vulti.blood`, or it is
moved there first. **Still proposals, the coordinator's to confirm:** the name people see ("Vulti Blood"), the
browsers' host `com.vulti.blood.host`, Windows' id `org.vulti.blood` and a new upgrade code, Linux's `vulti-blood`
and desktop id `vultiblood`, the Firefox id `vulti-blood@vulti.app`.

## The names an installed Blood app is found by (after 30 December's fault)

Build 26.45 (4420) is on the owner's Mac, iPhone and Pixel under `org.vulti.blood`. A build of main installed over it
on the iPhone did not open its vault: main named the data folder and the device key otherwise ("Vulti Blood
Screens/enclave", `org.vulti.blood.enclave`) than 4420 ("Vulti Blood", `org.vulti.blood`). On branch
`vulti-wip/names-4420` there is ONE place, `blood/ui_app/core/own_name.blood`, holding the release names = 4420's,
and one function (`release/names.py`) from which every script reads; a test build gets trial names derived from
them ("… Screens", "….screens", "….screens.host") and so cannot touch an installed app's data; a device build of the
iPhone always has the release names, and `ios/ui_shell/check-device.sh` refuses one that has not.

| Name | Release = 4420 | Where it was otherwise on main |
|---|---|---|
| name people see, data folder (Mac, iPhone) | Vulti Blood; `Application Support/Vulti Blood` | "Vulti Blood Screens"; iPhone also a folder `enclave` beneath (`ios/ui_shell/main.m`, Objective-C: still to change) |
| app id (Mac, iPhone) | `org.vulti.blood` | Mac `org.vulti.blood.screens` |
| shared group and service | `<team>.org.vulti.blood.shared`; `group.org.vulti.blood.shared`; service `org.vulti.blood.shared` | Mac `…screens.shared` |
| device-key keychain service | `org.vulti.blood` (Mac: the app's id; iPhone: `PHONE_KEYS`) | iPhone `org.vulti.blood.enclave` (`enclave.py`, `TestGroup.h`: the latter still to change) |
| Safari extension | `org.vulti.blood.safari` | `…screens.safari` |
| browsers' host | `com.vulti.blood.host` | `com.vulti.blood.screens.host` |
| Android package | `org.vulti.blood` (the Pixel's) | the manifest says `com.vulti.blood`; the script renames it at packaging. To Android another package is another app: its data folder and Keystore aliases (`vulti-identity`, `vulti-identity-pq`, `vulti-quick-tee`) belong to the package; also on it: the AutoFill and passkey services' component names, the reminder's action string, Play's listing and signing key (the owner's), the watch app's id |

**Version: YY.BUILD, one number that rises with every build: 26.64 and up (decision 103).** What follows is how it was before: 26.46, build 4421 (decision 84). One above the 26.45 (4420) on the owner's devices; a
system takes a package as an update only when its build number is higher, and Android, TestFlight and the stores
refuse a lower one. `release/version` on main still says build 46 until branch `vulti-wip/names-on-main` (6189eb04)
lands through session A: it sets 4421, records the installed 4420 in `release/installed`, and the release gate is red
when BUILD is not above it. The installed build numbers as the systems read them are the Mac agents' to confirm.

Also decision 84: the iOS agent may register `org.vulti.blood.screens` (the trial id of iPhone test builds, with its
extensions and group) and `org.vulti.blood.watch` for development, in the owner's team. No upload, no publication.

## Three sets of names, one function (decision 82, as the owner put it: "org.vulti.app for production and org.vulti.blood for this")

`release/names.py` gives a build its set (branch `vulti-wip/names-on-main`, 58df1816; not on main yet).

| | (1) Blood builds handed out now | (2) Trial: every test build | (3) Taking the released app's place |
|---|---|---|---|
| When | a release build (`VB_KIND=release`); every iPhone build | everything else | only with `REPLACES_RELEASED=yes`, the owner's alone (decision 74) |
| From | the constants of `blood/ui_app/core/own_name.blood` | derived from (1) by the function | the environment: `VULTI_APP_NAME`, `VULTI_BUNDLE_ID`, `VULTI_HOST_NAME` |
| Name, data folder | Vulti Blood | Vulti Blood Screens | Vulti |
| App id (Mac, iPhone) | `org.vulti.blood` | `org.vulti.blood.screens` (the iPhone: as (1); its simulator has its own container) | `org.vulti.app` |
| Shared group, service | `<team>.org.vulti.blood.shared`, `group.org.vulti.blood.shared` | `…screens.shared` | `<team>.org.vulti.shared` (Mac), `group.org.vulti.app.shared` |
| Device-key service | `org.vulti.blood` | `org.vulti.blood.screens` (Mac) | `org.vulti.app` |
| Safari extension | `org.vulti.blood.safari` | `…screens.safari` | `org.vulti.app.safari` |
| Browsers' host | `com.vulti.blood.host` | `com.vulti.blood.screens.host` | `com.vulti.host` |
| Android package | `org.vulti.blood` | `com.vulti.blood` (the manifest's own, unrenamed) | `org.vulti.app` |
| Version | YY.BUILD, 26.64 and up (decision 103) | the same | above the released 26.9 (9) |

Without the switch, `release/lib.sh` refuses the names of column (3) and `release/check.py` has the released host and
upgrade code as marks. Sets (1) and (2) never touch the released app's data: other ids, folders, groups and package.
(1) and (2) are kept apart by the derived names, except on the iPhone, where a device build is always (1).

## What a separate app needs

| Platform | Identifier | Released app | Tree today | Proposal |
|---|---|---|---|---|
| All | name people see [`VULTI_APP_NAME`] | Vulti | "Vulti Blood Screens" (Mac, Windows), "Vulti Blood" (iPhone, Android, Linux) | Vulti Blood (a store refuses a second app named Vulti) |
| Apple | team [`VULTI_TEAM`] | `5BP27CHH4Y` | `243DQ8379V` as default in ten files | the owner's; no default |
| Mac, iPhone | app bundle id [`VULTI_BUNDLE_ID`] | `org.vulti.app`; helpers `org.vulti.mcp`, `org.vulti.native-host` | Mac `org.vulti.blood.screens`, iPhone `org.vulti.blood` | `org.vulti.blood` |
| iPhone, Mac | AutoFill extension | `org.vulti.app.autofill` | `org.vulti.blood.autofill` | `<app>.autofill` |
| iPhone | Share extension | `org.vulti.app.share` | `org.vulti.blood.share` | `<app>.share` |
| Mac | Safari extension | `org.vulti.app.safari` | `org.vulti.blood.screens.safari` | `<app>.safari` |
| Watch | watch app (must begin with the iPhone app's id) | `org.vulti.app.watch` | `org.vulti.blood.watch` (a local script only) | `<app>.watch` |
| iPhone, watch | app group | `group.org.vulti.app.shared` | `group.org.vulti.blood.shared` | `group.<app>.shared` |
| Mac | app group | `<team>.org.vulti.shared` | `<team>.org.vulti.blood.screens.shared` | `<team>.<app>.shared` |
| Apple | keychain group and services | `<team>.org.vulti.app.shared`; services `org.vulti.app`, `org.vulti.app.shared` | `<team>.org.vulti.blood.shared`; services `org.vulti.blood.shared`, `.enclave` | `<team>.<app>.shared`; services `<app>.shared`, `<app>.enclave`, `<app>.network` |
| Mac | accounts folder, support folder | `/Users/Shared/Vulti` | `/Users/Shared/Vulti Blood Screens` | `/Users/Shared/<name>`, `~/Library/Application Support/<name>` |
| Android | application id [`VULTI_ANDROID_ID`] | `org.vulti.app` | `com.vulti.blood` (`.preview` when sideloaded) | `org.vulti.blood` (the Java package stays `com.vulti.blood`) |
| Wear | application id (must equal the phone's) | `org.vulti.app` | none of its own: the released watch APK with a library changed | the phone's |
| Android | Play signing key, upload key | the owner's | a throwaway key made at each build | new ones, the owner's |
| Windows | per-user ids: AUMID, single-instance mutex, uninstall key [`VULTI_WINDOWS_ID`] | jpackage's, "Vulti" | `org.vulti.blood.screens` | `org.vulti.blood` |
| Windows | MSI upgrade code [`VULTI_WINDOWS_UPGRADE_CODE`] | `6f3b1d2e-…` | none (NSIS only) | a new GUID, made once by the owner, kept for good |
| Windows | folders, publisher | `%LOCALAPPDATA%\Programs\Vulti`, `%LOCALAPPDATA%\Vulti`, "Vulti" | `…\Vulti Blood Screens`, "The Vulti contributors" | `…\<name>`; publisher = the certificate's subject |
| Windows | CNG key names, of the id (`release/names.py`, WINDOWS_…) | "Vulti device key v1", "… identity key v1" | "org.vulti.blood.screens device key v1", "… identity key v1" | "org.vulti.blood device key v1", "… identity key v1" |
| Linux | package, `/opt` folder, program, units | `vulti`, `/opt/vulti` | `vulti-blood` | `vulti-blood` (constants in the tree; no variable yet) |
| Linux | desktop id: desktop file, icon, window class | `vulti.desktop` | `vultiblood` on `vulti-wip/linux-2` (was `vulti-blood`) | `vultiblood`, **for the owner to confirm**: `vulti-blood.desktop` sorts before `vulti.desktop` and took the released app's `otpauth:` links |
| Linux | polkit action; shared folder; keyring attribute | `org.vulti.desktop.verify`; `/var/lib/vulti/shared` | `org.vulti.blood.desktop.verify`; `/var/lib/vulti-blood/shared` | as today |
| Browsers | native messaging host [`VULTI_HOST_NAME`] | `com.vulti.host` | `com.vulti.blood.screens.host` | `com.vulti.blood.host` |
| Chrome, Edge | extension id [`VULTI_CHROME_ID`, `VULTI_EDGE_ID`] | two store ids | `giombcne…` from a key whose private half was never kept | **given by each store at the first upload**; the app's host file must then name them, so: upload a draft, read the id, build the app |
| Firefox | gecko id [`VULTI_FIREFOX_ID`] | `vulti@vulti.app` | `vulti-blood@vulti.app` | as today |
| Nearby | Bonjour service, port | `_vulti._tcp`, 47823 | the same; another port when 47823 is taken | see "must not fight" 4 |

## Side by side with the released app: what must not fight

1. **AutoFill and passkeys** (iPhone, Mac, Android): both apps appear in the system's list and the person switches
   each on; neither can take the other's place. Android shows both under one label "Vulti" today
   (`AndroidManifest.xml:26,35,39`): the Blood app's services need its own name there.
2. **Browser extension**: separate host names and extension ids keep the two apart. With both extensions switched
   on in one browser, both write into the same page; identifiers cannot prevent that. To be said in the store text.
3. **Links and file types**: both claim `otpauth:`; every system then asks the person or keeps their earlier
   choice. `https://vulti.org/c` (a Vulti code read by the camera; a verified link on Android, a universal link on
   Apple): the site's `assetlinks.json` and `apple-app-site-association` list the released app only; the Blood app must not claim it as verified until the owner adds its certificate there (today the
   manifest does: `AndroidManifest.xml:22`). No file type is owned by either.
4. **Nearby**: the released service name, so the two find each other. On one computer both want port 47823: the
   second to start takes a free one, says which, and puts it behind its name. The released engine follows it
   (Linux, `reports/net/bonjour.md`, "With the released app"). Mac, iPhone, Android, Windows: not run.
5. **Data**: no shared folder, group, keychain item or registry key; an import from the released app is by the
   person's export or backup, never by reading its store.

## The owner's part

Register under the release team: the app id with AutoFill, App Groups, Keychain Sharing, Associated Domains (if
links are wanted) and the three extension ids, the watch id, the groups; create the Play app `org.vulti.blood` with
Play App Signing; make the Windows upgrade code; upload draft extensions for their ids. Steps and commands:
`release-steps.md`.
