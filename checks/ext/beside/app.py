"""An app of the test's own behind a browser's native messaging: app.py FOLDER NAME ... . It answers from FOLDER/NAME.json, read for each message, and writes each
message with its time to FOLDER/NAME.log. Nothing in it is anybody's. NAME.json: {"who", "locked", "mode", "seed"}."""
import json, os, random, struct, sys, time
folder, name = sys.argv[1], sys.argv[2]
def conf(): return json.load(open(f"{folder}/{name}.json"))
def log(x):
    with open(f"{folder}/{name}.log", "a") as f: f.write(json.dumps({"at": time.time() * 1000, "pid": os.getpid(), "from": sys.argv[3:], **x}) + "\n")
def send(b): sys.stdout.buffer.write(struct.pack("=I", len(b)) + b); sys.stdout.buffer.flush()
TOTP = lambda who: {"code": "111222" if who == "released" else "333444", "remaining": 25, "next": "555666", "period": 30}
def login(who, user, **more): return {"username": user, "password": f"Pw-{who}-{user}-tangerine", "site": "Login.vulti.test", **more}
def reply(m, c):
    who, t, host = c["who"], m.get("type"), m.get("host", "")
    if t == "status": return {"ok": True, "locked": c.get("locked", False), **({"homes": c["homes"]} if c.get("homes") else {})}
    if t == "query":
        # As a vault: a site it does not know has no login.
        if host.startswith("none.") or not host.endswith(".vulti.test"): return {"ok": True, "credentials": []}
        if host.startswith("two."): return {"ok": True, "credentials": [login(who, "ana", recent=True), login(who, "bo")]}
        if host.startswith("plain."): return {"ok": True, "credentials": [login(who, f"{who}-user")]}
        if host.startswith("far."): return {"ok": True, "credentials": [login(who, f"{who}-user", codeElsewhere=True)]}
        return {"ok": True, "credentials": [login(who, f"{who}-user", totp=TOTP(who))]}
    if t == "used": return {"ok": True, **({"codeId": "ask-1"} if host.startswith("far.") else {})}
    if t == "find": return {"ok": True, "logins": [login(who, "ana"), login(who, "bo")] if m.get("query") == "two" else [login(who, "ana")]}
    if t == "cards": return {"ok": True, "cards": [{"title": "Visa", "holder": "Ana Example", "number": "4111111111111111", "expiry": "08/29", "cvv": "737"}]}
    if t == "generate": return {"ok": True, "password": f"Made-{who}-tangerine-9", "style": {"words": 3, "digits": True, "special": False}}
    if t in ("save", "edit"): return {"ok": True, "locked": False}
    if t == "add-code": return {"ok": False, "error": "no code"} if not m.get("text") else {"ok": True, "locked": False, "username": f"{who}-user", "totp": TOTP(who)}
    if t == "code-ask": return {"ok": True, "id": "ask-1"}
    if t == "code-ask-status": return {"ok": True, "state": c.get("state", "asking"), **(TOTP(who) if c.get("state") == "given" else {})}
    if t == "agent-sites": return {"ok": True, "sites": m.get("hosts", [])}
    if t == "agent-fill": return {"ok": True, "fill": None}
    return {"ok": False, "error": "unrecognised request"}
ODD = [None, True, False, 0, -1, 1e308, 2 ** 53, "", "x" * 5000, "<img src=x onerror=alert(1)>", "\u202e\u0000\ud7ff", [], {}, [[]], {"ok": True}, "__proto__", "javascript:alert(1)", "·", "1e9"]
def bend(x, r, deep=0):
    """The reply with a few of its values, names or lists changed."""
    if isinstance(x, dict):
        out = {}
        for k, v in x.items():
            p = r.random()
            if p < .08: continue
            if p < .2 and not (deep == 0 and k == "ok"): out[k] = r.choice(ODD)
            elif p < .23: out[k + "_"] = v
            else: out[k] = bend(v, r, deep + 1)
        if r.random() < .1: out[r.choice(["__proto__", "constructor", "mark", "error", "homes"])] = r.choice(ODD)
        return out
    if isinstance(x, list): return [bend(v, r, deep + 1) for v in x for _ in range(r.choice([0, 1, 1, 1, 1, 2, 30]))]
    return r.choice(ODD) if r.random() < .06 else x
def main():
    n = 0
    while True:
        h = sys.stdin.buffer.read(4)
        if len(h) < 4: return
        m = json.loads(sys.stdin.buffer.read(struct.unpack("=I", h)[0])); c = conf(); log({"m": m})
        mode = c.get("mode", "")
        if mode == "die": return                                   # killed before it answered
        if mode == "half": sys.stdout.buffer.write(struct.pack("=I", 500) + b'{"ok":tr'); sys.stdout.buffer.flush(); return
        if mode == "garbage": send(b"\xff\xfe not JSON"); return
        if mode == "huge": sys.stdout.buffer.write(struct.pack("=I", 0x7fffffff) + b"x" * 100); sys.stdout.buffer.flush(); return
        if mode == "never": time.sleep(3600); return
        if mode == "slow": time.sleep(2)
        r = reply(m, c)
        if m.get("wait") and r.get("state", "asking") == "asking" and mode not in ("fuzz", "old"):
            end = time.time() + m["wait"]
            while time.time() < end:
                time.sleep(.02); r = reply(m, conf())
                if m["type"] == "status" and r["locked"] != m.get("locked"): break
                if m["type"] != "status" and r.get("state") != "asking": break
        if mode == "fuzz":
            n += 1; g = random.Random(f"{c['seed']}/{json.dumps(m, sort_keys=True)}/{n}")
            r = bend(r, g) if g.random() < .9 else g.choice(ODD)
        b = json.dumps(r).encode(); log({"r": r} if mode == "fuzz" else {"said": m.get("type")}); send(b)
main()
