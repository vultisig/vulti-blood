"""A TPM 2.0 in software behind /dev/tpmrm0, for one program at a time.  with Tpm(state, log): ...   Every command and answer goes into `log`.
swtpm has no device of its own without a kernel module: a pseudo-terminal in raw mode stands for it. Transient objects end with each `with`, as the kernel's manager ends them when the device is closed."""
import os, pty, socket, struct, subprocess as sp, tempfile, threading, time, tty, select
DEV = "/dev/tpmrm0"
class Tpm:
    def __init__(s, state, broken=None): s.state, s.log, s.broken = state, [], broken
    def __enter__(s):
        if os.path.lexists(DEV) and not os.path.islink(DEV): raise SystemExit("this machine has a TPM of its own: not touched")
        os.makedirs(s.state, exist_ok=True); s.t = tempfile.mkdtemp(prefix="vtpm"); p = s.t + "/s"
        s.p = sp.Popen(["swtpm", "socket", "--tpm2", "--tpmstate", "dir=" + s.state, "--server", "type=unixio,path=" + p, "--ctrl", "type=unixio,path=" + s.t + "/c", "--flags", "not-need-init,startup-clear"])
        s.c = socket.socket(socket.AF_UNIX)
        for _ in range(100):
            try: s.c.connect(p); break
            except OSError: time.sleep(0.05)
        s.m, s.s = pty.openpty(); tty.setraw(s.s); tty.setraw(s.m); os.chmod(os.ttyname(s.s), 0o600)
        if os.path.islink(DEV): os.unlink(DEV)
        os.symlink(os.ttyname(s.s), DEV); s.on = True; s.th = threading.Thread(target=s.run, daemon=True); s.th.start(); return s
    def whole(s, read):
        b = b""
        while len(b) < 10: b += read(10 - len(b))
        n = struct.unpack(">I", b[2:6])[0]
        while len(b) < n: b += read(n - len(b))
        return b
    def run(s):
        try:
            while s.on:
                if not select.select([s.m], [], [], 0.1)[0]: continue
                q = s.whole(lambda n: os.read(s.m, n)); s.c.sendall(q); a = s.whole(s.c.recv)
                if s.broken: a = s.broken(q, a)
                s.log.append((q, a)); v = a
                while v: v = v[os.write(s.m, v):]
        except OSError: pass
    def __exit__(s, *_):
        s.on = False; s.th.join(2); os.unlink(DEV); s.c.close(); s.p.terminate(); s.p.wait(); os.close(s.m); os.close(s.s)
