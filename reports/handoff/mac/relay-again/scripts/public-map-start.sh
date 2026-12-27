#!/bin/zsh
# public-map-start.sh: starts 3 and 4: the public map by https from this Mac (a server of maps.py's kind), the public relays themselves; the build for tests, which trusts this Mac's test root for the map
E=MAC3/e15; D=$E/pubmap; [ ! -e $D/used ] || { echo "never twice"; exit 9; }; mkdir -p $D; touch $D/used
python3 - $D <<'PY' & m=$!
import http.server, ssl, sys
d=sys.argv[1]; c="MAC3/e15/"; x=open(c+"public-map.json","rb").read()
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s): s.send_response(200); s.send_header("Content-Length",str(len(x))); s.end_headers(); s.wfile.write(x); print("map asked for",flush=True)
    def log_message(s,*a): pass
t=http.server.ThreadingHTTPServer(("127.0.0.1",0),H); k=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); k.load_cert_chain(c+"ca/s.pem",c+"ca/s.key"); t.socket=k.wrap_socket(t.socket,server_side=True)
open(d+"/murl","w").write(f"https://127.0.0.1:{t.server_port}/derpmap.json"); t.serve_forever()
PY
trap "kill $m" EXIT; for i in $(seq 50); do [ -s $D/murl ] && break; sleep 0.1; done; M=$(cat $D/murl); [[ $M = https://127.0.0.1:* ]] || exit 8
export SSL_CERT_FILE=$E/ca/ca.pem; cp -R $E/vaults/L $E/vaults/F; python3 $E/kept.py F set ${E:h}/tc/tc-mac/region.json $M
$E/choice.sh rnl P3-far-relay-kept F $M; $E/choice.sh rnl P4-again F $M
