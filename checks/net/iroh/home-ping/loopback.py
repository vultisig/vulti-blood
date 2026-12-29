"""A synthetic relay HTTP endpoint for the standalone Blood probe."""
import socket
import subprocess
import sys
from pathlib import Path


def run(exe):
    replies = {
        "redirect": b"302 Found\r\nLocation: /working/ping\r\n\r\n",
        "unavailable": b"503 Unavailable\r\n\r\n",
        "short": b"200 OK\r\nX: unfinished",
        "working": b"204 No Content\r\nX-Probe: ok\r\n\r\n",
    }
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
        listener.bind(("127.0.0.1", 0))
        listener.listen()
        listener.settimeout(6)
        port = str(listener.getsockname()[1])
        with subprocess.Popen([str(Path(exe).resolve()), port]) as client:
            try:
                for path, response in replies.items():
                    conn, _ = listener.accept()
                    with conn:
                        conn.settimeout(3)
                        data = bytearray()
                        while b"\r\n\r\n" not in data and len(data) < 4096:
                            part = conn.recv(512)
                            if not part:
                                break
                            data.extend(part)
                        expected = (f"GET /{path}/ping HTTP/1.1\r\n"
                                    f"Host: 127.0.0.1:{port}\r\n"
                                    "Connection: close\r\n\r\n")
                        if data != expected.encode("ascii"):
                            raise ValueError(f"unexpected probe for {path}")
                        conn.sendall(b"HTTP/1.1 " + response)
                if client.wait(timeout=6):
                    raise RuntimeError(f"Blood probe exited {client.returncode}")
            finally:
                if client.poll() is None:
                    client.kill()
    print("Four loopback probes passed. Only the complete 204 response was selected.")


if __name__ == "__main__":
    run(sys.argv[1])
