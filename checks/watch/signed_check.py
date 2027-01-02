#!/usr/bin/env python3
"""signed_check.py      does ios/lab/watch-signed.py see what is inside the watch app: nothing, or its one extension for the watch's face, with no right but its own id?

An app's folders with their plists, and a stand-in for codesign that says what each was signed with. Nothing of Apple's is needed, nor XcodeGen: place.py goes the whole way
of iphone-release.sh with the same cases. It says nothing of a real signature."""
import json, os, plistlib, shutil, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; d = Path(tempfile.mkdtemp(prefix="signed.", dir=os.environ.get("TMPDIR"))); (d / "bin").mkdir(); bad = 0
(d / "bin/codesign").write_text('''#!/usr/bin/env python3
import json, os, plistlib, sys
team, may = json.loads(open(os.environ["SIGNED"]).read()).get(os.path.realpath(sys.argv[-1]), ("none", {}))
if "--entitlements" in sys.argv: sys.stdout.buffer.write(plistlib.dumps(may))
else: print(f"TeamIdentifier={team}", file=sys.stderr)
'''); (d / "bin/codesign").chmod(0o755)
env = {**{k: v for k, v in os.environ.items() if not k.startswith(("VB_", "VULTI", "REPLACES"))}, "PATH": f"{d / 'bin'}:{os.environ['PATH']}", "SIGNED": str(d / "signed.json"), "VB_KIND": "release", "REPLACES_RELEASED": "yes", "VB_FOR": "ios",
       "VULTI_TEAM": "5BP27CHH4Y", "VULTI_APP_NAME": "Vulti", "VULTI_BUNDLE_ID": "org.vulti.app", "VULTI_HOST_NAME": "com.vulti.host", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-"}
T, I, G, K, N = "5BP27CHH4Y", "org.vulti.app", "com.apple.security.application-groups", "keychain-access-groups", "5412"


def go(what, why=None, faces=(), watch=True):
    global bad
    app = d / "x/VultiBlood.app"; shutil.rmtree(d / "x", ignore_errors=True); known = {}
    def part(at, id_, more=None, team=T, number=N):
        p = app / at; p.mkdir(parents=True, exist_ok=True); (p / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": id_, "CFBundleVersion": number}))
        known[os.path.realpath(p)] = (team, {"application-identifier": f"{team}.{id_}", "com.apple.developer.team-identifier": team, "get-task-allow": True} | (more or {}))
    fill, groups = {"com.apple.developer.authentication-services.autofill-credential-provider": True}, {G: [f"group.{I}.shared"]}
    part(".", I, {K: [f"{T}.{I}", f"{T}.{I}.shared"]} | fill | groups); part("PlugIns/VultiAutoFill.appex", I + ".autofill", {K: [f"{T}.{I}.shared"]} | fill | groups); part("PlugIns/VultiShare.appex", I + ".share", {K: [f"{T}.{I}.shared"]} | groups)
    part("Watch/VultiWatch.app", I + ".watch")
    for name, kw in faces: part(f"Watch/VultiWatch.app/PlugIns/{name}", kw.pop("id_", I + ".watch.face"), **kw)
    (d / "signed.json").write_text(json.dumps(known))
    r = subprocess.run([sys.executable, str(root / "ios/lab/watch-signed.py"), "app", str(app)], capture_output=True, text=True, env=env); said = r.stdout + r.stderr; told = f"{I}.watch.face, with no right but its id" in said
    ok = r.returncode == 0 and told == bool(faces) if why is None else r.returncode == 1 and why in said
    bad += not ok; print(f"{('passes' if why is None else 'refused') if ok else 'WRONG'}: {what}" + ("" if ok else "\n" + said[-900:]))


X = "VultiFace.appex"
go("no extension in the watch app"); go("the watch's face", faces=[(X, {})]); go("the same, its own group said", faces=[(X, {"more": {K: [f"{T}.{I}.watch.face"]}})])
for what, why, faces in (("the watch app's keychain group", f"may {K}", [(X, {"more": {K: [f"{T}.{I}.watch"]}})]), ("its own group and the phone's", f"may {K}", [(X, {"more": {K: [f"{T}.{I}.watch.face", f"{T}.{I}.shared"]}})]),
                         ("an app group", f"may {G}", [(X, {"more": {G: [f"group.{I}.shared"]}})]), ("an empty list of app groups", f"may {G}", [(X, {"more": {G: []}})]), ("another right", "may aps-environment", [(X, {"more": {"aps-environment": "development"}})]),
                         ("another team", "is signed for the team AAAAAAAAAA", [(X, {"team": "AAAAAAAAAA"})]), ("another number", "has the number 9, and the app 5412", [(X, {"number": "9"})]),
                         ("another id", f"nothing may be there but {I}.watch.face", [(X, {"id_": I + ".watch.more"})]), ("the test app's id", f"nothing may be there but {I}.watch.face", [(X, {"id_": "org.vulti.blood.watch.face"})]),
                         ("two of them", "once", [(X, {}), ("Second.appex", {})]), ("another beside it", "nothing may be there but", [(X, {}), ("More.appex", {"id_": I + ".watch.more"})]), ("an app in its place", "is VultiFace.app, and no extension", [("VultiFace.app", {})])): go(what, why, faces)
shutil.rmtree(d); print(f"watch-signed: {bad} wrong"); sys.exit(bad > 0)
