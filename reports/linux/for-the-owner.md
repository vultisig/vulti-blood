# Linux: for the owner

2026-12-27. What a person who decides should know. Nothing here is a finding about the released app.

1. **The session with the keyring is a plain one.** The released app goes through libsecret, which encrypts what passes between it and the keyring by a key exchange. The Blood app asks the keyring over the account's own bus without that. Another program of the same account can ask the keyring for the same item in either case; what differs is what a program that listens on that bus could see. **To be decided, or built as libsecret has it, before anything ships.**
2. **No TPM yet.** The released app keeps this device's key by the TPM where there is one. The Blood app has the keyring alone, and says "software key" at the top.
3. **The network's identity lies in a file** of the app's folder (0700), not in the keyring as in the released app. A stand-in, to be replaced.
4. **The app draws through Vulkan alone.** The package asks for Mesa's drivers, one of which needs no graphics card. Without any Vulkan driver no window opens, and only a terminal shows why.
5. **What a program of the same account can do** is as in the released app: it can change the helper's own process or files. A program that merely connects, a copy of the helper elsewhere, and another account are refused (`checks/linux/doors.py`).
6. **A shown secret and a password field are not told to screen readers.** Their names are. The rest of the tree goes to whatever reads on the account's accessibility bus, as with any other app.
7. The names are the experiment's own (`vulti-blood`), so it can be installed beside the released app. Both ask to open `otpauth:` links; the desktop asks which.
