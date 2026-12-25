#!/usr/bin/env python3
"""pending.py OUT [RUNS]: what blood-mcp leaves on its main stack of the line an
old helper hands it in VULTI_MCP_PENDING. Linux. OUT is build.sh's folder. An
app that never answers holds the line, and /proc/PID/mem is searched from
outside, with the scanner library (wipe/scan.c) loaded into blood-mcp and
without. The "secret" is random letters of this run."""
import os, random, socket, string, subprocess, sys, tempfile, time

out, runs = os.path.abspath(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 60
d = tempfile.mkdtemp(prefix="vb")
os.mkdir(d + "/scan")
for scanner in (False, True):
    hits = most = 0
    for _ in range(runs):
        secret = "".join(random.choice(string.ascii_letters) for _ in range(60)).encode()
        if os.path.exists(d + "/a"):
            os.unlink(d + "/a")
        app = socket.socket(socket.AF_UNIX)
        app.bind(d + "/a")
        app.listen(4)
        env = {"HOME": d, "PATH": "/usr/bin:/bin", "VULTI_AGENT_SOCKET": d + "/a", "VULTI_MCP_PENDING": '{"id":1,"x":"%s"}' % secret.decode()}
        if scanner:
            env |= {"LD_PRELOAD": out + "/scan.so", "VB_SCAN_DIR": d + "/scan"}
        p = subprocess.Popen([out + "/blood-mcp"], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        time.sleep(0.06)
        stack = next(l for l in open(f"/proc/{p.pid}/maps") if l.rstrip().endswith("[stack]"))
        lo, hi = (int(x, 16) for x in stack.split()[0].split("-"))
        with open(f"/proc/{p.pid}/mem", "rb") as m:
            m.seek(lo)
            memory = m.read(hi - lo)
        n = sum(secret[j:j + 8] in memory for j in range(53))
        hits, most = hits + (n > 0), max(most, n)
        p.kill()
        p.wait()
        app.close()
    print(f"scanner {'loaded' if scanner else 'not loaded'}: 8 letters or more in {hits} of {runs} runs, at most {most} places")
