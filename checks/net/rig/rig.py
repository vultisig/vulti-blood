#!/usr/bin/env python3
# rig.py run a|b|c|d|e|f 'command' [seconds]   runs it there as root, prints what it says, ends with its code
# rig.py put FILE NAME                   the file is /srv/NAME on all of them
# RIG=https://host   RIG_WHO=the name its public half was given   RIG_KEY=openssl genpkey -algorithm ed25519 -out key
# The public half, for the coordinator: openssl pkey -in key -pubout
import base64, hashlib, json, os, secrets, subprocess, sys, tempfile, time, urllib.request, urllib.error

RIG, KEY, WHO = (os.environ[k] for k in ("RIG", "RIG_KEY", "RIG_WHO"))
def sign(b):
    with tempfile.NamedTemporaryFile() as w:
        w.write(b); w.flush()
        return base64.b64encode(subprocess.run(["openssl", "pkeyutl", "-sign", "-inkey", KEY, "-rawin", "-in", w.name], capture_output=True, check=True).stdout).decode()
def ask(method, path, body=None, head={}, tries=4):
    for i in range(tries):
        try: return urllib.request.urlopen(urllib.request.Request(RIG + path, body, dict(head), method=method), timeout=300)
        except urllib.error.HTTPError as e:
            if e.code < 500 or i == tries - 1: sys.exit(f"rig: {method} {path[:12]} {e.code}")
        except OSError as e:
            if i == tries - 1: sys.exit(f"rig: {e}")
        time.sleep(2 << i)
def run(on, what, limit=600):
    b = json.dumps({"on": on, "run": what, "limit": limit, "at": time.time(), "once": secrets.token_hex(16)}).encode()
    job = ask("POST", "/run", b, {"X-Who": WHO, "X-Sig": sign(b)}, 1).read().decode(); at = 0
    while True:
        r = ask("GET", f"/job/{job}?from={at}"); b = r.read(); at += len(b); sys.stdout.buffer.write(b); sys.stdout.flush()
        if not b and r.headers["X-Rc"] != "none": return int(r.headers["X-Rc"])
        if not b: time.sleep(1)
def put(path, name):
    b = open(path, "rb").read(); h = hashlib.sha256(b).hexdigest(); at, once = str(int(time.time())), secrets.token_hex(16)
    ask("PUT", "/file/" + h, b, {"X-Who": WHO, "X-At": at, "X-Once": once, "X-Sig": sign(f"file {h} {at} {once}".encode())}, 1)
    assert name.replace("-", "").replace("_", "").replace(".", "").isalnum()
    return run("c", f"cd /srv/rig/files && cp {h} /srv/{name} && for m in a b d e f; do scp -q -p {h} $m:/srv/{name}; done")
if __name__ == "__main__":
    a = sys.argv[1:]
    sys.exit(run(a[1], a[2], int(a[3]) if len(a) > 3 else 600) if a[0] == "run" else put(a[1], a[2]))
