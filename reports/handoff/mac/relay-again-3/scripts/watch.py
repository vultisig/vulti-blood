"""watch.py OUT LIMIT: until killed, every 100 ms the TCP connections (netstat -anv) of programs started from this scratch folder that leave
this Mac; each (pid, own port, far end) once, with its time. Past LIMIT the programs are ended. The signed app and everything else is passed over."""
import re, subprocess, sys, time, os, signal
out, limit = open(sys.argv[1], "a", buffering=1), int(sys.argv[2]); seen, mine = set(), {}
own = tuple(set(re.findall(r"inet6? ([0-9a-f.:]+)", subprocess.run(["ifconfig"], capture_output=True, text=True).stdout)))   # this Mac to itself is not counted
def is_mine(p):
    if p not in mine: mine[p] = "/mac3/e75/r/" in subprocess.run(["ps", "-o", "command=", "-p", p], capture_output=True, text=True).stdout
    return mine[p]
print("watching", file=out)
while True:
    for l in subprocess.run(["netstat", "-anv", "-p", "tcp"], capture_output=True, text=True).stdout.split("\n"):
        m = re.match(r"tcp\S*\s+\d+\s+\d+\s+(\S+)\s+(\S+)\s+(\S+)\s.*?[A-Za-z][^:]*:(\d+)", l)
        if not m or m[3] == "LISTEN" or m[2].startswith(("127.", "*", "::1", "fe80", "localhost", "169.254.")) or m[2].rsplit(".", 1)[0].split("%")[0] in own: continue
        k = (m[4], m[1].rsplit(".", 1)[-1], m[2])
        if k in seen or not is_mine(m[4]): continue
        seen.add(k); print(f"{time.time():.2f}\t{k[0]}\t{k[1]}\t{k[2]}\t{m[3]}", file=out)
        if len(seen) > limit:
            print("OVER THE LIMIT: ended", file=out)
            for p in {x[0] for x in seen}: os.kill(int(p), signal.SIGTERM)
            sys.exit(1)
    time.sleep(0.1)
