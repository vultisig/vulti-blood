"""Compare the registered JNI methods with Java class descriptors before D8."""
import re
import subprocess
import sys
from pathlib import Path


def verify(classes, android, *, wear=False):
    view = (android / "host/view_jni.inc").read_text()
    text = (android / "host/text_android.c").read_text()
    found = set()
    registered = set()
    calls = set()
    hosts = [
        # The View of 0.0.27 asks three times more: how long it waited, when to wake, and at what rate.
        (view, "org/bloodlang/ui/BloodView", 11 if '"nextWakeDelayNs"' in view else 8, 2),
        (view, "org/bloodlang/ui/BloodClipboard", 0, 3),
    ]
    if not wear:
        hosts.append(((android / "phone.c").read_text(), "com/vulti/blood/Phone", 1, 1))
    for source, name, count, lookups in hosts:
        if f'FindClass(env, "{name}")' not in source:
            raise SystemExit(f"JNI class lookup missing for {name}")
        cls = name.replace("/", ".")
        found.add(cls)
        methods = re.findall(r'\{\s*"([\w$]+)",\s*"(\([^"]+)"', source) if count else []
        if cls.endswith("BloodView"):
            targets = re.findall(r'jni_smid\(env, view, "([^"]+)", "([^"]+)"', text)
        else:
            targets = re.findall(r'GetStaticMethodID\(env, \w+, "([^"]+)", "([^"]+)"', source)
        if len(methods) != count or len(targets) != lookups:
            raise SystemExit(f"check JNI registration changes for {name}")
        registered.update((cls, *pair) for pair in methods)
        calls.update((cls, *pair) for pair in targets)

    output = subprocess.check_output([
        "java", "-XX:ActiveProcessorCount=1", "-m", "jdk.jdeps/com.sun.tools.javap.Main",
        "-classpath", str(classes), "-p", "-s", *sorted(found),
    ], text=True)
    previous = ""
    native = set()
    static = set()
    for line in output.splitlines():
        owner = re.search(r"\bclass ([\w.]+)", line)
        if owner:
            cls = owner[1]
        if "descriptor: (" in line:
            key = cls, previous.split("(")[0].split()[-1], line.split()[-1]
            if " static " in previous:
                static.add(key)
                if " native " in previous:
                    native.add(key)
        previous = line
    if native != registered or not calls <= static:
        raise SystemExit(f"JNI descriptor mismatch: {sorted((native ^ registered) | (calls - static))}")
    print(f"JNI registrations {len(native)}, static callbacks {len(calls)} match class descriptors")


if __name__ == "__main__":
    verify(*map(Path, sys.argv[1:]))
