# The device's keys in a TPM, on Linux: for the cryptographer

30 December 2026. **OFF.** `const TPM: bool = false` in `linux/ui_shell/on_linux/keys_linux.blood`; no build that is handed out sets it. It is to be switched on only after this has been read. Until then the Linux app has its keys in the system's keyring, which the released app does where there is no TPM.

Files: `on_linux/tpm_linux.blood` (the commands, 200 lines), `on_linux/keys_linux.blood` (which keys, when; `InTpm`). The released app's: `TpmKeys.kt`, `TpmWire.kt`, `LinuxPlatform.kt` at `3f6bfc16`.

## What it does

The same as the released app. Nothing of its own was chosen.

| | |
|---|---|
| Storage key | TCG's standard template: ECC P-256, AES-128-CFB, SHA-256 names, attributes `0x00030472`, under the owner's hierarchy with an empty password. Made anew at each start, the same each time, never stored |
| Quick key | P-256, `0x00020472`: agrees (`TPM2_ECDH_ZGen`), cannot leave the TPM. The 32-byte x-coordinate goes to the core |
| Identity | P-256, `0x00040472`, ECDSA with SHA-256 (`TPM2_Sign`), cannot leave the TPM |
| Kept | in the keyring, as the released app: public and private part of each key, each with a 4-byte length, under `tpm.device.v1` and `tpm.identity.v1`. The private part is encrypted by the TPM under the storage key |
| ML-DSA seed | a software key in the keyring, `identity.pq.v1`, not under the TPM: as in the released app |
| At the start | one agreement with a key that is thrown away and one signature, both held against software. If either is wrong, the TPM is not taken |

**The one difference:** the released app goes through the library tpm2-tss. This one writes the commands to `/dev/tpmrm0` itself, so that nothing new is linked. The bytes are the same; see below. tpm2-tss also asks for the TPM's properties and for each loaded key's public part; this app does not.

## What to look at

1. **The TPM does not know who asks.** The keys have no password. The person's check is polkit's, in the app's code: another program of the same account that can open `/dev/tpmrm0` and read the keyring can use the keys, though not copy them, and polkit's question does not stop it. The released app's `docs/SPEC.md` says so of its own (the table for Windows and Linux, "What this means for 10.1").
2. **The agreed number crosses the kernel in the clear** (no encrypted session). Every buffer of this app that had it is overwritten; those of the kernel are not ours.
3. **Which keys a device has is written down** (`keys.kind`). One that says `tpm`, with no TPM to answer, is an error and never a reason for new keys. A device that has keys in the keyring keeps them when a TPM turns up.
4. A device that holds a vault and has lost its identity is told so, and nothing is made.

## What was run

On swtpm 0.7.3-0ubuntu5.24.04.1 (Ubuntu 24.04's; tpm2-tss is Ubuntu's too), behind a pseudo-terminal in the place of `/dev/tpmrm0`. **No real TPM has been asked**, by either app here.

`checks/linux/tpm.py`, 23 of 23, beside the released app's own class from its jar, on the same TPM:
- the commands that make keys, and those that load and use them, are the same bytes in both (but for the numbers that the TPM gives out);
- each uses the keys that the other made: the same points, the same agreed number, signatures that OpenSSL accepts;
- 47 agreements are OpenSSL's, 6 with one zero byte in front and 1 with two, and 7 again from a TPM that leaves such zeros away; 40 signatures;
- a point off the curve, a short one, a busy TPM, a fault, three wrong lengths, another TPM, none.

Five copies broken on purpose fail it: other attributes of the storage key, a quick key that may leave the TPM, zeros not filled in, r and s exchanged, a busy TPM not asked again.

`checks/linux/tpm_app.py`, 11 of 11, the app itself with the switch on: keys made, a vault made, opened after a new start with the same keys; no TPM then; no TPM ever; a TPM that comes later; one that computes wrongly; and the switch off, where the TPM is not opened.

## Not done

- A real TPM, its speed, and an account that is not in the group `tss` (it has no access, and gets the keyring).
- "Key storage" in Settings does not say TPM yet.
- A device of the released app is not taken over: its items have another name (`app` = `vulti`).
