#!/usr/bin/env python3
"""seeds.py CORPUS: messages of the extension (extension/background.js of vultisig/vulti), by hand"""
import base64, json, os, sys
d = sys.argv[1] + "/browser"; os.makedirs(d, exist_ok=True)
link = "otpauth://totp/Bank:ann?secret=JBSWY3DPEHPK3PXP&issuer=Bank"
all = [{"type": "status"}, {"type": "query", "host": "login.bank.com"}, {"type": "find", "query": " bank "}, {"type": "save", "host": "bank.com", "username": "ann", "password": "p\"\\\u0001é", "url": "https://bank.com/l"},
       {"type": "edit", "host": "bank.com", "username": "ann", "new_username": "bob", "password": "p", "new_host": " www.bank.com "}, {"type": "add-code", "host": "bank.com", "username": "ann", "text": link}, {"type": "add-code", "host": "bank.com", "text": "JBSW Y3DP-EHPK 3PXP"},
       {"type": "add-code", "host": "bank.com", "text": "", "images": ["AAAA", "!", 7, base64.b64encode(link.encode()).decode()]}, {"type": "cards", "host": "shop.co.uk"}, {"type": "generate", "style": {"words": 4, "digits": True, "special": 0, "max": 12.0}}, {"type": "generate", "style": {"words": -1, "max": 1e99}},
       {"type": "used", "host": "bank.com", "username": "ann", "on": "a.b"}, {"type": "code-ask", "host": "bank.com", "username": "ann"}, {"type": "code-ask-status", "id": "7"}, {"type": "agent-fill", "host": "bank.com"}, {"type": "agent-sites", "hosts": ["a.bank.com", None, "x y", "bücher.de", "10.0.0.1"]},
       {"type": "agent-filled", "rotation": "r1", "filled": {"username": True, "current_password": 1, "new_password_fields": 2, "code": False, "reason": "no_fields", "after_submit": {"left_form": True, "error_shown": 0}}}, {"type": "nothing"}, [], {}, {"type": "front", "mark": "0a1b"}, {"t": "front", "mark": "0a\"1b"}, {"type": "homes"}, {"type": "query", "host": "bank.com", "mark": "0a1b"}]
for i, m in enumerate(all):
    for k in (b"0", b"1"): open(f"{d}/hand-{i:02}{k.decode()}", "wb").write(k + json.dumps(m, ensure_ascii=False).encode())

# The app's own files and messages, a note, a scanned text. Every key in them is made up here.
def put(t, *all):
    os.makedirs(f"{sys.argv[1]}/{t}", exist_ok=True)
    for i, b in enumerate(all): open(f"{sys.argv[1]}/{t}/hand-{i:02}", "wb").write(b if isinstance(b, bytes) else b.encode())
b64 = lambda b: base64.b64encode(b).decode(); pin = lambda n: b64(bytes([4]) + bytes([n]) * 64)
put("places", "main", "main/roster.json", "main/member/vault.bin", "main/quick.bin", "quick.bin", "quick-memo.bin", "quick-decoy.bin", "ssh-root.bin", "ssh-keys.json", "slots/" + "0a" * 32, "0a" * 32, "blobs/ab", "../x", "a/../b", "/a", "a//b", "a/.", "main/", "main/main", "homes/0/main", "a\0b", "active-vault", "main.log")
slot = {"v": 1, "share": b64(bytes(40)), "vault": b64(bytes(60)), "log": b64(b"log"), "roster": {"1": pin(1), "2": pin(2)}, "names": {"1": "Ann's Mac", "2": "Zo\u00eb", "300": "x"}, "key_unchecked": 3, "recent": {"id-1": 1790000000, "id-2": 1.5}, "addrs": ["10.0.0.1:47823"], "tcs": {"2": "tc"}, "tcs_at": {"2": 7}, "backup": None, "prev": {"share": "AA=="}}
put("slottext", json.dumps(slot), json.dumps({**slot, "roster": {}}), json.dumps({**slot, "spare_unchecked": 4294967296, "names": 7}), json.dumps({**slot, "roster": {"0": pin(1)}}), json.dumps({**slot, "roster": {"1": pin(1), "01": pin(2)}}), json.dumps({**slot, "roster": {"1": pin(1), "256": pin(2)}}), "{}")
roster = {"v": 1, "device": 1, "roster": {"1": pin(1), "2": pin(2)}, "tcs": {"2": "tc"}, "tcs_at": {"2": 1790000000}, "seen": 1790000000, "from": 1787408000, "have": ["0a1b2c3d"], "mine": ["x"], "news": 2, "newsAt": 1790000001}
put("message", json.dumps(roster), json.dumps({"v": 1, "seen": 5, "notes": [b64(b"n"), 7, None]}), json.dumps({"t": "hello", "sid": "00" * 16, "name": "Ann", "id": 2, "resp": b64(bytes(99))}), json.dumps({"t": "restore_vault", "vault": "work"}), json.dumps({"t": "restore_request"}), json.dumps({"t": "help_done", "ok": True}),
    json.dumps({"t": "saved", "names": {"1": "  Ann  ", "2": "", "3": "x" * 80, "4": "no"}, "n": [1, 2, 18446744073709551615], "m": {"255": "AA==", "7": "AAE="}}), '{"a":1,"a":2,"":{}}', '{"\\u0061":[],"b":"\\ud800"}', '[1]')
