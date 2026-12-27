# A bundle for the owner with the red look

2026-12-28, 02:57 to 03:05 +04, the Mac session. `vulti-wip/mac-parity` (`2d29ce84`) with main `e86c8f17` merged in, without conflicts: `9f81cb9d`, in a scratch clone only, not pushed. Toolkit `e7ba34a6` (the pin after the merge), the fork's Blood 0.0.23. Not committed.

## Outcome

- **The bundle is made, signed and not started.** Launch Services does not know it.
- **The look works**: a renamed copy ("Vulti Blood Red") with a made-up vault started, unlocked, and showed the list, a login and Settings in red.
- **Fast tests 559 run, 1 failed; walks 489 well, 0 not**: the same as the branch before the merge. The failure is the same one (`d_doors_tests`, "a socket that another process answers on…").
- **The branch changes no stored format, folder, keychain name or settings key.** A vault made by the build that the owner's running copy came from opens.
- **One fault seen, not mended**: while Settings is open, the list behind it is drawn wider (704 pt becomes 860).

## The bundle

| | |
|---|---|
| Path | `SCRATCH/e105/owner/Vulti Blood Screens.app` |
| Made with | `bundle.sh --screens --words` and the two helpers; no `--links`, no `--exports`, no patch |
| Signature | `org.vulti.blood.screens`, team 243DQ8379V, hardened runtime, whole; the designated requirement is the same as entry 90's |
| Size | 16,958,767 bytes in 8 files; the program 16,336,720 |
| Info.plist | the same as in the bundle made earlier tonight in SCRATCH/e103 |
| Names of the released app, in the three programs and Info.plist | 0 |
| `_vulti._tcp` | 0 |

## Would the owner's vault still open?

**By reading, the branch against main.** Outside the reports it changes only `blood/ui_app`: nothing in the core, the shell, the device keys or `own_name.blood`. One thing is newly written: a label can be set from a login's page, also one of the person's own. It goes into the label that logins have already, by the usual save.

**By reading, main since entry 90's commit** (`183e155f`, which the running copy is from). The names are the same. Main now writes more of the files again at each round and leaves more empty `.lock` files beside them. This was read by search, not line by line.

**By trying.** Entry 90's program made a vault in a test folder (2 logins, a card, a Wi-Fi network). This build's program opened it and listed the same four. Test folders use a software key: the real keychain items and the group container were not tried. The old build was not tried on a vault that this one had written.

## The fault

`App.column` takes the sheet's width while Settings is up, and the list behind uses the same measure. The branch's own `parity-mac-2/settings-light.png` shows it too. Main has the same function; main was not pictured here. The Swift picture shows the sheet alone.

## What stays, and what was not run

- Left: SCRATCH/e105, and the copy's empty group container with its scripts folder. Its settings, cache and support folder are deleted. No keychain item was found under its name.
- My windows opened without being brought to the front. The scripts saw no macOS question. The general clipboard was not touched.
- Not run: the slow tests, the dark look, the small window, anything with a second device.

`parity-bundle-mac/`: `list-light.png`, `login-light.png`, `settings-light.png`.
