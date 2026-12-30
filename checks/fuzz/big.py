#!/usr/bin/env python3
"""Large inputs of the kinds that make a reader slow, one by one: big.py FOLDER_OF_PROGRAMS SCRATCH [target ...]
Prints for each the time of the Rust and of Blood (core), or of Blood alone (net), where either took more than 50 ms; a finding or a hang always."""
import json, os, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
progs, work, only = sys.argv[1], sys.argv[2], sys.argv[3:]
M = 1 << 20
def fill(b, n=M): return (b * (n // len(b) + 1))[:n]
TEXT = {c: fill(c.encode()) for c in ["a", " ", "/", ".", "%", "%41", "&", "=", ":", "@", "\n", "\r\n", '"', ",", '""', "é", "\u3000", "a.", "-", "xn--", "\\", "[", "?a=b", "9", "ß", "\u0301", "<", "\u202e", "İ"]}
JSON = {"open arrays": fill(b"["), "nested": b"[" * 400000 + b"]" * 400000, "nested objects": b'{"a":' * 150000 + b"1" + b"}" * 150000, "escapes": b'"' + fill(b"\\u0041") + b'"', "one text": b'"' + fill(b"a") + b'"', "members": b"{" + b",".join(b'"%d":1' % i for i in range(90000)) + b"}",
        "one name": b"{" + b",".join([b'"records":1'] * 80000) + b"}", "numbers": b"[" + b",".join([b"1e5"] * 250000) + b"]", "long number": fill(b"9"), "spaces": fill(b" ") + b"{}", "backslashes": b'"' + fill(b"\\\\") + b'"'}
hexed = lambda i: b"%064x" % i
rec = lambda n, k=40: b'{"records":{' + b",".join(b'"%s":"%s"' % (hexed(i), b"ab" * k) for i in range(n)) + b'},"retired":{}}'
same = lambda n: b'{"records":{' + b",".join([b'"%s":"abab"' % hexed(1)] * n) + b'},"retired":{}}'
lists = lambda n: b'{"records":[' + b",".join(b'"%s"' % hexed(i) for i in range(n)) + b'],"retired":[' + b",".join(b'"%s"' % hexed(i) for i in range(n)) + b"]}"
packed = lambda k: bytes([k]) + struct.pack(">I", 32000) + b"".join(i.to_bytes(32, "big") for i in range(32000)) + bytes(4)
two = lambda a, b: struct.pack(">H", len(a)) + a + b
csv = {"rows": b"name,url,username,password\n" + b"".join(b"a%d,https://a%d.com,u,p\n" % (i, i) for i in range(30000)), "same rows": b"name,url,username,password\n" + b"a,https://a.com,u,p\n" * 50000, "columns": b",".join([b"url"] * 200000) + b"\n" + b"," * 200000, "quotes": b'url,password\n"' + fill(b'""'), "open quote": b'url,password\na,"' + fill(b"a\n"),
       "one site": b"name,url,username,password\n" + b"".join(b"a,https://a.com,u%d,p\n" % i for i in range(40000)), "keeper": b"".join(b"f,t,u,p,https://a.com,n,sf," + b"x,y," * 20 + b"\n" for _ in range(6000)), "notes": b"url,password,note\na.com,p," + fill(b"\xcc\x81")}
steps = lambda k, parts: b"".join(bytes([k]) + struct.pack(">H", len(p)) + p for p in parts)
http = b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n"
names = b"\0\0\x84\0" + struct.pack(">4H", 0, 5000, 0, 0) + b"".join(b"\1a" * 120 + b"\0" + b"\0\x0c\0\1\0\0\0\1\0\0" for _ in range(200))
chain = b"\0\0\x84\0" + struct.pack(">4H", 0, 4000, 0, 0) + b"\1a\0\0\1\0\1\0\0\0\1\0\0" + b"".join(struct.pack(">H", 0xc000 | 12 + 13 + 12 * max(i - 1, 0)) + b"\0\1\0\1\0\0\0\1\0\0" for i in range(4000))
SRV = b"\6_vulti\4_tcp\5local\0"
flood = lambda j: b"\0\0\x84\0" + struct.pack(">4H", 0, 60, 0, 0) + b"".join(b"\4%04d" % (60 * j + i) + SRV + b"\0\x21\0\1\0\0\x10\0\0\x0f" + bytes(4) + b"\1\1" + b"\1h\5local\0" for i in range(60))
CASES = {("core", t): TEXT for t in "otp transfer wifi barcode printed zone pairtext text site".split()}
for t in "vault share log quick activitybox codefile package note shared record backup".split(): CASES["core", t] = JSON
CASES["core", "log"] = {**JSON, "records": rec(6000), "one record": same(14000), "large record": rec(2, 200000)}
CASES["core", "csv"] = {**TEXT, **csv}
CASES["core", "codefile"] = {**JSON, "links": b"otpauth://totp/a?secret=GEZDGNBV\n" * 30000, "lines": b"a\n" * 500000, "aegis": json.dumps({"version": 1, "header": {}, "db": {"entries": [{"type": "totp", "name": "a", "issuer": "b", "info": {"secret": "GEZDGNBV", "algo": "SHA1", "digits": 6, "period": 30}}] * 7000}}).encode()}
CASES["core", "sync"] = {k: b"\1\1" + v for k, v in {**JSON, "records": rec(6000), "one record": same(14000), "ids": lists(7000), "packed summary": packed(0xb1), "packed delta": packed(0xb2), "sketch": packed(0xb3), "claims": b"\xb2" + b"\xff" * 12}.items()}
CASES["core", "ssh"] = {k: two(b"", v[:60000]) for k, v in TEXT.items()}
CASES["net", "dns"] = {"names": names[:65535], "chain": chain[:65535]}
CASES["net", "bonjour"] = {"names": steps(0, [names[:60000]] * 15), "chain": steps(0, [chain[:60000]] * 15), "many instances": steps(0, [flood(j) for j in range(200)]), "questions": steps(0, [b"\0\0\0\0" + struct.pack(">4H", 9000, 0, 0, 0) + (SRV[:0] + SRV + b"\0\x0c\0\1") * 2700] * 15)}
CASES["net", "fetch"] = {"small chunks": http + b"1\r\na\r\n" * 150000, "extensions": http + b"1;" + fill(b"x"), "headers": b"HTTP/1.1 200 OK\r\n" + b"a: b\r\n" * 150000, "trailers": http + b"0\r\n" + b"a: b\r\n" * 150000, "body": b"HTTP/1.1 200 OK\r\n\r\n" + fill(b"\r\n")}
CASES["net", "relaymap"] = {**JSON, "regions": json.dumps({"Regions": {str(i): {"RegionID": i, "Nodes": [{"HostName": "a"}] * 90} for i in range(1, 1000)}}).encode()[:3 * M], "deep region": b'{"Regions":{"1":' + b'{"Nodes":[' * 90000}
CASES["net", "hello"] = JSON
CASES["net", "frames"] = {"empty": bytes(M), "small": struct.pack(">I", 2) * 1 + (b"{}" + struct.pack(">I", 2)) * 170000}
CASES["net", "proxy"] = {**TEXT, "list": b"http://p:1\n" + fill(b"10.0.0.0/8,a.b,")}
CASES["net", "dbus"] = {}
CASES["net", "cert"] = {"zeros": bytes(M), "sequences": fill(b"\x30\x80"), "pem": b"-----BEGIN CERTIFICATE-----\n" * 35000, "pem lines": b"-----BEGIN CERTIFICATE-----\n" + b"AA\n" * 300000}
CASES["net", "tls"] = {"small records": steps(0, [b"\x16\3\3\0\1\2"] * 60000), "one hello": steps(0, [b"\x16\3\3\x40\0" + bytes(16384)] * 60)}
CASES["net", "derp"] = {"headers": steps(0, [b"HTTP/1.1 101 x\r\n"] + [b"a: b\r\n" * 5000] * 20), "small": steps(0, [b"a"] * 300000)}
CASES["net", "irohrelay"] = {"headers": steps(0, [b"HTTP/1.1 101 x\r\n"] + [b"a: b\r\n" * 5000] * 20), "small": b"\1\0\0\2\0\0\3\0\0" + steps(0, [b"\x82"] * 300000), "pieces": b"\1\0\0\2\0\0\3\0\0" + steps(0x16, [b"\6" + bytes(33)]) + steps(6, [b"a"] * 200000), "pings": b"\1\0\0\2\0\0\3\0\0" + steps(0, [b"\x89\0" * 30000] * 17)}
CASES["net", "irohaddress"] = {**TEXT, "path": b"https://a.example/" + fill(b"a/"), "headers": b"HTTP/1.1 200 OK\r\n" + b"a: b\r\n" * 150000}
os.makedirs(work, exist_ok=True)
def one(job):
    (prog, target), name, data = job
    f = os.path.join(work, f"{target}-{''.join(c if c.isalnum() else '_%x' % ord(c) for c in name)}")
    open(f, "wb").write(data)
    try: r = subprocess.run([os.path.join(progs, prog), "-timeout=120", "-rss_limit_mb=3000", "-artifact_prefix=" + work + "/", f], env={**os.environ, "FZ": target, "FZ_TIME": "1"}, capture_output=True, timeout=150)
    except subprocess.TimeoutExpired: return (999, f"{prog:5}{target:12}{name[:20]!r:24}{len(data):9} HANG: more than 150 s")
    e = r.stderr.decode(errors="replace"); t = [l for l in e.splitlines() if l.startswith("TIME")]; ms = [l for l in e.splitlines() if l.startswith("Executed ")]
    if r.returncode: return (998, f"{prog:5}{target:12}{name[:20]!r:24}{len(data):9} STOPPED: " + next((l for l in e.splitlines() if "FINDING" in l or "ERROR" in l), "?")[:120])
    if t: _, _, a, _, b, _, w, fn = t[0].split(); slow = max(float(a), float(b)); s = f"rust {float(a) * 1000:7.0f} ms  blood {float(b) * 1000:7.0f} ms  slowest {fn} {float(w) * 1000:.0f} ms"
    else: slow = int(ms[-1].split(" in ")[1].split()[0]) / 1000; s = f"blood {slow * 1000:7.0f} ms"
    return (slow, f"{prog:5}{target:12}{name[:20]!r:24}{len(data):9} {s}")
jobs = [(k, n, d) for k, v in CASES.items() if not only or k[1] in only for n, d in v.items()]
with ThreadPoolExecutor(int(os.environ.get("JOBS", "2"))) as p: rows = sorted(p.map(one, jobs), reverse=True)
for slow, l in rows:
    if slow > 0.05: print(l)
print(len(rows), "inputs,", sum(r[0] <= 0.05 for r in rows), "under 50 ms")
