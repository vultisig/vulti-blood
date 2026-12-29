"""helper_launch.py VULTI-NATIVE-HOST   Check packaged helper startup with a synthetic sibling."""
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

# No browser or installed app. Echo a single fixture frame over the private
# socket. The helper must launch a separate session with null standard streams.
SIBLING = '''#!/usr/bin/python3
import os, socket, signal
from pathlib import Path
signal.alarm(12)
assert os.getsid(0) == os.getpid()
assert all(os.readlink(f"/proc/self/fd/{fd}") == "/dev/null" for fd in range(3))
with socket.socket(socket.AF_UNIX) as server:
    path = Path(os.environ["XDG_RUNTIME_DIR"]) / "vulti-blood" / "browser.sock"
    server.bind(str(path))
    server.listen(1)
    conn, _ = server.accept()
    with conn:
        msg = conn.recv(4, socket.MSG_WAITALL)
        msg += conn.recv(int.from_bytes(msg, "little"), socket.MSG_WAITALL)
        conn.sendall(msg)
'''

with tempfile.TemporaryDirectory(prefix="helper-") as tmp:
    base = Path(tmp).resolve()
    (base / "vulti-blood").mkdir(mode=0o700)
    folder = base / "sample ' [π] $ !"
    folder.mkdir()
    exe = folder / "vulti-native-host"
    shutil.copyfile(sys.argv[1], exe)
    exe.chmod(0o700)
    app = folder / "vulti-blood"
    app.write_text(SIBLING)
    app.chmod(0o700)
    # No setsid binary on PATH. The sibling name is one literal argument.
    env = {"HOME": str(base), "PATH": str(folder), "XDG_RUNTIME_DIR": str(base)}
    body = b'{"type":"status"}'
    frame = struct.pack("=I", len(body)) + body
    result = subprocess.run([exe], cwd=folder, env=env, input=frame, capture_output=True, timeout=25, check=True)
    assert result.stdout == frame, result.stdout
    print("PASS packaged helper started the synthetic sibling without external commands")
