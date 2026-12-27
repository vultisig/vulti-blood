# In the released Linux app, but in none of the 221 Mac rows

Read from the source of the released app at `3f6bfc16`; nothing was run. Paths are under that tree; `K/` is `desktop/src/main/kotlin/com/vulti/desktop/`.

- **Wi-Fi Join.** A Wi-Fi network's page and its Get card have Join, which adds the network through NetworkManager and connects. Shown only where NetworkManager runs. `K/platform/linux/LinuxWifi.kt`, `K/ui/Common.kt` (`WifiButtons`), `K/core/DesktopModel.kt` (`joinWifi`).
- **Menu bar with keys.** File, Vault and Help menus; Ctrl+N new login, Ctrl+L lock, Ctrl+F search, Ctrl+comma settings. `K/Main.kt`.
- **Reminder when the app is not running.** A systemd user timer starts `Vulti --remind` at 10:00; it tells a running app or checks once, without a window. `desktop/packaging/linux/vulti-remind.timer`, `vulti-remind.service`, `K/Main.kt` (`remindOnce`), `K/core/Reminder.kt`.
- **Handover to the running app.** A second start passes its arguments (an `otpauth://` link, `--remind`) to the first one and exits. The Mac row only covers bringing the first to the front. `K/core/SingleInstance.kt`.
- **`otpauth://` handler by desktop entry.** The package installs the entry and its MIME type. The link itself is row 83. `desktop/packaging/linux/vulti.desktop`, `postinst`.
- **Browser registration, with its list in Settings.** At start the app registers its helper for Chrome, Chromium, Brave, Edge and Firefox, and writes a wrapper for Flatpak Chromium browsers. Snap and Flatpak Firefox are listed as "Not supported". `K/platform/common/NativeHost.kt`, `K/platform/linux/LinuxPlatform.kt` (`registerBrowserHost`), `K/ui/Settings.kt`.
- **The helper starts the app.** `vulti-relay` starts Vulti when a browser or an agent asks and it is not running. `crates/vulti-relay/src/main.rs` (`start_app`).
- **Folder shared between accounts, made by the package.** `/var/lib/vulti/shared`, where any account can add entries and only an entry's owner can remove it. Sharing itself is row 149. `desktop/packaging/linux/postinst`, `K/platform/linux/LinuxAccounts.kt`, `K/core/SharedFolder.kt`.
- **Choice of key store.** TPM 2.0, else the system keyring (Secret Service); the first that works is recorded and kept. `K/platform/linux/LinuxPlatform.kt`, `TpmKeys.kt`, `SecretService.kt`.
- **Paste on the Scan page.** Reads a code's text or a picture of it from the clipboard. `K/ui/Locked.kt` (`ScanScreen`), `K/core/DesktopModel.kt` (`scanClipboard`).
- **Take Photo with the computer's camera.** From + on the Files side, through V4L2. `K/platform/linux/V4l2Camera.kt`, `K/core/DesktopModel.kt` (`startPhoto`).
- **Password mark on the clipboard.** Tells KDE's Klipper and similar managers not to keep a copied secret. `K/platform/linux/LinuxClipboard.kt`.
- **`vulti-agent`.** A separate program without a window for an AI agent on its own server: `join`, `mcp`, `status`. It also ships for macOS and Windows, but is not part of the Mac app. `K/agent/AgentMain.kt`, `AgentMcp.kt`, `RemoteAgent.kt`.
- **A diagnostic for real machines.** Checks the platform parts (keys, keyring, user check and so on). `K/platform/PlatformCheck.kt`.
