import plistlib, subprocess, glob, os, hashlib, sys, datetime
ids = {}
out = subprocess.run(["security","find-identity","-p","codesigning","-v"],capture_output=True,text=True).stdout
for l in out.splitlines():
    p = l.split()
    if len(p) > 2 and len(p[1]) == 40: ids[p[1].lower()] = ("REVOKED" if "REVOKED" in l else "valid")
print("identities:", [(k[-6:], v) for k, v in ids.items()])
for d in ["~/Library/Developer/Xcode/UserData/Provisioning Profiles", "~/Library/MobileDevice/Provisioning Profiles"]:
    for f in sorted(glob.glob(os.path.expanduser(d) + "/*")):
        try:
            raw = subprocess.run(["security","cms","-D","-i",f],capture_output=True).stdout
            p = plistlib.loads(raw)
        except Exception as e:
            print("unreadable", os.path.basename(f)); continue
        e = p.get("Entitlements", {})
        app = e.get("application-identifier") or e.get("com.apple.application-identifier")
        if "vulti.blood" not in str(app) and "243DQ8379V" not in str(p.get("TeamIdentifier")): continue
        certs = [hashlib.sha1(c).hexdigest() for c in p.get("DeveloperCertificates", [])]
        have = [(c[-6:], ids[c]) for c in certs if c in ids]
        print("---", os.path.basename(f)[:13] + "…", "| in", "Xcode" if "Xcode" in d else "MobileDevice")
        print("  platform", p.get("Platform"), "| team", p.get("TeamIdentifier"), "| xcode-managed", p.get("IsXcodeManaged"), "| name-is-managed", str(p.get("Name","")).startswith(("iOS Team","Mac Team","XC")))
        print("  app-id", app, "| expires", p.get("ExpirationDate"), "| devices", len(p.get("ProvisionedDevices", [])), "| all-devices", p.get("ProvisionsAllDevices"))
        print("  certs in profile", len(certs), "| of them identities here:", have)
        print("  entitlements:", {k: v for k, v in e.items()})
