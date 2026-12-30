"""AAPT2 can link these synthetic omissions because BloodView resolves names at runtime."""
from pathlib import Path
import os
import runpy
import shutil
import subprocess
import tempfile

shell = Path(__file__).resolve().parents[1]
verify = runpy.run_path(str(shell / "tests/symbols.py"))["verify"]
sdk = Path(os.environ["ANDROID_HOME"])
aapt = sdk / "build-tools" / os.getenv("BUILD_TOOLS_VERSION", "36.0.0") / "aapt2"
platform = sdk / "platforms/android-36/android.jar"


def rejected(reason, substitute):
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        res = out / "res"
        target = "symbol_1_circle.xml"
        shutil.copytree(shell / "res", res, ignore=shutil.ignore_patterns(target))
        if substitute:
            (res / "drawable" / target).write_text(substitute)
        subprocess.run([aapt, "compile", "--dir", res, "-o", out / "res.zip"], check=True)
        package = out / "resources.ap_"
        subprocess.run([aapt, "link", "-o", package, "-I", platform,
                        "--manifest", shell / "AndroidManifest.xml", out / "res.zip"], check=True)
        try:
            verify(aapt, package)
        except SystemExit as exc:
            if reason in str(exc) and "symbol_1_circle" in str(exc):
                return
            raise
        raise AssertionError(f"Unexpected success for {target}")


rejected("table mismatch", None)
rejected("path mismatch", """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FF000000"/>
</vector>""")
rejected("path mismatch", (shell / "res/drawable/symbol_2_circle.xml").read_text())
print("Rejected a missing, empty and substituted Android symbol after linking")
