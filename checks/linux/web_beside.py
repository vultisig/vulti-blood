"""The breach check of a vault of 5,000 logins, the released Linux app's and this one's, against the same server on this computer (web_stand.py): from the first range asked to the last.
  /usr/bin/python3.12 web_beside.py RELEASED RELEASED-HOME INSTALLED OUR-HOME WAY-MS [rounds]     as beside.py's "large"; WAY-MS: how long the net takes there and back"""
import os, shutil, subprocess as sp, sys, statistics as st, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); ARGS = sys.argv[1:]; sys.argv = [sys.argv[0], *ARGS[:4], "1", "large"]
from desk import Desk; import beside, web; WAY, N = float(ARGS[4]) / 1000, int((ARGS[5:] or ["3"])[0]); W = beside.W
def one(ours):
    home, S = f"{W}/{'o' if ours else 'r'}", W + "/stand"; [shutil.rmtree(x, True) for x in (home, S, W + "/pol")]; web.make(S); open(S + "/mode", "w").write("keep"); shutil.copytree(beside.OH if ours else beside.RH, home, ignore=lambda _, f: [x for x in f if x.endswith(".sock")])
    if not ours: roots = beside.REL + "/lib/runtime/lib/security/cacerts"; shutil.copy(roots, S + "/cacerts"); sp.run(["keytool", "-importcert", "-noprompt", "-keystore", S + "/cacerts", "-storepass", "changeit", "-alias", "test-ca", "-file", S + "/ca.crt"], check=True, capture_output=True)
    d = Desk("x11", keep=home + "/made"); d.person(True); more = {"STAND_WAY": str(WAY)}
    if ours: d.reader()
    # Java's own list of roots, for this program alone.
    a = d.app(*web.inside(S, *([beside.OUR + "/bin/vulti-blood"] if ours else ["sh", "-c", f"mount --bind {S}/cacerts {roots}; exec {beside.released()}"])), env=more); pic = home + "/keys/picture.png"; count = lambda f: len(open(f"{S}/{f}").read().splitlines()) if os.path.exists(f"{S}/{f}") else 0
    if ours: d.there("Unlock", None, 25); time.sleep(3); d.tap("Unlock"); d.files(pic); d.tap("Choose your key"); d.tap("Vault name", t=40)
    else: d.see("Unlock", 30); time.sleep(4); d.press("Unlock", -1); time.sleep(1.5); d.press("Choose your key"); time.sleep(3); d.key("ctrl+l"); time.sleep(.6); d.key("ctrl+a"); d.type(pic); time.sleep(.6); d.key("Return"); time.sleep(6); d.press("Vault name")
    d.type(beside.NAME); time.sleep(1); d.key("Return")
    if ours: d.there("Lock", None, 40); time.sleep(2); d.tap("Settings"); d.tap("Password health"); d.tap("Check for breached passwords")
    else:
        time.sleep(8); [(d.click(567, 117), time.sleep(3)) for _ in range(6) if not d.find("Settings")]; d.press("Check for breached passwords")
    end = time.time() + 900; n = -1
    while time.time() < end and (n < 1 or n != count("asked.time")):
        n = count("asked.time"); time.sleep(3)
    t = [float(x) for x in open(S + "/asked.time")] if n > 0 else [0]; out = (len(t), round(t[-1] - t[0], 1), count("came.log")); d.look(f"/tmp/web-{'o' if ours else 'r'}.png")
    a.terminate(); a.wait(); sp.run(["pkill", "-f", S]); d.close(); time.sleep(1); return out
os.makedirs(W); R = {"released 26.9": [], "blood": []}
try:
    for i in range(N):
        for k in R: r = one(k == "blood"); R[k].append(r); print(k, "asked %d in %.1f s, by %d connections" % r, flush=True)
finally: shutil.rmtree(W, True)
print(f"{WAY * 1000:.0f} ms there and back:", " | ".join(f"{k}: {st.median(r[1] for r in v):.1f} s" for k, v in R.items()))
