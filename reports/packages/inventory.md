# Third-party packages: what each target links, and what becomes Blood

**State, 2026-12-27:** port 1, the card reader, is done on x86-64 (`ocr.md`). Port 2, ZXing, reading and writing, is done on x86-64 (`zxing.md`). Port 3, D-Bus, is the Linux desktop session's. PDFBox is not ported: `pdf.md` says what would serve instead. The desktop came into scope after this was written (decision 60).

2026-12-27, for decision 58, point 7. The released app `vultisig/vulti` at `3f6bfc16`, READ. An experiment; nothing ships.

**Three packages of any size are still ours to carry: the Android card reader (ONNX Runtime and two PaddleOCR models), ZXing (QR and PDF417), and PDFBox. The core's crates and tailcat are ported; iroh goes by decision; the rest is the platform's, or goes with the Kotlin.**

Read with it: the app's own `docs/DEPENDENCIES.md` names all 136 crates, 27 Go modules, 80 Android and 110 desktop libraries. Here a transitive package stands with the direct one that brings it. Sizes: MEASURED ones are from `reports/android/size-arm64.md` (arm64, stripped) and `reports/handoff/mac/baseline-sizes.md` (Mac, link map); I reran none. "Not measured": no jar or APK is on this machine.

## The card reader, and everything else that sees a camera, a document or NFC

- **"Scan card" is not a vendor's card SDK.** `PaddleOcr.kt` (209 lines) shrinks the photo, runs one network that finds words and one that reads them, and puts the words in lines. `CardScan.kt` takes number (Luhn), expiry and name from the lines. "Scan ID" reads the PDF417 on a licence with ZXing first, then the same text reader; its rules (`idscan`) are ported already.
- **It has models: two, 11,481,224 bytes** (`det.ort` 2,469,120, `rec.ort` 9,012,104) and a dictionary of 190. They are data and stay as they are, byte for byte.
- **What runs them is Microsoft's ONNX Runtime 1.32.0**, the app's own cut-down build. The two graphs use 29 kinds of operation by the app's own list, all textbook: convolution, batch normalisation, matrix product, softmax, resize.
- **So a port is honest work**: write those operations, not the runtime. The answers cannot be the same bit for bit (float sums in another order); the test is the numbers within a stated distance AND the same boxes, words and lines.
- **NFC: none**, on no platform. Camera: CameraX on Android, AVFoundation on Apple; both are doors to the hardware.
- Apple reads text and codes with Vision and CIDetector, draws PDFs with PDFKit: the system's, nothing in the bundle.

## Every dependency

### The core (Rust; in every app)

| Package, version | Licence | What the app calls | Size | What to do |
|---|---|---|---:|---|
| p256 0.14, p384 0.14 (RustCrypto) | Apache-2.0 or MIT | ECDH, ECDSA, scalars, points | Mac 50,182; 85,989 | **ported**: `blood/p256`, `p384` |
| libcrux-ml-kem, libcrux-ml-dsa 0.0.12 | Apache-2.0 | ML-KEM-768, ML-DSA-65 | Mac 170,533; 185,408 | **ported**: `blood/mlkem`, `mldsa` |
| curve25519-dalek 5.1.0 (and 4.1.3), frost-ed25519 3.0.0 | BSD-3; Apache-2.0 or MIT | SSH keys two devices sign with | Mac 103,915; 41,700 | **ported**: `blood/frost`, `sshroot` |
| chacha20poly1305 0.10, sha2 0.11, sha1 0.11, hkdf, hmac 0.13 | Apache-2.0 or MIT | sealing, digests, codes | in the core's 6,198,003 | **ported**: `blood/xchacha`, `keys`, `totp`; the rest Blood's `std.crypto` |
| rand_core 0.10, getrandom 0.4, zeroize 1 | Apache-2.0 or MIT | the system's random bytes; wipes | same | **ported**: `std`; the fork's `@scrub` |
| serde, serde_json 1 | Apache-2.0 or MIT | every stored and sent JSON | same | **ported**: `blood/sjson` |
| psl 2.1.265 | MIT or Apache-2.0; the list MPL-2.0 | a site's registrable name | same | **ported**: `blood/psl` (the list is data) |
| base32 0.5, hex 0.4, thiserror 1 | MIT or Apache-2.0 | text forms, errors | same | **ported** inside the modules |
| uniffi 0.33 | MPL-2.0 | the Swift and Kotlin interface | Swift side 659,869 | **replaced**: `mac/blood-ffi`, `bindgen/vbgen` |
| ciborium, ml-kem, ml-dsa, ed25519-dalek | - | the app's tests only | 0 | not shipped |

### Network

| Package | Licence | What for | Size | What to do |
|---|---|---|---:|---|
| tailcat 0.8.0 with Go's runtime and 27 modules (gVisor, wireguard-go, x/crypto ...) | BSD-3 and others | devices reach each other | arm64 17,235,496; Mac 15,205,868 | **ported**: `blood/net` (arm64 1,875,768). gliderssh, sftp, pty, u-root, go-shlex: linked by Go, never called: **dropped** |
| iroh 1.7.0, about 240 crates (tokio, rustls, ring, reqwest) | Apache-2.0 or MIT | a second way | arm64 8,522,032; Mac 6,994,527 | **drop** (decision 58) |
| jmdns 3.6.5, slf4j-api 2.0.17 (Windows, Linux) | Apache-2.0; MIT | find devices on the local network | not measured | **ported**: `blood/net/bonjour`, run against JmDNS |

### Mac, iPhone, watch