P384 = "3076301006072A8648CE3D020106052B8104002203620004" + "AA87CA22BE8B05378EB1C71EF320AD746E1D3B628BA79B9859F741E082542A385502F25DBF55296C3A545E3872760AB73617DE4A96262C6F5D9E98BF9292DC29F8F41DBD289A147CE9DA3113B5F0B8C00A60B1CE1D7E819D7A431D7C90EA0E5F"
def head(public, sealed=80, version=2): p = json.dumps(public).encode(); return b"VULTIBAK" + version.to_bytes(4, "big") + (4 + len(p) + sealed).to_bytes(4, "big") + len(p).to_bytes(4, "big") + p + bytes(sealed)
put("backupid", head({"p3": P384, "wrapped_m": "00ff" * 30}) + b"blobs", head({"wrapped_m": "aB", "p3": P384, "x": [1]}), head({"p3": P384, "wrapped_m": ""}), head({"p3": P384[:-2], "wrapped_m": "00"}), head({}, 64, 1), '{"wrapped_m":"00","v":1}')
codes = sorted(set(__import__("re").findall(r"VULTI1:03[0-9A-F]{120,}(?:\.[0-9A-F]+)?", open(os.path.dirname(os.path.abspath(__file__)) + "/../../../mac/differential/src/pairing.rs", errors="ignore").read()))) if os.path.exists(os.path.dirname(os.path.abspath(__file__)) + "/../../../mac/differential/src/pairing.rs") else []
qr = "VULTI1:0302E1737DE24CD7B7D203AFCEF02AA5305303B1D9E32E4572685E97AEB1E58DEE9E8388FB9E58778081877AE7FACEC12C735A02B418E7286C2EC2C7A071D7F9CBDA6B4733AE6118F6718764FFB81BE8FC68FE5A3393F8AACB18ABDC04A5BF6B74091C6A03AFCEF02AA530537869D5D79BCB5810.69CC877374616E62756C"
put("scanned", *[p + c for c in [qr, qr.split(".")[0], "VULTI1:WORK x.78", *codes[:10]] for p in ("", "VULTI-RESTORE-1:", "VULTI-RESTORE-1:VULTI-RESTORE-1:", "https://vulti.org/c#")])
note = "# Head\n- a **b** _c_ ~~d~~ `e` [f](https://g.example/h) ==i==\n- [ ] one\n- [x] two\n  1. n\n> q\n\n---\n| a | b |\n|---|---|\n| 1 | 2 |\n```\ncode **x**\n```\n![](vulti-file:0a1b2c)\n\u00e9\U0001f511 __w__ *z*\n"
put("notetext", *[bytes([k, 0, 5]) + note.encode() for k in (0, 9, 40, 90, 130, 160)], *[bytes([3, 0, 2]) + l.encode() for l in note.split("\n")], b"\0\0\0" + b"[a](b" * 40, b"\0\0\0" + b"**a_*" * 40, b"\0\0\0a\r\n\xe2\x80\xa8- b\xc2\x85c")

