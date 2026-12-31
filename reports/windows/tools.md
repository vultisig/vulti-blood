# Tools fetched for the Windows build (decision 59)

All run on Linux and none goes into the app, except that 100 lines of our own start-up code and Microsoft's import libraries are linked.

| What | From | Version | SHA-256 |
|---|---|---|---|
| Blood, the seed | github.com/anomalyco/blood, release | 0.0.23 linux-x86_64 | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as its SHA256SUMS says |
| llvm-mingw (clang 20.1.8, lld, llvm-lib, llvm-dlltool; not its headers or libraries) | github.com/mstorsjo/llvm-mingw, release | 20250709, ucrt, ubuntu-22.04-x86_64 | `60cafae6474c7411174cff1d4ba21a8e46cadbaeb05a1bace306add301628337` |
| PowerShell, to read and try `by_hand.ps1` here; for the checks alone | github.com/PowerShell/PowerShell, release | 7.4.6, linux-x64 | `6f6015203c47806c5cc444c19d8ed019695e610fbd948154264bf9ca8e157561` |
| Windows SDK, headers | api.nuget.org, Microsoft.Windows.SDK.CPP | 10.0.26100.1742 | `cea18bcdb33096a94e441a8fdf2db138e356b020a1b5f27d6ddfea1bcec48eb2` |
| Windows SDK, import libraries for x64 | api.nuget.org, Microsoft.Windows.SDK.CPP.x64 | 10.0.26100.1742 | `5d6f15177ff6a8bf7d8ac67b4cf204376fa0d6a09c103bb9e7d6250c4ec8a4b1` |
| vkd3d-proton (Direct3D 12 for Wine; Wine 9's own cannot read our shaders, which are DXIL) | github.com/HansKristian-Work/vkd3d-proton, release | 2.14.1 | `ac70ccfe01d610b51ca67a0a44e4f24f5da29c665facc0c2faf47e0818d23168` |
| DXVK, for its `dxgi.dll` | github.com/doitsujin/dxvk, release | 2.6.1 | `7ee0bef415910c943d3bda47d9d6821b9c8ca7a74f1e9f6151707d268cf3ce7f` |
| getrandom, source, to read which call it makes | static.crates.io | 0.4.3 | as the released app's Cargo.lock pins it |
| fonttools (the runner: the wheel for Python 3.12, `10d88e55330e092940584774ee5e8a6971b01fc2f4d3466a1d6c158230880796`), skia-pathops, to make the font of symbols | pypi.org | 4.61.1, 0.9.0 | `64102ca87e84261419c3747a0d20f396eb024bdbeb04c2bfb37e2891f5fadcb5`, `6a844c95984b60bc4c24de5a4c6eac51a040403e2f0ca42330695f9b1352e6ed` |
| Wine 9.0 with its 32-bit half (the installer's stub is 32-bit), Mesa's software Vulkan, Xvfb, xdotool, NSIS 3.09, zstd | Ubuntu 24.04 | the archive's | apt's check |
| wixl and msitools, to make the MSI; faketime, for its times | Ubuntu 24.04 | 0.103+repack-1build3, both; 0.9.10-2.1 | `e4b3b395c47ea87d8f74244dccdb242dd8ad80c3632bee101ffe85882cc66a2c`, `a524b4ee9abc2d7d1d3cb0fd4a7629510285eb5c5271acab73c5c69e21eb1f58`, `665f136637004d2f1c9af0cef03b9070ea6a68087c167b83ec6417095530d3f5`, apt's check |
| The crates that `mac/differential` pins | crates.io | locked | cargo's check |
| Kotlin's compiler, to run the released app's own `Reminder.kt` (`checks/windows/reminder.sh`) | repo1.maven.org, kotlin-compiler-embeddable, kotlin-stdlib, kotlin-script-runtime, kotlin-daemon-embeddable | 2.4.21, as the released app's build | `ef19419c765e7ac8404465fa026ca8fc4dbb8a822de0fc79aa53c8dce29f1d02`, `bd8250210584cb659847dce9cda660f8e9906e5def7fbebcea93dc6dcb6a88a3`, `a658cf5902a1525a06c264a5e42b437e97a6679ddeef8ca641246f270cf6a013`, `7b3ef24674e5bcffcadfc4e43202ea314194939ecbcdd90a4770b2f1b04e0d07` |
| what it needs beside | the same: kotlinx-coroutines-core-jvm 1.8.0, annotations 13.0, kotlin-reflect 1.6.10 | | `9860906a1937490bf5f3b06d2f0e10ef451e65b95b269f22daf68a3d1f5065c5`, `ace2a10dc8e2d5fd34925ecac03e4988b2c0f851650c94b8cef49ba1bd111478`, `3277ac102ae17aad10a55abec75ff5696c8d109790396434b496e75087854203` |

For arm64: microsoft.windows.sdk.cpp.arm64 10.0.26100.1742, api.nuget.org, `03e50505ec93d0f7dbcf46bf7c7ae5e47eaf921d015e05c68ad397d36a896343`.

SHA-256 of the downloads other than the seed are what was received; their pages give none to compare with. The URLs and SHA-256 that `get.sh` uses are in `release/pins` (`WIN_…`), the one place; this table says what they are.

**Not to be had here:** Microsoft's own download hosts (`aka.ms`, `download.visualstudio.microsoft.com`) are refused by this environment, so Visual Studio's C runtime (`msvcrt.lib`, `vcruntime.lib`) is not used. `windows/pkg/toolchain/start.c` stands in for the few parts a Blood program needs. On a Windows machine with Visual Studio its own are linked, as upstream does.

## By hand

```sh
export WIN=/opt/win                         # mingw/, sdk/ (both packages' c/ folder), wineui/
windows/pkg/toolchain/crt.sh                # start-up code, lower-case names for the SDK's libraries, the headers' overlay
export BLOOD_CC=$PWD/windows/pkg/toolchain/cc.sh BLOOD_SRC=... BLOOD_STD_STORE=...     # as blood/ui_app/workspace.sh
windows/ui_shell/workspace.sh $W && (cd $W && blood build app.main --target windows-x64 -o vulti.exe)
```

Under Wine the window needs a clean environment, a virtual desktop (Xvfb says 0 Hz, and DXVK divides by it) and Direct3D by the two packages above:
`VK_DRIVER_FILES=<lvp_icd.json> WINEDLLOVERRIDES=d3d12,d3d12core,dxgi,d3d11=n wine64 explorer /desktop=v,1400x1000 vulti.exe window <folder>`.
