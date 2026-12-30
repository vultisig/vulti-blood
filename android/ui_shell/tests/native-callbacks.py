"""Exercise both Android host contracts with uninstalled, synthetic ARM64 libraries."""
import os
from pathlib import Path
from subprocess import run
import sys
from tempfile import TemporaryDirectory


def probe(directory, name, api, expected, replace=None, declaration=""):
    ndk = Path(os.environ["ANDROID_NDK_HOME"]) / "toolchains/llvm/prebuilt/linux-x86_64"
    lib = Path(directory) / name
    source = "#include <unistd.h>\nint force_import(void) { return getpid(); }\n"
    source += "".join(f"void {sym}(void) {{}}\n" for sym in expected if sym != replace)
    source += declaration
    run([ndk / "bin/clang", "--sysroot=" + str(ndk / "sysroot"), "-x", "c", "-",
         f"--target=aarch64-linux-android{api}", "-fPIC", "-shared", "-nostdlib",
         "-Wl,-z,max-page-size=16384", "-lc", "-o", lib], input=source, text=True, check=True)
    gate = Path(__file__).with_name("native-library.py")
    result = run([sys.executable, gate, lib], capture_output=True, text=True)
    if replace is None:
        result.check_returncode()
    elif not result.returncode or replace not in result.stderr:
        raise SystemExit(f"{name} expected rejection for {replace}, got {result.stdout} {result.stderr}")


with TemporaryDirectory() as tmp:
    for file, api, bridge in [("libapp.so", 31, "vulti_phone_call"),
                              ("libwatch_preview.so", 28, "blood_android_reader")]:
        contract = ["JNI_OnLoad", "blood_android_open", "blood_android_close",
                    "blood_android_event", "blood_android_snapshot", bridge]
        probe(tmp, file, api, contract)
        for symbol in contract:
            probe(tmp, file, api, contract, symbol)
        probe(tmp, file, api, contract, bridge, f"int {bridge};")
        probe(tmp, file, api, contract, bridge, f"__attribute__((weak)) void {bridge}(void) {{}}")
        print(f"{file} accepted complete host, rejected six omissions, data and weak substitutes")
