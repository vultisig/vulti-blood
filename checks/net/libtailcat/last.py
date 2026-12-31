"""Last words: last.py GO.so BLOOD.so RELAY_JSON COUNT PAUSE_MS BUSY [PAIR ...]   (./live.sh ... last COUNT PAUSE_MS BUSY)
A client dials, writes 100 bytes, ends its connection and at once itself, as an app that is done. The server accepts PAUSE_MS after it could have, as a program that has to
wait for its turn; BUSY processes take the processor. For each pairing, how many of COUNT the server got: nothing came, or no connection. LAST=talk: they
talk before that, ten times there and back within a second, and the last word comes right after an answer. Pairs: go-blood is Go's client, our server."""
import subprocess

import live
from live import *

libs = {"go": Lib(sys.argv[1]), "blood": Lib(sys.argv[2])}
relay = json.load(open(sys.argv[3]))
TALK = os.environ.get("LAST") == "talk"
count, pause, busy = int(sys.argv[4]), int(sys.argv[5]) / 1000, int(sys.argv[6])
load = [subprocess.Popen([sys.executable, "-c", "while True: pass"]) for _ in range(busy)]
for pair in sys.argv[7:] or ["go-go", "go-blood", "blood-go", "blood-blood"]:
    cl, sl = (libs[x] for x in pair.split("-"))
    s, address = server(sl, relay["derp_tls_port"])
    ln = U64(need(sl.handle("server_listen", s, NONE, 47824, 1)))
    got, calls, cut = set(), 0, 0

    def one(h):
        global cut
        for _ in range(10 if TALK else 0):
            sl.write_all(h, NONE, sl.read_all(h, NONE, 100)[1])
        st, b, _ = sl.read_all(h, NONE, 100)
        if len(b) == 100:
            got.add(int(b[:10]))
        else:
            cut += 1
        sl.close(h)

    def serve():
        global calls
        while True:
            time.sleep(pause)
            st, h = sl.handle("listener_accept", ln, NONE)
            if st != OK:
                return
            calls += 1
            threading.Thread(target=one, args=(h,), daemon=True).start()

    threading.Thread(target=serve, daemon=True).start()
    ways = [0, 0]
    todo, lock, failed = list(range(count)), threading.Lock(), 0

    def client():
        global failed
        while True:
            with lock:
                if not todo:
                    return
                k = todo.pop()
            c = U64(need(cl.handle("client_new", J({"address": address}))))
            r = cl.handle("client_dial", c, cl.token(20), 47824, 1)
            if r[0] == OK:
                for _ in range(10 if TALK else 0):
                    time.sleep(0.1)
                    cl.write_all(r[1], NONE, b"y" * 100), cl.read_all(r[1], NONE, 100)
                    if not _ % 4:
                        way = json.loads(cl.text("client_disco_ping", c, cl.token(2))[1] or "{}").get("endpoint")
                ways[bool(TALK and way)] += 1
                cl.write_all(r[1], NONE, b"%010d" % k + b"x" * 90)
                cl.plain("conn_close_write", U64(r[1]), NONE)
                cl.close(r[1])
            else:
                failed += 1
            cl.close(c)

    ts = [threading.Thread(target=client) for _ in range(6)]
    [t.start() for t in ts], [t.join() for t in ts]
    time.sleep(3 + pause * 10)
    print(f"{pair:12} {count - failed - len(got):4} of {count - failed} last words lost; {calls} connections taken, {cut} of them ended before the word; {failed} not dialled; {ways[1]} direct", flush=True)
    sl.close(s)
for p in load:
    p.kill()
os._exit(0)