No Swift package. Only Apple's frameworks: **keep, they are the platform's** (keychain, Secure Enclave, Face ID, camera, AutoFill, Vision, PDFKit, QuickLook, notifications, watch link). None of their bytes are in the app. SwiftUI is being replaced by the Blood toolkit, elsewhere. **Vision stays**: the ported text reader would add 11.5 MB of models to these apps. Which reads better was not tried.

### Android phone

| Package, version | Licence | What the app calls | Size, arm64 | What to do |
|---|---|---|---:|---|
| **ONNX Runtime 1.32.0**, own build | MIT (and what it includes) | `PaddleOcr.kt`: two sessions, `run` | about 3.1 MB a slice, by the app's document; not built here | **PORT 1** `blood/pkg_ocr` |
| PaddleOCR PP-OCRv3 models | Apache-2.0 | the two networks | 11,481,224 | keep: data |
| **ZXing core 3.5.3** | Apache-2.0 | read: QR in camera frames and pictures, PDF417 on licences; write: QR | not measured | **DONE** `blood/pkg_zxing`, writing too: `ui_app/core/qr.blood` writes bytes only, so larger codes than the app's |
| JNA 5.17.0 | Apache-2.0 or LGPL-2.1 | Kotlin calls the core and tailcat | 165,992 | **drop**: no Kotlin core left to call from |
| CameraX 1.4.2 (camera2, lifecycle, view) | Apache-2.0 | preview, frames, a photo | 33,840 native; Java not measured | **keep a door**: Android's Camera2 directly is possible, a rewrite in Java, not Blood |
| androidx.biometric 1.1.0 | Apache-2.0 | `BiometricPrompt` | not measured | keep, the platform's; a door of its own needs only the framework's class |
| androidx.credentials 1.6.0 | Apache-2.0 | passkeys for other apps | not measured | keep: Android's interface for providers |
| Compose BOM 2026.06.01, Material 3, activity 1.12.4, fragment 1.8.5, Kotlin, coroutines | Apache-2.0 | every screen | not measured | **replaced** by the Blood toolkit (Android session) |
| The other AndroidX libraries in the APK (appcompat, exifinterface, print ...) | Apache-2.0 | nothing directly: brought by those above | not measured | go with them |

### Wear OS

JNA, Compose, activity: as on the phone. Nothing of its own.

### Browser extensions, landing page

**None.** Plain JavaScript (147,142 bytes in three files), no npm package, no bundled library; the site's seven pages load none.

### Windows and Linux desktop (not in decision 58's list of targets)

| Package, version | Licence | What the app calls | What to do |
|---|---|---|---|
| Compose Desktop 1.12.2, Skiko 0.150.2 (Skia), coroutines, a Java 17 runtime | Apache-2.0; BSD-3; GPL-2 with exception | screens | replaced by the toolkit, if the desktop is wanted |
| **PDFBox 3.0.8**, fontbox, pdfbox-io, commons-logging | Apache-2.0 | `PdfPages.kt`: open from memory, count, page box, draw at 110 dpi | **PORT 4**, the largest: fonts, images, shadings, blending. Months, not days |
| ZXing 3.5.3 | Apache-2.0 | as Android, and every code in one picture | done |
| **dbus-java 5.2.2** | MIT | lock and sleep signals, notifications, joining a Wi-Fi network | **PORT 3** `blood/pkg_dbus`: the message format, the login, calls and signals |
| JNA, jna-platform 5.17.0 | Apache-2.0 or LGPL-2.1 | libsecret; Windows' own calls | drop: Blood calls C itself |
| jmdns | Apache-2.0 | above | ported |
| uds_windows, serde_json (`vulti-relay`) | MIT; Apache-2.0 or MIT | the browser's and agents' relay | **ported**: `blood/helpers` (Windows not run) |

## The ports, ranked

By bytes that leave the app, then by risk.

| | Port | Leaves | Our code, estimated | Proof | Risk |
|---|---|---|---|---|---|
| 1 | Card reader: ONNX Runtime | about 3.1 MB a slice | 1,500 lines; reads the app's own `.ort` files | the original on the same inputs: both networks' numbers (largest distance stated), then boxes, words, lines the same; damaged model files refused; broken copies; ms against the original, 1 and 4 threads | **speed.** The original picks AVX-512 kernels at run time, Blood builds for a plain processor. On phones both have only NEON, but there is none here |
| 2 | ZXing: QR and PDF417 | the jar | 3,500 lines | the jar on the same pixels: same text or both none, clean, turned, blurred, noisy, damaged; QR written module for module | exactness: it is heuristics, and "none found" must agree too |
| 3 | D-Bus | the jar | 900 lines | dbus-java's bytes both ways; a real `dbus-daemon` on this machine | low; but only the Linux desktop gains |
| 4 | PDF pages | the jars | tens of thousands | pixels against PDFBox | very high; hostile files. **I advise against it**: poppler on Linux or the browser's own viewer would do |

Baseline of port 1's original here (ONNX Runtime 1.29.0, which this machine had; the app has 1.32.0), Xeon 2.1 GHz with AVX-512, median of 15: finding words at 960 x 608, 277 ms on one thread, 89 on four; reading one word 320 wide, 59 and 19.

## Fetched (decision 59)

| What | From | SHA-256 |
|---|---|---|
| `com.google.zxing:core:3.5.3`, jar | Maven Central, SHA-1 as published there | `8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82` |
| the same, sources | Maven Central | `f983454400d73652ad5236413ba7eba48072e042982a84b10e1468506f4b28ae` |
| `onnxruntime` 1.32.0, Linux x86-64, Python 3.13 | PyPI | `02ea12a28c069ea8510093d95a7f6ff8126bfd9fc5c0d3381c03b80fb2b424ba` |
