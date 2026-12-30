"""Verify a local, unsigned Wear preview with its own staged BloodView."""
import os
from pathlib import Path
from subprocess import check_call, check_output
import sys
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as xml

HERE = Path(__file__).resolve().parents[1]
TESTS = HERE.parents[1] / "android/ui_shell/tests"
sys.path.insert(0, str(TESTS))
from jni import verify
from unsigned import ANDROID, check_archive, require


def check_sources(work, tmp):
    lib = work / "libwatch_preview.so"
    require(lib.is_file() and not lib.is_symlink(), "Build the Wear library in the staged workspace")
    reference = tmp / "reference"
    check_call(["sh", HERE / "workspace.sh", reference])
    for item in reference.iterdir():
        check_call(["diff", "-qr", item, work / item.name])
    for sub in ("preview", "layout", "view", "pkg", "workspace.blood"):
        folder = work / sub
        for file in ([folder] if folder.is_file() else folder.rglob("*")):
            if file.is_file() and file.suffix in (".blood", ".c", ".h", ".inc"):
                require(file.stat().st_mtime_ns <= lib.stat().st_mtime_ns, f"Rebuild after changing {file}")
    check_call([sys.executable, TESTS / "native-library.py", lib])
    return lib


def check_manifest(path):
    root = xml.parse(path).getroot()
    app = root.find("application")
    require(root.get("package") == "org.vulti.watchpreview" and app is not None, "Wrong preview host")
    require(not any(node.tag.startswith("uses-permission") for node in root), "Unexpected permission")
    for name in ("allowBackup", "extractNativeLibs", "debuggable", "testOnly"):
        default = "false" if name in ("debuggable", "testOnly") else "true"
        require(app.get(ANDROID + name, default) == "false", f"Unexpected {name}")
    require([node.tag for node in app] == ["activity"], "Unexpected preview components")
    activity = app.find("activity")
    require(activity.get(ANDROID + "name") == ".PreviewActivity" and
            activity.get(ANDROID + "exported") == "false" and activity.find("intent-filter") is None,
            "Require a private preview Activity")


def check(work, tmp):
    sdk = Path(os.environ["ANDROID_HOME"])
    platform = sdk / "platforms/android-36/android.jar"
    tools = sdk / "build-tools" / os.environ.get("BUILD_TOOLS_VERSION", "36.0.0")
    manifest = work / "AndroidManifest.xml"
    check_manifest(manifest)
    lib = check_sources(work, tmp)
    classes = tmp / "classes"
    classes.mkdir()
    java = ["java", "-XX:ActiveProcessorCount=1", "-Xmx512m"]
    check_call([*java, "-m", "jdk.compiler/com.sun.tools.javac.Main", "-nowarn", "-encoding", "UTF-8",
                "-source", "17", "-target", "17", "-cp", platform, "-d", classes,
                *sorted((work / "java").rglob("*.java"))])
    verify(classes, work / "preview/android", wear=True)
    dex = tmp / "dex"
    dex.mkdir()
    check_call([*java, "-cp", tools / "lib/d8.jar", "com.android.tools.r8.D8", "--release",
                "--lib", platform, "--min-api", "28", "--output", dex, *sorted(classes.rglob("*.class"))])
    require(sorted(p.name for p in dex.iterdir()) == ["classes.dex"], "Expected one DEX file")
    resources = tmp / "resources.ap_"
    check_call([tools / "aapt2", "compile", "--dir", work / "res", "-o", tmp / "res.zip"])
    check_call([tools / "aapt2", "link", "-o", resources, "-I", platform,
                "--manifest", manifest, tmp / "res.zip"])
    native = "lib/arm64-v8a/libwatch_preview.so"
    files = {"classes.dex": dex / "classes.dex", native: lib}
    names = check_archive(tmp, tools, resources, files, native, 28)
    archive = tmp / "unsigned.zip"
    info = check_output([tools / "aapt2", "dump", "badging", archive], text=True)
    require("uses-feature: name='android.hardware.type.watch'" in info, "Missing watch feature")
    print(f"Unsigned Wear preview, {len(names)} entries, {archive.stat().st_size:,} bytes, "
          "16 KiB aligned. No package retained.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Pass the Wear workspace containing libwatch_preview.so")
    with TemporaryDirectory() as directory:
        check(Path(sys.argv[1]).resolve(), Path(directory))
