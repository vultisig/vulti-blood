"""reach.py <vulti-ui> <work folder> <version> <new folder> <first: local|tailcat> <then, comma: local|tailscale|tailcat>
Runs under `checks/net/libtailcat/live.sh GO.so GO.so PEER SCRATCH with python3 .../reach.py ...`: a network of its own with loopback alone, and a relay of tailcat's own beside it.
The Blood app makes a vault and shows its codes; the released version's engine, with tailcat's own library, scans them. With `hosted` in the place of the ways, the
other way round: the released device shows them, the app scans."""
import fcntl, json, os, pathlib, socket, struct, subprocess, sys

here = pathlib.Path(__file__).resolve().parent
app, work, version, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3], pathlib.Path(sys.argv[4])
first, then = sys.argv[5], sys.argv[6].split(",") if len(sys.argv) > 6 else []
hosted = first == "hosted"
real = json.load(open("real.json"))
out.mkdir(parents=True)
out = out.resolve()
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
fcntl.ioctl(s, 0x8916, struct.pack("16sHH4s8x", b"lo:1", socket.AF_INET, 0, socket.inet_aton("100.64.0.7")))  # SIOCSIFADDR: an address of Tailscale's kind on loopback
s.close()
region = {"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
    {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}
(out / "region.json").write_text(json.dumps(region))
(out / "first").write_text(first)
(out / "then").write_text(",".join(then))
a = ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", "type\tVault name\treach test", "type\tVault name again\treach test", "press\tCreate vault",
     "wait\tshowqr\t10", "savekey\ttwo.png", "wait\temergencyformtrue\t90", "press\tSaved on my other device", "wait\tunlocked\t5",
     "nav\tadd", "type\t#0\treach.example", "type\t#1\tme", "type\t#2\tReach-1!word", "press\tSave", "waitentries\t1\t5", "press\tLock", "wait\tlocked\t5"]
for i in range(len(then)):
    a += ["press\tUnlock", "wait\tnamefalse\t3", "type\tVault name\treach test", "press\tUnlock", "wait\thosting\t10", f"savekey\topen{i}.png", "wait\tunlocked\t90", "sleep\t3", "press\tLock", "wait\tlocked\t5"]
if hosted:
    # The app scans what the released device shows.
    a = ["wait\tlocked\t8", "press\tScan", "waitfile\tsetup.png\t60", "drop\tsetup.png", "wait\temergencyformtrue,unlocked,finished,failed\t60", "state", "press\tSaved on my other device", "wait\tunlocked\t10", "press\tLock", "wait\tlocked\t5"]
    for i in range(2):
        a += ["press\tScan", f"waitfile\topen{i}.png\t60", f"drop\topen{i}.png", "wait\tunlocked\t60", f"waitentries\t{1 + i}\t15", "nav\tadd", f"type\t#0\tapp{i}.example", "type\t#1\tme", f"type\t#2\tApp-{i}!word", "press\tSave", f"waitentries\t{2 + i}\t8"] + (["compare\treleased.example\tlate\tMade-1!there"] if i == 0 else []) + ["sleep\t4", "press\tLock", "wait\tlocked\t5"]
(out / "a.txt").write_text("\n".join(a + ["end"]) + "\n")
env = dict(os.environ, VULTI_NET="lt", VULTI_KIND="_vulti._tcp", VULTI_PORT="47823", VULTI_AREA=str(out / "region.json"), VULTI_ROOTS=os.environ["SSL_CERT_FILE"], VULTI_XFER=str(out), VULTI_NAME="Blood app")
(out / "a").mkdir()
blood = subprocess.Popen([app, "walk", out / "a", out / "a.txt"], env=env, stdout=open(out / "a.log", "wb"), stderr=subprocess.STDOUT)
if hosted:
    import segno, threading, time

    def pictures():
        for name in ("setup", "open0", "open1"):
            while not (out / f"{name}.txt").exists():
                time.sleep(0.05)
            segno.make((out / f"{name}.txt").read_text(), error="m").save(str(out / f"{name}.part.png"), scale=8, border=4)
            (out / f"{name}.part.png").rename(out / f"{name}.png")
    threading.Thread(target=pictures, daemon=True).start()
r = subprocess.run([here / "run.sh", work, "hosted" if hosted else "reach", version, out], env=dict(os.environ, JNA_PATH=os.environ["GO_LIB"], HEAP="1g"), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=400)
print(r.stdout.decode("utf-8", "replace"), end="")
try:
    blood.wait(20)
except subprocess.TimeoutExpired:
    blood.kill()
log = (out / "a.log").read_text(errors="replace")
print("the app:", sum(l.startswith("ok  ") for l in log.splitlines()), "steps well;", *[l for l in log.splitlines() if l.startswith("FAIL")])
sys.exit(r.returncode)
