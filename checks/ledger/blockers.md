## What stands between each platform and "ready" (owner's own steps apart)

Reds first; then the open cells that need work of ours. Details and sources per cell below.

| Platform | Red | Also open |
|---|---|---|
| Mac | speed over the Rust | released-device and features runs on a Mac; stress; clean build |
| iPhone | AutoFill suggestions and list; exports in `tmp` | a device walk; pairing with a released app; timing not run |
| Apple Watch | watch app with the new core not built | app build, simulator pairing, a real watch; secrets and test-door checks not run on a built app |
| Android | no watch link; in-place upgrade; clipboard kept by a frozen app, pictures' wipe | a phone; look; walks; clean build |
| Wear | 32-bit build off the pin (upgrade, core, speed) | a real watch; clean build |
| Windows | released store not taken over; picture wipe patch unapplied; core speed | a PC with TPM and Hello; features and walks |
| Linux | photo of a code; released store taken over by no build; secrets; core speed | a real desktop; look; walks |
| Safari ext. | none shown | a Mac for almost everything (steps in `reports/ext/bar.md`) |
| Chrome, Edge, Firefox ext. | download 8 % larger | mends on `vulti-wip/ext-bar` to land; nobody has used a screen reader; stores not run (owner) |
| Wasm app | features; a key lies unsealed in the profile, clipboard; Touch ID stand-in | no checks for upgrade, core, speed, look, testing; a real phone |

Green for the extensions under C and V means "does not apply": the zips hold no Blood code.

**Who has the red rows** (sent 31 December): Mac and iPhone crash dumps: crash session. iPhone exports and AutoFill: shell. Notices: third-party session. Android, Windows, Linux, wasm, Wear, watch: their sessions. Core speed: core session. Release builds and signing: the owner's column.

## Rows outside the platform table



| Row | State | What it rests on |

|---|---|---|

| Proofs are of the present sources | ❔ | The verification session: 96 of 96 at main `9be290b0` with `vulti-wip/review-verification` `1e3bd96e` (95 by one full regeneration, 110 minutes, the decoy-guards one apart). Green only once `1e3bd96e` is on main. |
| Pasted password leaves nothing | 🟢 wasm page, Linux; ❔ elsewhere | The secure session, `daa60c3b9`: page 6 of 15 before, 0 of 150 after a paste (published page of 31 December, 08:04 UTC); Linux freed blocks over 140 pastes 1 place before, 0 after; 600 of 600 after Lock clean; test red before, both broken copies caught. Not run: iPhone, Mac, Windows, arm64, a real phone. Android: emulator only, on an earlier build. |
| The core compared with the real Rust on the pinned compiler (565f42c7b, Blood 0.0.27) | ❔ part: x86-64 done, arm64 of main owed | `reports/fork/move-0.0.27/core.md` (`e7484a5bb`): main `286eda071`, 7,121,768 cases, 24 parts, two seeds, both back ends, 0 wrong. 45 of 45 harnesses, 3 on `vulti-wip/picture-speed`. Speed red on main until that branch lands; there one row stays over (totpFromSecret 1.16, closed by the coordinator as the price of a safety measure). |



What the decoy-guards proof does **not** show (`verification/cic/isolation/README.md`): isolation of the decoy from the real vault. It is a model; from the shipped source only the first statement of seven functions is read. Nothing about indistinguishability, other writes or reads, or information flow.
