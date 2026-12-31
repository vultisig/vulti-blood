"""A real browser beside the running Linux app on one desktop: Chromium with the packaged extension, on pages that stand in for sites; the app's own vault, helper and socket.
  /usr/bin/python3.12 fill.py INSTALLED VAULT [x11|wayland]     As root. VAULT: the folder of vault.py, of which a copy is used. CHROMIUM: the browser. Test words alone; every name
leads to this computer, in an empty network. Lines name their row of reports/linux/released-rows.tsv. How the extension does on many kinds of page: checks/ext/chrome."""
import base64, hashlib, hmac, http.server, json, os, shutil, ssl, struct, subprocess as sp, sys, tempfile, time, urllib.parse
def serve(folder):
    """The sites: every one has every page. What was sent goes to FOLDER/sent, a line each."""
    box = lambda label, extra: f"<label>{label} <input {extra}></label><br>"; user, now = box("Username", 'id=user name=username autocomplete=username'), box("Password", 'id=pass name=password type=password autocomplete=current-password'); go = "<button id=go>Go on</button></form>"
    P = {"/login": f"<form method=post action=/in>{user}{now}{go}", "/signup": f"<h1>Create account</h1><form method=post action=/in>{user}" + box("New password", 'id=new name=new type=password autocomplete=new-password') + box("Again", 'id=again name=again type=password autocomplete=new-password') + go,
         "/pay": "<form method=post action=/in>" + box("Name on card", "id=holder name=ccname autocomplete=cc-name") + box("Card number", "id=number name=cardnumber autocomplete=cc-number") + box("Expiry", "id=expiry name=exp autocomplete=cc-exp") + box("CVV", "id=cvv name=cvc autocomplete=cc-csc") + go,
         "/code": "<form method=post action=/in>" + box("Code from your app", "id=code name=otp autocomplete=one-time-code inputmode=numeric maxlength=6") + go, "/setup": "<h1>Two-factor</h1><p>Your setup key: see the screen</p>"}
    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(s): b = ("<!doctype html><meta charset=utf-8><title>a site</title>" + P.get(s.path, "<h1 id=in>You are in</h1>")).encode(); s.send_response(200); s.send_header("Content-Type", "text/html"); s.send_header("Content-Length", str(len(b))); s.end_headers(); s.wfile.write(b)
        def do_POST(s):
            q = dict(urllib.parse.parse_qsl(s.rfile.read(int(s.headers["Content-Length"])).decode())); open(folder + "/sent", "a").write(json.dumps([s.headers["Host"], q]) + "\n"); s.send_response(303); s.send_header("Location", "/in"); s.send_header("Content-Length", "0"); s.end_headers()
        def log_message(s, *a): pass
    x = http.server.ThreadingHTTPServer(("127.0.0.1", 443), H); c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(folder + "/site.pem"); x.socket = c.wrap_socket(x.socket, server_side=True); x.serve_forever()
