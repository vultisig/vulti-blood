"""A network that has nothing but itself, with a relay in it: for checks of two devices or two people whose codes name no address nearby.
Every address there is this computer's, so the built-in relays' names lead to RELAY (relay/main.go, built with the go.mod of checks/net/derp) and nothing can go out. The
program that calls `enter` starts again inside, as root, with files of its own in the place of the hosts and the roots; nothing in the app knows of it."""
import datetime, os, subprocess as sp, sys, tempfile
def enter(relay):
    """The first time it does not come back: the program begins anew inside. Then: the relay's process."""
    if os.environ.get("VULTI_CLOSED") != "1": os.execvpe("unshare", ["unshare", "--net", "--mount", sys.executable, *sys.argv], {k: v for k, v in os.environ.items() if not k.lower().endswith("_proxy")} | {"VULTI_CLOSED": "1"})
    from cryptography import x509; from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID; from cryptography.hazmat.primitives import hashes, serialization as ser; from cryptography.hazmat.primitives.asymmetric import ec
    sp.run("ip link set lo up && ip route add local default dev lo", shell=True, check=True)
    if sp.run(["ip", "-o", "link"], capture_output=True, text=True).stdout.count("\n") != 1: sys.exit("closed: there is another network here than its own")
    T = tempfile.mkdtemp(prefix="vclosed"); names = [f"tc30{i}a.ipn.dev" for i in range(1, 10)]; now = datetime.datetime.now(datetime.timezone.utc); key, top = (ec.generate_private_key(ec.SECP256R1()) for _ in "ab")
    own = lambda n: x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, n)])
    def signed(who, k, *more):
        c = x509.CertificateBuilder().subject_name(own(who)).issuer_name(own("a root for a test")).public_key(k.public_key()).serial_number(x509.random_serial_number()).not_valid_before(now - datetime.timedelta(days=1)).not_valid_after(now + datetime.timedelta(days=2))
        for e, critical in more: c = c.add_extension(e, critical)
        return c.sign(top, hashes.SHA256()).public_bytes(ser.Encoding.PEM)
    use = lambda ca: x509.KeyUsage(digital_signature=not ca, key_cert_sign=ca, crl_sign=ca, content_commitment=False, key_encipherment=False, data_encipherment=False, key_agreement=False, encipher_only=False, decipher_only=False)
    pem = signed("a root for a test", top, (x509.BasicConstraints(True, None), True), (use(True), True))
    leaf = signed("a relay for a test", key, (x509.BasicConstraints(False, None), True), (x509.SubjectAlternativeName([x509.DNSName(n) for n in names]), False), (use(False), True), (x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), False))
    open(T + "/cert", "wb").write(leaf + pem); open(T + "/key", "wb").write(key.private_bytes(ser.Encoding.PEM, ser.PrivateFormat.PKCS8, ser.NoEncryption()))
    roots = "/etc/ssl/certs/ca-certificates.crt"; open(T + "/roots", "wb").write(open(roots, "rb").read() + pem); open(T + "/hosts", "w").write("127.0.0.1 localhost\n" + "".join(f"127.0.0.1 {n}\n" for n in names))
    for a, b in (("roots", roots), ("hosts", "/etc/hosts")): sp.run(["mount", "--bind", f"{T}/{a}", b], check=True)
    worse(os.environ.get("VULTI_NET", ""))
    return sp.Popen([os.path.abspath(relay), T + "/cert", T + "/key"], stderr=sp.DEVNULL)
def worse(how):
    """VULTI_NET, words with commas between: loss10 (of every hundred packets ten are lost, each way), rate300 (300 kbit a second for all of it), holes (every 40 seconds
    nothing at all goes for 8). Packets as small as on a real network."""
    import threading, time; do = lambda *a: sp.run(a, check=True)
    if not how: return
    do("ip", "link", "set", "lo", "mtu", "1400"); print(f"      a bad network: {how}", flush=True)
    import atexit
    def said():
        """What the network did to them: without packets lost or held back it was no bad one."""
        drops = sum(int(l.split()[0]) for l in sp.run(["iptables", "-L", "INPUT", "-v", "-n", "-x"], capture_output=True, text=True).stdout.splitlines() if "DROP" in l) + lost[0]
        print(f"      of {sp.run(['ip', '-s', 'link', 'show', 'lo'], capture_output=True, text=True).stdout.split('RX:')[1].splitlines()[1].split()[1]} packets {drops} were lost; held back: {' '.join(sp.run(['tc', '-s', 'qdisc', 'show', 'dev', 'lo'], capture_output=True, text=True).stdout.split()[-30:])[:160]}", flush=True)
    lost = [0]; atexit.register(said)
    for w in how.split(","):
        if w.startswith("loss"): do("iptables", "-A", "INPUT", "-i", "lo", "-m", "statistic", "--mode", "random", "--probability", str(int(w[4:]) / 100), "-j", "DROP")
        elif w.startswith("rate"): do("tc", "qdisc", "add", "dev", "lo", "root", "tbf", "rate", w[4:] + "kbit", "burst", "8kb", "latency", "600ms")
        elif w == "holes":
            def holes():
                while True: time.sleep(32); do("iptables", "-I", "INPUT", "1", "-i", "lo", "-j", "DROP"); time.sleep(8); lost[0] += int(sp.run(["iptables", "-L", "INPUT", "1", "-v", "-n", "-x"], capture_output=True, text=True).stdout.split()[0]); do("iptables", "-D", "INPUT", "1")
            threading.Thread(target=holes, daemon=True).start()
        else: sys.exit(f"closed: no such network: {w}")
