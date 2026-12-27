#!/usr/bin/env python3
"""Gives the WATCH target alone, in a throwaway checkout of vultisig/vulti at 3f6bfc16, the
experiment's names and (unless --rust) the Blood core. Every other target keeps what it had.

  watch/project-local.py <checkout> [--rust]

What it changes there, each exactly once or it stops:
  apple/Vulti.xcodeproj/project.pbxproj   target VultiWatch only:
      PRODUCT_BUNDLE_IDENTIFIER org.vulti.app.watch -> org.vulti.blood.watch (Debug, Release)
      without --rust: its vulti_ffi.swift is bindings/blood/vulti_ffi.swift, its framework
      bindings/blood/VultiBloodWatch.xcframework, and WATCHOS_DEPLOYMENT_TARGET 10.4 (the
      lowest the Blood library is built for; the project says 10.0)
  apple/project.yml                       the same, so that xcodegen would give it again
  apple/Watch/Info.plist                  WKCompanionAppBundleIdentifier org.vulti.app -> org.vulti.blood
  apple/Watch/WatchModel.swift            the keychain's service name org.vulti.app.watch -> org.vulti.blood.watch
No other Swift file. Run twice it stops: the checkout is then no longer as released.
"""
import re, sys
from pathlib import Path

args = [a for a in sys.argv[1:] if a != "--rust"]
rust = "--rust" in sys.argv
if len(args) != 1: sys.exit(__doc__)
apple = Path(args[0]).resolve() / "apple"
WATCH, PHONE = "org.vulti.blood.watch", "org.vulti.blood"
SWIFT_REF, FRAMEWORK_REF = "B100D0000000000000000001", "B100D0000000000000000002"


def once(text, old, new, what, count=1):
    n = text.count(old)
    if n != count: sys.exit(f"project: {what}: found {n} times, not {count}: {old!r}")
    return text.replace(old, new)


def block(text, ident):
    """The text of the object `ident` of a project file."""
    m = re.search(rf"^\t\t{ident} /\*[^\n]*\*/ = \{{\n.*?^\t\t\}};\n", text, flags=re.M | re.S)
    if not m: sys.exit(f"project: no object {ident}")
    return m.group(0)


p = apple / "Vulti.xcodeproj/project.pbxproj"
t = p.read_text()
target = re.search(r"^\t\t(\w{24}) /\* VultiWatch \*/ = \{\n\t\t\tisa = PBXNativeTarget;.*?^\t\t\};\n", t, flags=re.M | re.S)
if not target: sys.exit("project: no target VultiWatch")
phases = dict((name, ident) for ident, name in re.findall(r"(\w{24}) /\* (Sources|Frameworks) \*/", target.group(0)))
configs = re.findall(r"(\w{24}) /\* (?:Debug|Release) \*/", block(t, re.search(r"buildConfigurationList = (\w{24})", target.group(0)).group(1)))
if len(configs) != 2: sys.exit("project: the watch target has not two configurations")

for c in configs:
    old = block(t, c)
    new = once(old, "PRODUCT_BUNDLE_IDENTIFIER = org.vulti.app.watch;", f"PRODUCT_BUNDLE_IDENTIFIER = {WATCH};", "the watch's bundle id")
    if not rust:
        new = once(new, '"\\"../bindings/ios\\"",', '"\\"../bindings/blood\\"",', "the framework's folder")
        new = once(new, "\t\t\t\tSDKROOT = watchos;\n", "\t\t\t\tSDKROOT = watchos;\n\t\t\t\tWATCHOS_DEPLOYMENT_TARGET = 10.4;\n", "the deployment target")
    t = once(t, old, new, "a configuration")

