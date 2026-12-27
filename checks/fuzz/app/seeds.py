#!/usr/bin/env python3
"""seeds.py CORPUS: messages of the extension (extension/background.js of vultisig/vulti), by hand"""
import base64, json, os, sys
d = sys.argv[1] + "/browser"; os.makedirs(d, exist_ok=True)
link = "otpauth://totp/Bank:ann?secret=JBSWY3DPEHPK3PXP&issuer=Bank"
all = [{"type": "status"}, {"type": "query", "host": "login.bank.com"}, {"type": "find", "query": " bank "}, {"type": "save", "host": "bank.com", "username": "ann", "password": "p\"\\\u0001é", "url": "https://bank.com/l"},
       {"type": "edit", "host": "bank.com", "username": "ann", "new_username": "bob", "password": "p", "new_host": " www.bank.com "}, {"type": "add-code", "host": "bank.com", "username": "ann", "text": link}, {"type": "add-code", "host": "bank.com", "text": "JBSW Y3DP-EHPK 3PXP"},
       {"type": "add-code", "host": "bank.com", "text": "", "images": ["AAAA", "!", 7, base64.b64encode(link.encode()).decode()]}, {"type": "cards", "host": "shop.co.uk"}, {"type": "generate", "style": {"words": 4, "digits": True, "special": 0, "max": 12.0}}, {"type": "generate", "style": {"words": -1, "max": 1e99}},
       {"type": "used", "host": "bank.com", "username": "ann", "on": "a.b"}, {"type": "code-ask", "host": "bank.com", "username": "ann"}, {"type": "code-ask-status", "id": "7"}, {"type": "agent-fill", "host": "bank.com"}, {"type": "agent-sites", "hosts": ["a.bank.com", None, "x y", "bücher.de", "10.0.0.1"]},
       {"type": "agent-filled", "rotation": "r1", "filled": {"username": True, "current_password": 1, "new_password_fields": 2, "code": False, "reason": "no_fields", "after_submit": {"left_form": True, "error_shown": 0}}}, {"type": "nothing"}, [], {}]
for i, m in enumerate(all):
    for k in (b"0", b"1"): open(f"{d}/hand-{i:02}{k.decode()}", "wb").write(k + json.dumps(m, ensure_ascii=False).encode())
