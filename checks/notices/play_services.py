#!/usr/bin/env python3
"""play_services.py [PACKAGE...]      does release/check.py refuse Google Play services in the phone's and the watch's package (decision 132)? Small archives made here. A real
.apk or .aab named here has to be without them, and is refused once an empty class of theirs is put in."""
import os, subprocess, sys, tempfile, zipfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; bad = 0; NAMES = ("'com.google.android.gms'", "'com/google/android/gms'")


def look(platform, p): return subprocess.run([sys.executable, str(root / "release/check.py"), platform, str(p)], capture_output=True, text=True)


def told(what, platform, p, want):
    global bad
    r = look(platform, p); out = r.stdout + r.stderr; got = {n for n in NAMES if n in out}; ok = got == set(want) and "files," in out and (r.returncode == 1 or not want); bad += not ok
    print(f"{'ok   ' if ok else 'WRONG'} {what}" + ("" if ok else f": told {sorted(got)}\n{out[-500:]}"))


with tempfile.TemporaryDirectory() as d:
    p = Path(d) / "app.zip"
    for what, platform, name, text, want in (
            ("a class of theirs in the phone's program", "android", "classes.dex", b"dex\n035\0Lcom/google/android/gms/wearable/MessageClient;\0", NAMES[1:]), ("in the watch's", "wear", "base/dex/classes2.dex", b"dex\n035\0Lcom/google/android/gms/common/api/Api;\0", NAMES[1:]),
            ("their version in a manifest, two bytes a letter", "wear", "AndroidManifest.xml.bin", "com.google.android.gms.version".encode("utf-16-le"), NAMES[:1]), ("a listener in a bundle's manifest", "android", "manifest.pb", b"com.google.android.gms.wearable.MESSAGE_RECEIVED", NAMES[:1]),
            ("a program without them", "android", "classes.dex", b"dex\n035\0Landroidx/core/app/NotificationCompat;\0", ()), ("a watch without them", "wear", "classes.dex", b"dex\n035\0Lcom/google/common/util/concurrent/ListenableFuture;\0", ())):
        with zipfile.ZipFile(p, "w") as z: z.writestr(name, text)
        told(what, platform, p, want)
    for real in sys.argv[1:]:
        platform = "wear" if "watch" in Path(real).name else "android"; told(f"{Path(real).name}, as it is", platform, real, ())
        q = Path(d) / Path(real).name; q.write_bytes(Path(real).read_bytes())
        with zipfile.ZipFile(q, "a") as z: z.writestr("classes9.dex", b"dex\n035\0Lcom/google/android/gms/wearable/Wearable;\0")
        told("the same with one class of theirs", platform, q, NAMES[1:])
print(f"{bad} wrong"); sys.exit(bad > 0)
