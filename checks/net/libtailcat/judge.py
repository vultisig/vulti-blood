"""The app's judge in the place of the system's roots (tailcat_judge.h): judge.py BLOOD.so BLOOD_LIKE_IOS.so RELAY_JSON
BLOOD_LIKE_IOS is built with CFLAGS=-DTC_NO_SYSTEM_ROOTS. A proxy before the relay keeps what the library said to it."""
import ssl

import live
from live import *
from listen import *

JUDGE = C.CFUNCTYPE(C.c_int32, C.POINTER(C.POINTER(C.c_uint8)), C.POINTER(SZ), SZ, C.c_char_p)
relay = json.load(open(sys.argv[3]))
asked = []


def judge(answer, wait=0):
    def f(certificates, lengths, count, host):
        asked.append(([C.string_at(certificates[i], lengths[i]) for i in range(count)], host.decode()))
        time.sleep(wait)
        return answer
    return JUDGE(f)


def attempt(l, seconds, **node):
    """A server at the relay and a client that dials it: the client's answer, and what a close costs then."""
    asked.clear(), said.clear(), lasted.clear()
    r = region(port)
    r["Nodes"][0].update(node)
    s, address = server(l, r)
    ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))
    threading.Thread(target=echoes, args=(l, ln), daemon=True).start()
    c = U64(need(l.handle("client_new", J({"address": address}))))
    began = time.monotonic()
    r = l.handle("client_dial", c, l.token(seconds), 47823, 1)
    good = r[0] == OK and there_and_back(l, r[1], 100_000) is not None
    took = time.monotonic() - began
    began = time.monotonic()
    need(l.close(c)), need(l.close(s))
    return good, r, took, time.monotonic() - began


port = proxy(relay["derp_tls_port"])
mine = ssl.PEM_cert_to_DER_cert(ssl.get_server_certificate(("127.0.0.1", relay["derp_tls_port"])))
os.environ["TS_DEBUG_NEVER_DIRECT_UDP"] = "1"
C.CDLL(None).setenv(b"TS_DEBUG_NEVER_DIRECT_UDP", b"1", 1)
for name, l in (("elsewhere", Lib(sys.argv[1])), ("as on iOS", Lib(sys.argv[2]))):
    ios = name != "elsewhere"
    set_judge = l.l.tc_set_chain_judge
    good, r, took, _ = attempt(l, 3)
    if ios:
        ok(f"{name}, no judge: refused, though the root is a good one", not good and r[0] == TIMEOUT and said == [], r)
    else:
        ok(f"{name}, no judge: by the system's roots, nobody asked", good and asked == [])
    yes = judge(1)
    set_judge(yes)
    good, r, took, _ = attempt(l, 5)
    ok(f"{name}, yes: works", good, r)
    ok(f"{name}, yes: asked once for each connection, with the relay's very certificate, the one with its key, and host", len(asked) == len(said) == 2 and all(a == ([mine, asked[0][0][1]], "127.0.0.1") for a in asked) and b"derpkey" in asked[0][0][1], len(asked))
    for answer in (0, 2, -1, 256 + 0):
        no = judge(answer)
        set_judge(no)
        good, r, took, _ = attempt(l, 1.5)
        ok(f"{name}, answer {answer}: refused, and nothing but the first words went out", not good and r[0] == TIMEOUT and len(said) - 1 <= len(asked) <= len(said) and asked and silent(), f"{len(said)} tries, records {[records(x) for x in said[:2]]}")
    set_judge(yes)
    good, r, took, _ = attempt(l, 1.5, HostName="localhost")
    ok(f"{name}, another host than the certificate's: refused without asking; an alert alone", not good and asked == [] and all(records(x) in ([22], [22, 20, (23, 24)]) for x in said), f"{[records(x) for x in said[:2]]}")
    slow = judge(1, 1.0)
    set_judge(slow)
    good, r, took, _ = attempt(l, 8)
    ok(f"{name}, a yes after 1 s: works", good and took > 1, f"{took:.1f} s")
    set_judge(None)
    good, r, took, _ = attempt(l, 3)
    ok(f"{name}, the judge taken away: as without", good != ios and asked == [])
    if ios:
        # More connections than judges may wait at once: the others are refused, and come in by trying again.
        now, most = [], []

        def count(*_):
            now.append(1)
            most.append(len(now))
            time.sleep(0.5)
            now.pop()
            return 1
        slow = JUDGE(count)
        set_judge(slow)
        ps = [server(l, region(port))[0] for _ in range(20)]
        time.sleep(3)
        ok(f"{name}, 20 at once: never more than 8 judges, and more came in later", max(most) == 8 and len(most) >= 20, f"{max(most)}, {len(most)} asked")
        for x in ps:
            need(l.close(x))
        late = judge(1, 9.5)
        set_judge(late)
        good, r, took, shut = attempt(l, 12)
        ok(f"{name}, a yes after 9.5 s: too late, and nothing went out", not good and silent(), f"{r}, {[records(x) for x in said]}")
        ok(f"{name}, given up after 8 s", 7.9 < max(lasted) < 8.6, f"{max(lasted):.2f} s")
        ok(f"{name}, and closing does not wait for the judge", shut < 1, f"{shut:.2f} s")
print("all as expected" if not live.bad else f"{live.bad} FAILED")
os._exit(live.bad > 0)
