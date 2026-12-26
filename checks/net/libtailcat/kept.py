"""The roots are kept, but not against a refusal, nor for longer than they may: kept.py BLOOD.so RELAY_JSON [SHORT]
SSL_CERT_FILE is written over here. SHORT: a build with ROOTS_MS = 1_000."""
import subprocess

import live
from live import *

l, relay = Lib(sys.argv[1]), json.load(open(sys.argv[2]))
port, file = relay["derp_tls_port"], os.environ["SSL_CERT_FILE"]
C.CDLL(None).setenv(b"TS_DEBUG_NEVER_DIRECT_UDP", b"1", 1)
good = relay["derp_tls_cert"]
other = subprocess.run("openssl req -x509 -newkey rsa:2048 -nodes -keyout /dev/null -days 9 -subj /CN=other", shell=True, capture_output=True, text=True).stdout


def root(pem):
    open(file + ".new", "w").write(pem)
    os.rename(file + ".new", file)


def meets(seconds):
    s, address = server(l, port)
    c = U64(need(l.handle("client_new", J({"address": address}))))
    r = l.number("client_ping", c, l.token(seconds))[0] == OK
    l.close(c), l.close(s)
    return r


root(other)
ok("another root: refused", not meets(1.5))
root(good)
ok("the right one put there: taken, as a refusal has them read again", meets(5))
root(other)
if len(sys.argv) > 3:
    time.sleep(1.2)
    ok("taken away, and the time over: refused", not meets(2))
else:
    ok("taken away: still counts, for five minutes at most", meets(3))
print("all as expected" if not live.bad else "FAILED")
os._exit(live.bad > 0)
