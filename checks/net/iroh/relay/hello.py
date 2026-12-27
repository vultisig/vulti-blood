"""hello.py RELAY: starts the real iroh-relay and shows what it answers before a client has proved its key."""
import subprocess,socket,time,base64,os,sys
p=subprocess.Popen([sys.argv[1],"--dev","--config-path",os.path.join(os.path.dirname(os.path.abspath(__file__)),"relay.toml")],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
try:
    for _ in range(100):
        try: s=socket.create_connection(("127.0.0.1",3340),1); break
        except OSError: time.sleep(.05)
    s.sendall(b"GET /ping HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n"); print("ping:",s.recv(4096).split(b"\r\n")[0].decode())
    for sub in ("iroh-relay-v3, iroh-relay-v2, iroh-relay-v1","iroh-relay-v2","iroh-relay-v3",None):
        s=socket.create_connection(("127.0.0.1",3340),2); s.settimeout(2)
        s.sendall(("GET /relay HTTP/1.1\r\nHost: 127.0.0.1:3340\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n%s\r\n"%(base64.b64encode(os.urandom(16)).decode(),"sec-websocket-protocol: %s\r\n"%sub if sub else "")).encode())
        b=b""
        try:
            while b"\r\n\r\n" not in b: b+=s.recv(4096)
            h,r=b.split(b"\r\n\r\n",1)
            if b" 101 " in h.split(b"\r\n")[0]:
                while len(r)<19: r+=s.recv(4096)
        except Exception as e: print(type(e).__name__)
        print(repr(sub),"->",h.split(b"\r\n")[0].decode(),[l.decode() for l in h.split(b"\r\n") if b"protocol" in l.lower()],"frame head",r[:3].hex() if b" 101 " in h[:20] else "-","len",len(r))
finally: p.terminate(); p.wait()
