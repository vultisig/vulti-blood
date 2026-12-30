"""judge.sh's helper.   judge.py cut ENTRY PROGRAM OUT     the entry's layer AskApple into the program
                        judge.py run JUDGE FOLDER          a relay with a self-made certificate, and what it hears in each case"""
import os, re, socket, ssl, subprocess, sys, threading
from pathlib import Path


def cut(entry, program, out):
    t = Path(entry).read_text()
    if t.count("provide { AskApple } {") != 1: sys.exit("judge: the entry does not open the road with AskApple")
    m = re.search(r"(?ms)^layer AskApple: libtailcat\.Trust needs \{[^}]*\} \{\n.*?^\}\n", t)
    if not m: sys.exit("judge: the entry has no layer AskApple")
    layer = re.sub(r" needs \{[^}]*\}", "", m[0], count=1)
    if os.environ.get("BREAK") == "yes": layer = layer.replace("ui_shell.judge.trusts(chain, host)", "true")
    p = Path(program).read_text()
    if p.count("//LAYER\n") != 1: sys.exit("judge: judge.blood has no place for the layer")
    Path(out).write_text("namespace app\n\n" + p.replace("//LAYER\n", layer))


def relay(folder):
    """Its port, and what it hears: for each connection, whether anything came after the handshake."""
    Path(folder, "c.cnf").write_text("[req]\ndistinguished_name=n\nx509_extensions=x\nprompt=no\n[n]\nCN=localhost\n[x]\nsubjectAltName=DNS:localhost,DNS:other.example\n"
                                    "basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\n")
    subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-keyout", f"{folder}/k.pem", "-out", f"{folder}/c.pem",
                    "-days", "2", "-config", f"{folder}/c.cnf"], check=True, capture_output=True)
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(f"{folder}/c.pem", f"{folder}/k.pem")
    s = socket.create_server(("127.0.0.1", 0)); heard = []

    def one(raw):
        raw.settimeout(8)
        try:
            with c.wrap_socket(raw, server_side=True) as t: heard.append(bool(t.recv(1)))
        except OSError: heard.append(False)     # it hung up at the certificate

    def serve():
        while True:
            try: raw, _ = s.accept()
            except OSError: return
            threading.Thread(target=one, args=(raw,), daemon=True).start()
    threading.Thread(target=serve, daemon=True).start()
    return s.getsockname()[1], heard


def run(program, folder):
    port, heard = relay(folder); bad = 0
    # With nobody to judge it no relay is even dialled; one that a list of roots refuses is, again and again.
    for what, way, host, want in (("Apple says yes", "given", "localhost", True), ("Apple says no", "given", "other.example", False), ("nobody is given", "none", "localhost", False)):
        heard.clear(); r = subprocess.run([program, way, host, str(port)], capture_output=True, text=True, timeout=60)
        ok = r.returncode == 0 and (len(heard) == 0 if way == "none" else len(heard) > 0 and any(heard) == want); bad += not ok
        print(f"{'ok' if ok else 'WRONG'}: {what}: {len(heard)} connections, {sum(heard)} with a request{' ' + r.stderr.strip()[-200:] if r.stderr else ''}", flush=True)
    print(f"judge: {3 - bad} of 3"); sys.exit(bad > 0)


{"cut": cut, "run": run}[sys.argv[1]](*sys.argv[2:])
