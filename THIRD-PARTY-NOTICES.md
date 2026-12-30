# Third-party notices

Vulti Blood is an experiment: unaudited, nothing ships. Its own code is under the Apache License 2.0
(`LICENSE`). This file names the work of others that a built app, extension, installer or the web demo
holds, or that parts of this repository were written from, with each one's licence; the licences' words are
at the end. It was made by reading the build and link scripts (`reports/production/store-rules.md` says
which, and what was not checked). `checks/notices/check.sh` keeps it and the tree together.

Whoever ships a build has to carry this file with it, and show it where the released app shows its
licences. No package carries it yet but the web demo and the Linux one, each in part: see the report.

"Written after" below means: no line was copied, but the Blood code was written with the original open,
to give the same bytes and the same checks in the same order. Whether that makes it a derived work is a
lawyer's question; the notice is given either way, as the released app gives it for the originals.

## 1. In every app: Blood

| What | From | Licence |
|---|---|---|
| The compiler's runtime, the standard library (`std`) and the packages `abi`, `ui`, `gpu`, `color`, `motion`, `image`, `objc`, `cbor`, `verify`, compiled into each program; the toolkit's C, Objective-C, Java, JavaScript and shaders, compiled or packed beside it (`blood/ui_app/workspace.sh`) | [Blood](https://github.com/anomalyco/blood), by way of the fork [vultisig/blood](https://github.com/vultisig/blood). Copyright (c) 2026 Anomaly | MIT |
| `blood/net/tls`, from Blood's `pkg/tls` | the same | MIT (`blood/net/tls/LICENSE`) |

Blood's own `THIRD-PARTY-NOTICES.md` (read at the fork's commit `f29d7ce1`, the app's toolkit pin) names what
Blood in turn took from others. Of that, these are in `std`, the runtime or the packages above, and so may be
in a built app (which functions a given build reaches was not traced):

| What in Blood | From | Licence |
|---|---|---|
| Unicode tables: `std/unicode.blood`, `std/url/idna/data.blood` | Copyright © 1991-2026 Unicode, Inc. | Unicode License V3 |
| `std/compress/deflate/encode/dp.blood`, `dispatch.blood`: the match planner, written again from Zstandard's | Copyright (c) Meta Platforms, Inc. and affiliates | BSD (Zstandard's) |
| `std/compress/deflate/encode/mid.blood`: the lazy match search, written again from libdeflate's | Copyright 2016 Eric Biggers; Copyright 2024 Google LLC | MIT |
| `compiler/llvm/runtime/wasm_math.blood` (the web demo alone): from musl's `fmaf.c`, `fmod.c` | Copyright © 2005-2020 Rich Felker, et al. | MIT |
| `std/math/special.blood`, `std/math/exp.blood`: coefficients from FDLIBM | Copyright (C) 1993 by Sun Microsystems, Inc. | FDLIBM's notice |
| `std/text/f32.blood`, `f64.blood`: after Żmij | Copyright (c) 2025 Victor Zverovich | MIT |
| the same two files: after Dragonbox | Copyright 2020-2025 Junekey Jeon | Apache-2.0 with LLVM Exceptions |
| `pkg/image`: loop filters, colour coefficients and upsampling after image-rs 0.24.8 | Copyright (c) PistonDevelopers and image-rs contributors | MIT (of MIT or Apache-2.0) |
| Linux alone: `pkg/ui/linux/third_party/`: generated from wayland-protocols (`xdg-shell`, `xdg-decoration-unstable-v1`, `cursor-shape-v1`, and at the Linux app's pins `027f9d95` and `bb982646` also `xdg-activation-v1`, `fractional-scale-v1`, `viewporter`) | xdg-shell: Copyright © 2008-2013 Kristian Høgsberg; © 2013 Rafael Antognolli; © 2013 Jasper St. Pierre; © 2010-2013 Intel Corporation; © 2015-2017 Samsung Electronics Co., Ltd; © 2015-2017 Red Hat Inc. xdg-decoration: Copyright © 2018 Simon Ser. cursor-shape: Copyright 2018 The Chromium Authors; Copyright 2023 Simon Ser. xdg-activation: Copyright © 2020 Aleix Pol Gonzalez; Copyright © 2020 Carlos Garnacho. fractional-scale: Copyright © 2022 Kenny Levinsen. viewporter: Copyright © 2013-2016 Collabora, Ltd. | MIT |
| Linux alone, the same folder: `text-input-unstable-v3` | Copyright © 2012, 2013 Intel Corporation; Copyright © 2015, 2016 Jan Arne Petersen; Copyright © 2017, 2018 Red Hat, Inc.; Copyright © 2018 Purism SPC | HPND-sell-variant (the file's own header; Blood's notice file calls it MIT, and does not name fractional-scale or viewporter) |
| Linux alone: `pkg/ui/linux/protocols/`: generated from wlr-protocols (`wlr-layer-shell-unstable-v1`) | Copyright © 2017 Drew DeVault | HPND-sell-variant |

## 2. In every app: the network

`blood/net/iroh` is in no app's build yet (no app package depends on it); its rows are here for when it is.

| What here | From | Licence |
|---|---|---|
| `blood/net/iroh/quic`, all of it but our changes | [deepso7/bquic](https://github.com/deepso7/bquic) at `fe89e484`. Copyright (c) 2026 Deepso | MIT (`blood/net/iroh/quic/LICENSE`) |
| parts of `blood/net/iroh/quic/tls` and `quic/aes.blood` | Blood, by way of bquic. Copyright (c) 2026 Anomaly | MIT (`blood/net/iroh/quic/THIRD-PARTY-NOTICES.md` names the files) |
| `blood/net/iroh/relay/url.blood`, `frames.blood` | [DwieDave/biroh](https://github.com/DwieDave/biroh) at `3765cccf`. Copyright (c) 2026 DwieDave | MIT (`blood/net/iroh/relay/LICENSE.biroh`) |
| the rest of `blood/net/iroh`: written after iroh, iroh-relay, iroh-dns and noq-proto 1.7.0 | [iroh](https://github.com/n0-computer/iroh). Copyright 2025 N0, INC. | MIT (of MIT or Apache-2.0; `blood/net/iroh/relay/LICENSE.iroh`). `blood/net/iroh/THIRD-PARTY.md` has the whole table |
| `blood/net/tailcat`, `libtailcat`, `derp`, `disco`, `relaymap`, `tcaddr`, `road`: written after tailcat v0.8.0 and the Tailscale it pins | [tailcat](https://github.com/tailscale/tailcat): Copyright (c) 2020 Tailscale Inc & contributors. [Tailscale](https://github.com/tailscale/tailscale): Copyright (c) 2020 Tailscale Inc & AUTHORS | BSD-3-Clause |
| `blood/net/libtailcat/letsencrypt.blood`: Let's Encrypt's four roots, the same that Tailscale builds in (`tailscale.com/net/bakedroots`) | Tailscale, as above; the certificates are ISRG's | BSD-3-Clause |
| `blood/net/wireguard`: written after wireguard-go, Tailscale's fork | Copyright (C) 2017-2023 WireGuard LLC | MIT |
| `blood/net/tcp6`: written after gVisor's netstack (`cubic.go`, SACK, the receive path) | Copyright 2018 The gVisor Authors | Apache-2.0 |
| `blood/net/nacl`: byte for byte as `golang.org/x/crypto/nacl` | Copyright 2009 The Go Authors | BSD-3-Clause |
| `blood/net/bonjour`: written beside JmDNS 3.6.5 (jmdns), which the released desktop app uses | Arthur van Hoff, Rick Blair and the JmDNS authors (the line was not read from the package: owed) | Apache-2.0 |
| `blood/psl/list.blood`, `table.blood`: the Public Suffix List, as data | Mozilla | MPL-2.0. Unchanged but for its form; source: <https://github.com/publicsuffix/list>, and `blood/psl/list.blood` here |

## 3. In every app: the core, written after the released app's Rust

The core is a port of [Vulti](https://github.com/vultisig/vulti)'s `vulti-core` (Apache-2.0, the same
authors). Where that calls a library, the Blood was written after the library:

| What here | Written after | Licence |
|---|---|---|
| `blood/p256`, `p384`, `xchacha`, `keys`, `totp`, `seal`, `seal3` | RustCrypto: p256, p384 0.14, chacha20poly1305, sha2, sha1, hkdf, hmac. Copyright (c) The RustCrypto Project Developers | MIT (of MIT or Apache-2.0) |
| `blood/mlkem`, `mldsa` | libcrux-ml-kem, libcrux-ml-dsa 0.0.12. © Cryspen | Apache-2.0 |
| `blood/frost`, `sshroot`, `vault3/shares_*` | frost-core, frost-ed25519 3.0.0 ([ZcashFoundation/frost](https://github.com/ZcashFoundation/frost)): © Deirdre Connolly, Chelsea Komlo, Conrado Gouvea, Natalie Eskinazi. curve25519-dalek 5.1.0: Copyright (c) 2016-2021 isis agora lovecruft; portions derived from Adam Langley's Go code, Copyright (c) 2012 The Go Authors | Apache-2.0 (of MIT or Apache-2.0); BSD-3-Clause |
| `blood/genpass/bip39_english.blood`, `blood/health/words.blood`: the BIP-39 English word list, as data (SHA-256 `2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda`, the same as `bip-0039/english.txt` there) | [bitcoin/bips](https://github.com/bitcoin/bips), BIP-39, by Marek Palatinus, Pavol Rusnak, Aaron Voisine and Sean Bowe; the same list is in trezor/python-mnemonic, Copyright (c) 2013-2016 Pavol Rusnak | MIT ("This BIP falls under the MIT License", `bip-0039.mediawiki`) |

## 4. Reading pictures

| What here | Written after | Licence |
|---|---|---|
| `blood/pkg_zxing` | ZXing core 3.5.3. Copyright ZXing authors | Apache-2.0 |
| `blood/pkg_ocr`: the operations that run the card reader's two networks | ONNX Runtime 1.32.0 (what its file format and its operations mean). Copyright (c) Microsoft Corporation | MIT |
| the two networks themselves (`det.ort`, `rec.ort`) and the dictionary, where a build packs them; they are not in this repository | PaddleOCR PP-OCRv3. Copyright (c) 2016 PaddlePaddle Authors | Apache-2.0 |

## 5. One platform alone

| Platform | What | From | Licence |
|---|---|---|---|
| Linux | `libwgpu_native.so`, beside the program (decision 62) | [wgpu-native](https://github.com/gfx-rs/wgpu-native) and the crates in it; `linux/pkg/files/copyright` lists each with its text, made by `linux/pkg/notices.py` | MIT or Apache-2.0, and the crates' own |
| Linux | `linux/ui_shell/dbus`: written beside dbus-java 5.2.2, which the released desktop app uses | Copyright (c) 2005-2006 Matthew Johnson; Copyright (c) 2017-2021 David M. | MIT |
| Windows | the installer's own program and its LZMA unpacker (`windows/pkg/installer.sh`) | [NSIS](https://nsis.sourceforge.io) 3.09. Copyright (C) 1999-2023 Contributors; LZMA: Copyright (C) Igor Pavlov | zlib/libpng; the LZMA module under the Common Public License 1.0 with NSIS's special exception |
| Windows | the browser extension's folder, copied into the installer | the released app, [Vulti](https://github.com/vultisig/vulti) | Apache-2.0 |
| Android, Wear, Linux, Windows | the symbols: `android/ui_shell/res/drawable/symbol_*.xml`, and `symbols.otf` made from them (`linux/ui_shell/symbols.py`). Most shapes are Material Icons, by way of the released Android app's `Icons.kt` (`android/ui_shell/symbols.py`); the rest were drawn here. They carry Apple's symbol NAMES, none of Apple's drawings | Material Icons. Copyright Google LLC | Apache-2.0 |
| Wear OS | `wear/app.sh` makes the watch app from the released watch APK with the core's library exchanged; everything else in it is the released app's: its Kotlin, Jetpack Compose and Material 3 (BOM 2026.06.01), androidx.activity 1.12.4, Kotlin's library, JNA 5.17.0 with `libjnidispatch.so` | The Android Open Source Project; JetBrains s.r.o. and Kotlin contributors; JNA: Timothy Wall and contributors. The copyright lines were not read from the packages: owed | Apache-2.0 (JNA: of Apache-2.0 or LGPL-2.1-or-later). Their texts are in the released app's `site/licences.txt`, not here: owed |
| Mac, iPhone, Windows, Linux | the words in 11 languages (`i18n/words`), the extensions' strings and the browser extension's files, taken at build time from the released app | [Vulti](https://github.com/vultisig/vulti), the same authors | Apache-2.0 |
| Web demo | `web-demo/page/draw.js`: follows Blood's `pkg/ui/web/js/render.js` | Copyright (c) 2026 Anomaly | MIT (`web-demo/page/LICENSES.txt`) |

## 6. The licences' words

### MIT License

For each part above marked MIT, with the copyright line of its row:

The MIT License below applies to each component above marked "MIT License", with the copyright
holder and year named in that component's entry:

> Permission is hereby granted, free of charge, to any person obtaining a copy of this software
> and associated documentation files (the "Software"), to deal in the Software without
> restriction, including without limitation the rights to use, copy, modify, merge, publish,
> distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
> Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or
> substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
> BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
> NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
> DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

### Apache License 2.0

For each part above marked Apache-2.0: the words of `LICENSE` in this repository (Apache License, Version 2.0,
<https://www.apache.org/licenses/LICENSE-2.0>), with the copyright line of its row. None of those parts came
with a NOTICE file that was read here but wgpu-native's crates, whose notices are in `linux/pkg/files/copyright`;
ZXing's, PaddleOCR's and gVisor's own NOTICE files were not looked for: owed.

### LLVM Exceptions to the Apache 2.0 License (Dragonbox)

> As an exception, if, as a result of your compiling your source code, portions
> of this Software are embedded into an Object form of such source code, you
> may redistribute such embedded portions in such Object form without complying
> with the conditions of Sections 4(a), 4(b) and 4(d) of the License.
>
> In addition, if you combine or link compiled forms of this Software with
> software that is licensed under the GPLv2 ("Combined Software") and if a
> court of competent jurisdiction determines that the patent provision (Section
> 3), the indemnity provision (Section 9) or other Section of the License
> conflicts with the conditions of the GPLv2, you may retroactively and
> prospectively choose to deem waived or otherwise exclude such Section(s) of
> the License, but only in their entirety and only with respect to the Combined
> Software.

### BSD-3-Clause

For each part above marked BSD-3-Clause, with the names of its row in place of these:

```text
BSD 3-Clause License

Copyright (c) 2020 Tailscale Inc & contributors.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

### BSD License (Zstandard)

```text
BSD License

For Zstandard software

Copyright (c) Meta Platforms, Inc. and affiliates. All rights reserved.

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that the following conditions are met:

 * Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

 * Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

 * Neither the name Facebook, nor Meta, nor the names of its contributors may
   be used to endorse or promote products derived from this software without
   specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

### Unicode License V3

```text
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 1991-2026 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.
```

### HPND-sell-variant (wlr-layer-shell, text-input-unstable-v3)

With the copyright lines of the rows above in place of the first line:

```text
Copyright © 2017 Drew DeVault

Permission to use, copy, modify, distribute, and sell this
software and its documentation for any purpose is hereby granted
without fee, provided that the above copyright notice appear in
all copies and that both that copyright notice and this permission
notice appear in supporting documentation, and that the name of
the copyright holders not be used in advertising or publicity
pertaining to distribution of the software without specific,
written prior permission.  The copyright holders make no
representations about the suitability of this software for any
purpose.  It is provided "as is" without express or implied
warranty.

THE COPYRIGHT HOLDERS DISCLAIM ALL WARRANTIES WITH REGARD TO THIS
SOFTWARE, INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND
FITNESS, IN NO EVENT SHALL THE COPYRIGHT HOLDERS BE LIABLE FOR ANY
SPECIAL, INDIRECT OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN
AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF
THIS SOFTWARE.
```

### FDLIBM

```text
Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.

Developed at SunPro, a Sun Microsystems, Inc. business.
Permission to use, copy, modify, and distribute this software
is freely granted, provided that this notice is preserved.
```

### Mozilla Public License 2.0 (the Public Suffix List)

The list is used as data and is unchanged but for its form. It is under the Mozilla Public License 2.0,
<https://www.mozilla.org/MPL/2.0/>; its source is <https://github.com/publicsuffix/list>.

### zlib/libpng and the Common Public License 1.0 (the Windows installer's own program)

NSIS's licence, with the exception that lets an installer made by it be given out under any terms:
<https://nsis.sourceforge.io/License>. The text is not carried here: owed before an installer is given out.

