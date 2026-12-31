# Linux: for the owner

2026-12-27. What a person who decides should know. Nothing here is a finding about the released app.

1. **The session with the keyring is encrypted, in the way the keyring offers** (since 28 December): the Secret Service's `dh-ietf1024-sha256-aes128-cbc-pkcs7`. The code (`linux/ui_shell/shell/agreed.blood`; written anew on 31 December after SecretStorage and the RFCs, `reports/production/notices.md`) is new and no cryptographer has read it.
2. **No TPM yet.** The released app keeps this device's key by the TPM where there is one. The Blood app has the keyring alone, and says "software key" at the top.
3. **The network's identity lies in a file** of the app's own folder (0700), as APP-PROTOCOL.md has it ("Homes"). This list said before that it belonged in the keyring; that was wrong.
4. **The app draws through Vulkan alone.** The package asks for Mesa's drivers, one of which needs no graphics card. Without any Vulkan driver no window opens, and a notification says so. Where the processor draws, animations are off.
5. **What a program of the same account can do** is as in the released app: it can change the helper's own process or files. A program that merely connects, a copy of the helper elsewhere, and another account are refused (`checks/linux/doors.py`).
6. **A shown secret and a password field are not told to screen readers.** Their names are. The rest of the tree goes to whatever reads on the account's accessibility bus, as with any other app.
7. The names are the experiment's own (`vulti-blood`), so it can be installed beside the released app. Both ask to open `otpauth:` links; the desktop asks which.
8. **Wi-Fi Join** is by WPA with a password and open without, as on Android. WEP is not done.