# Steps for a phone and its watch, for two devices that add one, and for a message in pieces (wrist.blood says which byte does what).
def put_as(t, n, b): os.makedirs(f"{sys.argv[1]}/{t}", exist_ok=True); open(f"{sys.argv[1]}/{t}/{n}", "wb").write(bytes(b))
# wrist: [most, first] then ops
put_as("wrist","hello",[0,0, 4,0])
put_as("wrist","unlock",[0,0, 4,1, 11,0, 12,0])
put_as("wrist","unlock-late",[0,0, 11,0, 4,0, 12,0, 2,3])
put_as("wrist","unlock-bad",[0,0, 4,1, 11,0, 12,7,9])
put_as("wrist","stranger",[0,0, 4,14, 11,0, 2,3])
put_as("wrist","code",[0,0, 4,1, 14, 7,1, 3,2, 0,1, 3,7])
put_as("wrist","pieces",[0,0, 4,0, 15,0])
put_as("wrist","near",[0,0, 4,0, 7,0, 6,2, 0,2,1,1,65, 8,6,9])
put_as("wrist","add",[0,0, 18, 3,2, 16,0,0, 4,0, 7,0, 0,2, 4,5,4, 5,2,2,1,65,66, 17,0, 7,0, 1,0])
put_as("wrist","small",[1,0, 4,1, 11,0, 12,0])
put_as("wrist","raw",[0,0, 4,0, 0,30,1]+[4]+[1]*16+[0,0,0,1]+[0]*9)
put_as("wrist","left",[0,0, 4,0, 7,0, 5,1, 6,2,1,1,65])
for l in (0,1):
    put_as("helper",f"whole{l}",[l,0,2,4]); put_as("helper",f"end{l}",[l,0,5]); put_as("helper",f"twice{l}",[l,0,2,2,0,2,4]); put_as("helper",f"changed{l}",[l,0,2|0x18,5,1,2,1,65,66]); put_as("helper",f"ready{l}",[l,0x20,0,2,1,65,66,2])
put_as("pieces","whole",[200,0,0,0,0]); put_as("pieces","long",[200,1,0,0,0,0]); put_as("pieces","short",[0,0,0,0,0]); put_as("pieces","order",[200,0,0,200,2,0]); put_as("pieces","ping",[200,0,0,255,0]); put_as("pieces","cut",[200,0,0,230,4,0]); put_as("pieces","size",[200,0,0,220,3])
for l in (0, 1): put_as("helper", f"near{l}", [l, 0, 2 | 0x18, 4, 4, 3]); put_as("helper", f"record{l}", [l, 0, 2, 4 | 0x18, 6, 4, 0]) ; put_as("helper", f"proof{l}", [l, 0, 2 | 0x18, 5, 4, 3])
put_as("wrist", "attached", [0, 0, 4, 1, 7, 0xc1, 0, 1, 10, 2, 3, 1, 107, 101, 121, 120]); put_as("wrist", "long", [0, 0, 4, 1, 7, 0xc1, 0, 0, 103]); put_as("wrist", "short", [0, 0, 4, 0, 0, 2, 1, 132, 0])
# given.blood: a file in pieces, addresses in three messages, the lists beside the vault.
import hashlib
one = hashlib.sha256(bytes((i * 7) & 255 for i in range(5))).hexdigest()
put_as("fileparts", "whole", [0, 40, 1, 40, 2, 40]); put_as("fileparts", "two", [0, 1, 0, 40, 2, 9, 2, 9, 2, 40]); put_as("fileparts", "none", [28, 0, 0, 40]); put_as("fileparts", "left", [0, 1, 2, 40, 0, 1]); put_as("fileparts", "asks", [3, 5])
for w in range(1, 6): put_as("fileparts", f"wrong{w}", [2, 9, 2 | w << 2, 40, 2, 40])
put("fileparts", b"\xff" + json.dumps({"t": "blob", "id": one, "seq": 0, "last": True, "data": b64(bytes(i * 7 for i in range(5)))}).encode())
said = [json.dumps(m) for m in ({"t": "confirmed", "tc": "tcAAAA"}, {"t": "roster", "tcs": {"1": "tcB", "2": "tcC", "3": "tcD"}}, {"t": "hello", "tc": "tcE", "tc_at": 1790000000, "tcs": {"1": "tcF", "2": "tcG", "3": "tcH"}, "tcs_at": {"1": 1790000001, "3": 18446744073709551615}})]
put("addresses", *[bytes([k]) + "\n".join(said).encode() for k in (0, 1, 2, 4, 9, 131)])
put("kept", json.dumps([{"blob": "AAEC", "name": "Zo\u00eb \"k\"", "signer": "device:1"}, {"blob": "AA==", "name": "n", "signer": "two", "keyId": b64(bytes(16)), "home": 1, "mark": "0a1b"}, {"blob": "", "name": "", "signer": "", "keyId": None, "home": 1}]),
    json.dumps({"v": 1, "passkeys": [{"rp": "a.example", "user": "ann", "id": "AAEC", "handle": "AA=="}], "codes": [{"host": "b.example", "label": "bob"}]}), json.dumps({"v": 1, "done": ["0a" * 16, "x", 7, "0A" * 16]}), ("0a" * 16 + "\n" + "0b" * 16 + "\nx\n").encode(), "[]")
