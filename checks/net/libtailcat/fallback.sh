#!/bin/sh
# The built-in roots count where the system's do not: a scratch copy that has the test relay's root in the place of ISRG Root X1 joins it with no
# roots from the system, and with another. fallback.sh FOLDER_OF_TAILCAT_H PEER SCRATCH    root, Linux; about 30 s
set -eu
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then (cd "$here" && VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$here/fallback.sh" "$@"); exit; fi
h=$(cd "$1" && pwd); peer=$2; rm -rf "$3"; mkdir -p "$3"; d=$(cd "$3" && pwd); umask 077; cd "$d"; mkfifo fifo
"$peer" serve -file real.json <fifo >real.txt 2>&1 & exec 3>fifo
while [ ! -s real.json ]; do sleep 0.1; done
top=$here/../../..; mkdir -p t/blood t/checks; cp -r "$top/blood/net" "$top/blood/xchacha" "$top/blood/mlkem" t/blood/; cp -r "$top/checks/net" t/checks/
python3 -I - <<'P'
import json, re
pem = json.load(open("real.json"))["derp_tls_cert"]
open("other.pem", "w").write("")
f = "t/blood/net/libtailcat/letsencrypt.blood"
s = open(f).read()
new, n = re.subn(r'\("[A-Za-z0-9+/=]{1000,}"', '("' + "".join(pem.split("-----")[2].split()) + '"', s, count=1)
assert n == 1
open(f, "w").write(new)
P
BLOOD_OFFLINE=1 t/checks/net/libtailcat/build.sh "$h" "$d/out" >build.txt 2>&1 || { cat build.txt; exit 1; }
cc -shared -o lib.so -Wl,--whole-archive out/libtailcat.a -Wl,--no-whole-archive -pthread -lm
openssl req -x509 -newkey rsa:2048 -nodes -keyout /dev/null -days 9 -subj /CN=other -out another.pem 2>/dev/null
r=0
for roots in other.pem another.pem /nonexistent; do SSL_CERT_FILE=$roots SSL_CERT_DIR=/nonexistent python3 - "$here" "$roots" <<'P' || r=1
import os, sys
sys.path.insert(0, sys.argv[1]); sys.argv[1:] = []
import live
from live import *
l = Lib("./lib.so")
C.CDLL(None).setenv(b"TS_DEBUG_NEVER_DIRECT_UDP", b"1", 1)
s, address = server(l, json.load(open("real.json"))["derp_tls_port"])
c = U64(need(l.handle("client_new", J({"address": address}))))
p = l.number("client_ping", c, l.token(5))
ok(f"the system's roots from {os.environ['SSL_CERT_FILE']}: the built-in one does", p[0] == OK and "relay_error" not in l.text("info", s, NONE)[1], p)
os._exit(live.bad > 0)
P
done
exec 3>&-; exit $r
