## What stands between each platform and "ready" (owner's own steps apart)

Reds first; then the open cells that need work of ours. Details and sources per cell below.

| Platform | Red | Also open |
|---|---|---|
| Mac | crash dumps written; speed over the Rust; no notices/manifest, VoiceOver unheard | released-device and features runs on a Mac; stress; clean build |
| iPhone | AutoFill suggestions and list; exports in `tmp`, dumps; notices, store files | a device walk; pairing with a released app; no timing program |
| Apple Watch | no watch at setup; two calls over the Rust; notices | app build, simulator pairing, a real watch; no secret or test-door sweep |
| Android | no watch link; in-place upgrade; clipboard kept by a frozen app, pictures' wipe | a phone; look; walks; clean build |
| Wear | 32-bit build off the pin (upgrade, core, speed) | a real watch; clean build |
| Windows | released store not taken over; picture wipe patch unapplied; core speed | a PC with TPM and Hello; features and walks |
| Linux | photo of a code; released store taken over by no build; secrets; core speed | a real desktop; look; walks |
| Safari ext. | none shown | a Mac for almost everything |
| Chrome, Edge, Firefox ext. | features not all | a person in real browsers; no checks for secrets, speed, look, store form |
| Wasm app | features; a key lies unsealed in the profile, clipboard; Touch ID stand-in | no checks for upgrade, core, speed, look, testing; a real phone |

Green for the extensions under C and V means "does not apply": the zips hold no Blood code.

**Who has the red rows** (sent 31 December): Mac and iPhone crash dumps: crash session. iPhone exports and AutoFill: shell. Notices: third-party session. Android, Windows, Linux, wasm, Wear, watch: their sessions. Core speed: core session. Release builds and signing: the owner's column.

## Rows outside the platform table



| Row | State | What it rests on |

|---|---|---|

| Proofs are of the present sources | ❔ | The verification session: 96 of 96 at main `9be290b0` with `vulti-wip/review-verification` `1e3bd96e` (95 by one full regeneration, 110 minutes, the decoy-guards one apart). Green only once `1e3bd96e` is on main. |
| Pasted password leaves nothing | 🟢 wasm page, Linux; ❔ elsewhere | The secure session, `daa60c3b9`: page 6 of 15 before, 0 of 150 after a paste (published page of 31 December, 08:04 UTC); Linux freed blocks over 140 pastes 1 place before, 0 after; 600 of 600 after Lock clean; test red before, both broken copies caught. Not run: iPhone, Mac, Windows, arm64, a real phone. Android: emulator only, on an earlier build. |
| The core compared with the real Rust on the pinned compiler (565f42c7b, Blood 0.0.27) | ❔ part, 42 of 45 harnesses | `reports/fork/move-0.0.27/core.md` section 2 (`65bf5923`). Library whole, x86-64: 7,121,768 cases, 0 wrong, main `0cd6dad7`; arm64 of that commit not finished. Per the session on 31 December, 42 of 45 on main (the page still says 23); the three picture ones pass on `vulti-wip/picture-speed` only, and picture_gallery fails on main until its mend lands. |



What the decoy-guards proof does **not** show (`verification/cic/isolation/README.md`): isolation of the decoy from the real vault. It is a model; from the shipped source only the first statement of seven functions is read. Nothing about indistinguishability, other writes or reads, or information flow.