if sys.argv[1] == "--serve": serve(sys.argv[2])
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from people import One, end, ok, play, wait
I, HOW = os.path.abspath(sys.argv[1]), (sys.argv[3:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vfill"); BIN = os.environ.get("CHROMIUM", "/opt/pw-browsers/chromium"); KEY = "JBSWY3DPEHPK3PXP"
shutil.copytree(sys.argv[2], W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); PROFILE = W + "/made/config/chromium"; os.makedirs(PROFILE)
sp.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-keyout", W + "/k", "-out", W + "/c", "-days", "2", "-subj", "/CN=sites"], check=True, capture_output=True); open(W + "/site.pem", "w").write(open(W + "/k").read() + open(W + "/c").read())
d = One(HOW, W + "/made", "anna-pc", I + "/bin/vulti-blood", size=(2000, 900))   # room for both windows; B = None
# The packaged extension with another key for its shortcut, and nothing else changed: Alt+Shift+L, as a person can choose in the browser's own page.
X = W + "/extension"; shutil.copytree(I + "/share/vulti-blood/extension", X); M = open(X + "/manifest.json").read(); assert M.count('"Ctrl+Shift+L"') == 1; open(X + "/manifest.json", "w").write(M.replace('"Ctrl+Shift+L"', '"Alt+Shift+L"'))
ID = "".join(chr(97 + int(c, 16)) for c in hashlib.sha256(base64.b64decode(json.load(open(I + "/share/vulti-blood/extension/manifest.json"))["key"])).hexdigest()[:32])
def sent(): return [json.loads(x) for x in open(W + "/sent")] if os.path.exists(W + "/sent") else []
def code(at): h = hmac.new(base64.b32decode(KEY), struct.pack(">Q", int(at) // 30), hashlib.sha1).digest(); o = h[-1] & 15; return f"{(struct.unpack('>I', h[o:o + 4])[0] & 0x7fffffff) % 1000000:06d}"
def got(site, user, pw, t=10): """The site was signed in to with these: a fill sends the form too."""; return wait(lambda: [site, {"username": user, "password": pw}] in sent(), t)
def copied(what): d.tap("Copy password"); return wait(lambda: d.pasted() == what, 5) or print("     copied:", len(d.pasted()), "letters") or False
def codes(): return {code(time.time() + n) for n in (-31, -1, 0, 30)}
class Browser:
    def __init__(s):
        inside = ["nsenter", "-t", str(One.net), "-n"]; d.start(*inside, sys.executable, os.path.abspath(__file__), "--serve", W); time.sleep(1)
        s.p = d.start(*inside, "node", os.path.dirname(os.path.abspath(__file__)) + "/fill.mjs", BIN, PROFILE, X, HOW, ID, stdin=sp.PIPE, stdout=sp.PIPE); json.loads(s.p.stdout.readline())["ok"]
        if HOW == "wayland": time.sleep(1); d.run("swaymsg", "[title=.*Chrome.*] move absolute position 1330 60"); time.sleep(.3)
    def __getattr__(s, what):
        def do(*a):
            s.p.stdin.write(json.dumps([what, *a]) + "\n"); s.p.stdin.flush(); r = json.loads(s.p.stdout.readline())
            if "no" in r: raise RuntimeError(f"{what} {a}: {r['no']}")
            return r["ok"]
        return do
    def box(s, i): return s.page(f"document.getElementById({json.dumps(i)}).value")
    def says(s, *t, wait=10):
        end = time.time() + wait
        while True:
            x = s.said()
            if all(y in x for y in t): return True
            if time.time() > end: return False
            time.sleep(.2)
    def get(s):
        """Get, on the first page or on the page of the login that the popup had open here before."""
        s.press("#get" if s.pop("!document.querySelector('#home').hidden") else "#account-get")
    def at(s, url): s.go(url); front(); s.open()
def front():
    """The browser's window in front, by a click on its page: what follows is typed there."""
    d.click(1700, 550); time.sleep(.3)
def start():
    global B
    d.with_picture(W + "/keys/picture.png", "blood test one"); d.add("www.birch.example", "bob", "Test-2!birch lamp"); d.home(); d.tap("Add"); d.tap("Card", role="menu item"); d.tap("Bank or issuer"); d.type("Test Bank"); d.tap("Number"); d.type("4111111111111111"); d.tap("Expiry"); d.type("1230"); d.tap("CVV"); d.type("123"); d.tap("Save"); time.sleep(1); d.home()
    B = Browser(); B.at("https://www.birch.example/login"); ok(182, "the browser that was there when the app started has its extension answered", B.says("birch.example") and "isn't" not in B.said(), B.said())
def popup():
    B.get(); ok(183, "Get in the popup: the login of this site", B.says("bob"), B.said()); ok(183, "filled and signed in", got("www.birch.example", "bob", "Test-2!birch lamp"), B.said()); ok(183, "the password is not written in the popup", "birch lamp" not in B.said()); B.shut()
    B.at("https://unknown.example/login"); B.get(); ok(183, "a site that is not in the vault: none", B.says("None found"), B.said()); ok(183, "and its page has nothing", B.box("user") == "" == B.box("pass")); B.shut()
    B.at("https://www.birch.example.evil.example/login"); B.get(); ok(183, "a name that only begins so gets nothing", B.says("None found") and B.box("pass") == "", B.said()); B.shut()
def keys():
    B.go("https://www.amber.example/login"); front(); d.key("alt+shift+l"); ok(183, "the shortcut fills without the popup", got("www.amber.example", "ada@mail.example", "Test-1!amber lamp"), B.page("location.href"))
def search():
    B.at("https://unknown.example/login"); B.put("#search", "amber"); B.press("#search-go"); ok(184, "a search finds another site's login", B.says("amber.example", "ada@mail.example"), B.said()); B.press("#f-pass-copy"); ok(184, "its password copied", wait(lambda: d.pasted() == "Test-1!amber lamp", 5)); B.press("#f-user-copy"); ok(184, "its name copied", wait(lambda: d.pasted() == "ada@mail.example", 5))
    B.press("#found-fill"); ok(191, "filled on this other site", got("unknown.example", "ada@mail.example", "Test-1!amber lamp"), B.said()); ok(191, "which is said to be one of its sites now", B.says("alternate site"), B.said()); B.shut(); d.home(); d.tap(d.row("amber.example")); ok(191, "and is one in the vault", d.has("unknown.example"))
def adding():
    B.at("https://new.example/signup"); B.press("#add"); B.put("#add-user", "carol"); B.press("#add-gen"); ok(187, "a password made by the app, in both boxes of the page", wait(lambda: len(B.box("new")) > 10 and B.box("new") == B.box("again")), B.said()); made = B.box("new"); B.press("#add-save"); ok(185, "saved", B.says("Saved"), B.said()); B.shut(); ok(185, "the login is in the vault", bool(d.row("new.example"))); d.tap(d.row("new.example")); ok(187, "with the password that the page has", copied(made) and d.has("carol")); d.home()
    B.at("https://new.example/login"); B.get(); B.says("carol"); B.press("#account-edit"); B.put("#edit-user", "caroline"); B.press("#edit-save"); ok(185, "changed in the popup", B.says("Saved"), B.said()); B.shut(); d.tap(d.row("new.example")); ok(185, "and in the vault", d.has("caroline")); d.home()
def save():
    B.go("https://late.example/login"); B.type("#user", "dora"); B.type("#pass", "Typed-by-hand 9!"); B.click("#go"); time.sleep(1); front(); B.open(); ok(186, "signed in with a login that is not in the vault: Save?", B.says("Save"), B.said()); B.press("#pending-save"); ok(186, "saved", B.says("Saved"), B.said()); B.shut(); ok(186, "it is in the vault", bool(d.row("late.example"))); d.tap(d.row("late.example")); ok(186, "as it was typed", d.has("dora") and copied("Typed-by-hand 9!")); d.home()
def card():
    B.at("https://shop.example/pay"); B.press("#fill-card"); ok(188, "the card's number, expiry and CVV are in the page", wait(lambda: B.box("number").replace(" ", "") == "4111111111111111" and "12" in B.box("expiry") and B.box("cvv") == "123"), (len(B.box("number")), B.box("expiry"), B.said())); ok(188, "the popup says what", B.says("Filled card"), B.said()); B.shut()
def second():
    B.go("https://www.birch.example/setup"); front(); d.key("alt+shift+l"); B.shown(); ok(183, "the shortcut where nothing can be filled: the popup opens", B.says("www.birch.example"), B.said()); B.get(); B.says("bob"); wait(lambda: B.pop("!document.querySelector(\"#account-edit\").hidden")); B.press("#account-edit"); B.press("#add-code"); ok(190, "no code on the page: the setup key is asked for", B.says("setup key"), B.said()); B.put("#code-key", KEY); B.press("#code-save"); ok(190, "saved", B.says("2FA code saved"), B.said()); B.shut()
    B.at("https://www.birch.example/code"); B.get(); ok(189, "the right code is filled", wait(lambda: any(h == "www.birch.example" and q.get("otp") in codes() for h, q in sent()) or B.page("(document.getElementById(\"code\") || {}).value") in codes()), B.said()); B.shut(); d.home(); d.tap(d.row("birch.example")); ok(190, "the login in the vault has the code", d.says("Copy code")); d.home()
def locked():
    d.lock(); B.at("https://www.birch.example/login"); B.get(); ok(183, "locked: filled still, as Get does", wait(lambda: sent().count(["www.birch.example", {"username": "bob", "password": "Test-2!birch lamp"}]) == 2, 15), B.said()); B.shut(); B.at("https://shop.example/pay"); ok(188, "locked: no card is offered", B.pop("document.querySelector('#fill-card').getClientRects().length == 0") and B.box("number") == "", B.said()); B.shut()
play([start, popup, keys, search, adding, save, card, second, locked]); shutil.rmtree(W, True); end()