if not rust:
    for phase, name, ref, kind, path in (
            ("Sources", "vulti_ffi.swift", SWIFT_REF, "sourcecode.swift", "../bindings/blood/vulti_ffi.swift"),
            ("Frameworks", "VultiFFI.xcframework", FRAMEWORK_REF, "wrapper.xcframework", "../bindings/blood/VultiBloodWatch.xcframework")):
        build = re.findall(rf"(\w{{24}}) /\* {re.escape(name)} in {phase} \*/", block(t, phases[phase]))
        if len(build) != 1: sys.exit(f"project: the watch's {phase} has {len(build)} of {name}")
        line = re.search(rf"^\t\t{build[0]} /\* {re.escape(name)} in {phase} \*/ = \{{isa = PBXBuildFile; fileRef = (\w{{24}}) /\* {re.escape(name)} \*/; \}};\n", t, flags=re.M)
        if not line: sys.exit(f"project: no build file {build[0]}")
        old_ref = line.group(1)
        t = once(t, line.group(0), line.group(0).replace(old_ref, ref), "a build file")
        # The new file beside the old one: in the list of files and in the old one's group.
        entry = re.search(rf"^\t\t{old_ref} /\* {re.escape(name)} \*/ = \{{isa = PBXFileReference;[^\n]*\n", t, flags=re.M).group(0)
        shown = Path(path).name
        t = once(t, entry, entry + f'\t\t{ref} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {kind}; name = {shown}; path = {path}; sourceTree = "<group>"; }};\n', "a file")
        child = f"\t\t\t\t{old_ref} /* {name} */,\n"
        t = once(t, child, child + f"\t\t\t\t{ref} /* {name} */,\n", "a group's child")
p.write_text(t)

p = apple / "project.yml"
t = p.read_text()
start = t.index("\n  VultiWatch:\n"); end = t.index("\n  # AutoFill Credential Provider", start)
w = t[start:end]
w = once(w, "PRODUCT_BUNDLE_IDENTIFIER: org.vulti.app.watch", f"PRODUCT_BUNDLE_IDENTIFIER: {WATCH}", "project.yml: bundle id")
w = once(w, "WKCompanionAppBundleIdentifier: org.vulti.app\n", f"WKCompanionAppBundleIdentifier: {PHONE}\n", "project.yml: companion")
if not rust:
    w = once(w, "- path: ../bindings/swift/vulti_ffi.swift", "- path: ../bindings/blood/vulti_ffi.swift", "project.yml: wrapper")
    w = once(w, "- framework: ../bindings/ios/VultiFFI.xcframework", "- framework: ../bindings/blood/VultiBloodWatch.xcframework", "project.yml: framework")
    w = once(w, "    platform: watchOS\n", '    platform: watchOS\n    deploymentTarget: "10.4"\n', "project.yml: deployment target")
p.write_text(t[:start] + w + t[end:])

p = apple / "Watch/Info.plist"
p.write_text(once(p.read_text(), "<key>WKCompanionAppBundleIdentifier</key>\n\t<string>org.vulti.app</string>",
                  f"<key>WKCompanionAppBundleIdentifier</key>\n\t<string>{PHONE}</string>", "Info.plist: companion"))
p = apple / "Watch/WatchModel.swift"
p.write_text(once(p.read_text(), 'PasscodeKeychain(service: "org.vulti.app.watch")', f'PasscodeKeychain(service: "{WATCH}")', "the keychain's service"))

# Only a help: what of the real app's names the watch target's own files still have.
left = []
for f in [apple / "Watch/Info.plist", *sorted((apple / "Watch").glob("*.swift")), *sorted((apple / "PhoneWatch").glob("*.swift"))]:
    left += [f"{f.relative_to(apple)}:{i}: {l.strip()}" for i, l in enumerate(f.read_text().splitlines(), 1) if re.search(r"org\.vulti\.(app|shared)", l)]
print(f"project: the watch target is {WATCH}, companion {PHONE}, core: {'Rust (as released)' if rust else 'Blood'}; "
      f"{len(left)} lines of Watch/ and PhoneWatch/ still name the real app" + "".join("\n  " + l for l in left))
