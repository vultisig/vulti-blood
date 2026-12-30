# For the cryptographer

What the Blood apps do with keys that the released apps do not. Each is to be read by a person who does this for a living before a build goes to people;
nobody has yet. Nothing here changes a primitive, a format or a derivation that a released version reads.

## 1. The network's identity on Android: a new wrapping key

- **What it guards:** `tailcat.identity`, a node's private key and a pre-shared key (JSON, about 1 KB). Whoever has it is this device on the relay. It opens
  nothing of a vault.
- **The key:** `vulti-network` in AndroidKeyStore: AES, 256 bits, GCM, no padding, encrypt and decrypt, `randomizedEncryptionRequired` left on. No question
  to the person: the network runs before the vault is open. In the TEE, not asked for in a StrongBox, since it is read as the app starts.
- **The file:** `network.bin` in the no-backup folder: the keystore's own 12 random bytes of IV, the ciphertext, 16 bytes of tag. No additional data: the key
  has this one use. Written to `network.bin.tmp`, synced, renamed.
- **How often it seals:** when the network makes or changes the identity: a handful of times in a device's life, far from any limit of random IVs.
- **Where it fails:** a keystore that throws, or a file that does not open: this run has a new identity, or the old plain file's, and nothing is written over the old. The key gone from
  the keystore: the file can never be opened, and a new identity takes its place.
- **As the seed is kept:** the same construction as `identity-pq.bin` (`DeviceKeys.java`, `made` and `opened`), which came from the released app.
- **Code:** `android/ui_shell/java/com/vulti/blood/DeviceKeys.java`, `network` (twice). **Test:** `android/ui_shell/tests/network.sh`, with a keystore made up
  on JDK 17. Not seen on a phone.

**Asked:** is additional data wanted (the alias, a version)? Is a level below the TEE (`SECURITY_LEVEL_SOFTWARE`) to be refused here, where the app now
only says so for its own keys?

## 2. The same on Windows and Linux: no new key

- **Windows:** DPAPI for this account, as the ML-DSA seed is (`windows/ui_shell/keys_win.blood`, on the Windows session's branch), with its own entropy text
  (`vulti/secret/v1\0tailcat.identity`). Whatever runs as this person can open it.
- **Linux:** an item of the system's keyring (Secret Service), beside the seed (`linux/ui_shell/on_linux/identity_linux.blood`). Whatever runs as this person can
  read it while the keyring is open.
