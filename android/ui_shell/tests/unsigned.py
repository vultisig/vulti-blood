"""Check a temporary unsigned arm64 package. Never use the debug APK path."""
import os
from pathlib import Path
from shutil import copyfile
from subprocess import check_call, check_output
import sys
import xml.etree.ElementTree as xml
from zipfile import ZipFile, ZIP_STORED, ZIP_DEFLATED

HERE = Path(__file__).resolve().parents[1]
NATIVE = "lib/arm64-v8a/libapp.so"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def inputs(work, mode, library, words):
    require(not any(os.environ.get(k) for k in
                    ("APP_ID", "TEST_KEYS", "TEST_BROWSER", "EMULATOR", "UI_TREE")),
            "Unsigned package checks exclude debug, emulator and local toolkit overrides")
    require(os.environ.get("ABI", "arm64-v8a") == "arm64-v8a", "Only arm64-v8a is checked")
    for name in ("package.blood", "main.blood", "sheet_host.blood", "core/phone.blood", "android/phone.c"):
        require((work / "app" / name).is_file(), f"Missing Android host source app/{name}")
    check_call(["sh", HERE / "tests/host-sources.sh", work])
    check_call(["sh", HERE / "tests/toolkit.sh", work])
    require((work / "app/android/phone.c").read_bytes() == (HERE / "phone.c").read_bytes(),
            "The assembled JNI bridge differs from the checkout")
    if mode == "--unsigned-fixture":
        require(not library and not words, "The synthetic fixture takes no library or words")
        return
    require(mode == "--unsigned" and library and words, "Pass --unsigned LIBAPP.so WORDS")
    lib = Path(library)
    require(lib.is_file() and not lib.is_symlink() and lib.resolve() == work / "libapp.so",
            "Use libapp.so built in this assembled workspace")
    for sub in ("app", "shell/ui_shell", "pkg/ui"):
        for file in (work / sub).rglob("*"):
            if file.suffix in (".blood", ".c", ".h", ".inc", ".java") and file.is_file():
                require(file.stat().st_mtime_ns <= lib.stat().st_mtime_ns,
                        f"Native input is stale relative to {file}")
    for file in HERE.glob("*.blood"):
        if file.name == "package.blood":
            continue
        names = {"entry.blood": "main.blood"}
        staged = list((work / "app").rglob(names.get(file.name, file.name)))
        if file.name == "camera_phone.blood":
            staged = [work / "shell/ui_shell" / file.name]
        require(any(copy.read_bytes() == file.read_bytes() for copy in staged),
                f"Reassemble before packaging {file.name}")
    require((Path(words) / "en.json").is_file(), "No matching English words supplied")


def fixture(tmp):
    print("SYNTHETIC JNI FIXTURE AND TEST TEXT. No application library or app size estimate.", flush=True)
    llvm = Path(os.environ["ANDROID_NDK_HOME"]) / "toolchains/llvm/prebuilt/linux-x86_64"
    source = tmp / "fixture.c"
    # Symbol-only stand-ins. No fixture function is called or installed.
    source.write_text('#include <jni.h>\n#include <unistd.h>\n'
                      'void blood_android_open(void) {}\n'
                      'void blood_android_event(void) {}\n'
                      'void blood_android_close(void) {}\n'
                      'void blood_android_snapshot(void) {}\n'
                      'void vulti_phone_call(void) {}\n'
                      'JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *reserved) {\n'
                      '    return getpid() ? JNI_VERSION_1_6 : JNI_ERR;\n}\n')
    lib = tmp / "libapp.so"
    check_call([llvm / "bin/clang", "--target=aarch64-linux-android31",
                "--sysroot=" + str(llvm / "sysroot"), "-fPIC", "-shared", "-nostdlib",
                "-Wl,-z,max-page-size=16384", str(source), "-lc", "-o", lib])
    words = tmp / "translations"
    words.mkdir()
    (words / "en.json").write_text('{"Sample":"Sample"}')
    (words / "de.json").write_text('{"Sample":"Beispiel"}')
    return lib, words


def check_archive(tmp, tools, resources, files, native, minimum):
    """Align and verify a single-ABI unsigned Android host and its exact inputs."""
    unaligned = tmp / "unaligned.zip"
    aligned = tmp / "unsigned.zip"
    copyfile(resources, unaligned)
    with ZipFile(unaligned, "a") as z:
        require(all(n in ("AndroidManifest.xml", "resources.arsc") or n.startswith("res/")
                    for n in z.namelist()), "Unexpected package entry")
        for name, path in files.items():
            z.write(path, name, ZIP_STORED if name == native else ZIP_DEFLATED)
    align = os.environ.get("ZIPALIGN", tools / "zipalign")
    check_call([align, "-P", "16", "4", unaligned, aligned])
    check_call([align, "-c", "-P", "16", "4", aligned])
    with ZipFile(resources) as src, ZipFile(aligned) as out:
        names = src.namelist() + list(files)
        require(out.namelist() == names and len(set(names)) == len(names), "Missing or repeated files")
        require(out.testzip() is None, "Failed archive integrity check")
        for name in ("resources.arsc", native):
            require(out.getinfo(name).compress_type == ZIP_STORED, f"Compressed {name}")
        for name in src.namelist():
            require(out.read(name) == src.read(name), f"Changed resource {name}")
        for name, path in files.items():
            with out.open(name) as a, path.open("rb") as b:
                for block in iter(lambda: b.read(1024 * 1024), b""):
                    require(a.read(len(block)) == block, f"Changed {name}")
                require(not a.read(1), f"Trailing bytes in {name}")
    info = check_output([tools / "aapt2", "dump", "badging", aligned], text=True).splitlines()
    require("application-debuggable" not in info and f"minSdkVersion:'{minimum}'" in info
            and "targetSdkVersion:'36'" in info and "native-code: 'arm64-v8a'" in info,
            "Unexpected linked Android manifest or ABI")
    return names


def check(tmp, tools, mode, library):
    if mode == "--unsigned-fixture":
        library = tmp / "libapp.so"
    check_call([sys.executable, HERE / "tests/native-library.py", library])
    phone = tmp / "phone"
    files = {"classes.dex": phone / "classes.dex", "assets/words.pack": tmp / "assets/words.pack",
             "assets/words/en.json": tmp / "assets/words/en.json", NATIVE: Path(library)}
    resources = phone / "resources.ap_"
    manifest = xml.parse(tmp / "localized/AndroidManifest.xml").find("application")
    for flag in ("debuggable", "testOnly", "allowBackup", "extractNativeLibs"):
        default = "false" if flag in ("debuggable", "testOnly") else "true"
        require(manifest.get(ANDROID + flag, default) == "false", f"Unsafe manifest {flag}")
    names = check_archive(tmp, tools, resources, files, NATIVE, 31)
    print(f"Unsigned {'synthetic fixture' if mode == '--unsigned-fixture' else 'arm64 check'} passed, "
          f"{len(names)} entries, 16 KiB aligned. No output retained.")


if __name__ == "__main__":
    _, phase, ws, directory, bt, mode, library, words = sys.argv
    if phase == "inputs":
        inputs(Path(ws).resolve(), mode, library, words)
    elif phase == "resources":
        if mode == "--unsigned-fixture":
            _, words = fixture(Path(directory))
        check_call([sys.executable, HERE / "locales.py", words, directory])
    elif phase == "check":
        check(Path(directory), Path(bt), mode, library)
    else:
        raise SystemExit("Use tests/sdk.sh")
