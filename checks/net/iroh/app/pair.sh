#!/bin/sh
# pair.sh IROH_RELAY COMMAND ...: runs the command, a program of ours or the released app, where iroh's four public relays are one real iroh-relay on
# this machine: in a network of loopback alone, with their names in /etc/hosts and a root of this run's own among the system's. So the app is the
# one that people get, with nothing in it for a test. Needs root. Two devices of ours, by iroh alone:
#   VULTI_NET=i pair.sh IROH_RELAY blood/ui_app/pair.sh VULTI_UI FOLDER_OF_WALK NEW_FOLDER
set -eu
here=$(cd "$(dirname "$0")" && pwd); relay=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
if [ "${INSIDE:-}" != 1 ]; then shift; INSIDE=1 exec unshare -m "$here/../../tailcat-peer/loopback.sh" "$here/$(basename "$0")" "$relay" "$@"; fi
shift; t=$(mktemp -d); trap 'kill $r 2> /dev/null; umount /etc/hosts /etc/ssl/certs/ca-certificates.crt 2> /dev/null; rm -rf "$t"' EXIT; r=
mount --make-rprivate /
names="use1-1.relay.n0.iroh.link usw1-1.relay.n0.iroh.link euc1-1.relay.n0.iroh.link aps1-1.relay.n0.iroh.link"
echo "127.0.0.1 localhost" > "$t/hosts"; san= urls=
for n in $names; do echo "127.0.0.1 $n $n." >> "$t/hosts"; san="$san,DNS:$n"; urls="$urls\"https://$n./\", "; done
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -subj "/CN=a root of this test" -addext basicConstraints=critical,CA:TRUE -keyout "$t/ca.key" -out "$t/ca.pem" 2> /dev/null
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=relay" -keyout "$t/key.pem" -out "$t/csr" 2> /dev/null
printf 'subjectAltName=%s\nextendedKeyUsage=serverAuth\n' "${san#,}" > "$t/ext"
openssl x509 -req -in "$t/csr" -CA "$t/ca.pem" -CAkey "$t/ca.key" -CAcreateserial -days 2 -extfile "$t/ext" -out "$t/cert.pem" 2> /dev/null
cat /etc/ssl/certs/ca-certificates.crt "$t/ca.pem" > "$t/roots"
mount --bind "$t/hosts" /etc/hosts; mount --bind "$t/roots" /etc/ssl/certs/ca-certificates.crt
unset SSL_CERT_FILE SSL_CERT_DIR HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy
printf 'enable_relay = true\nhttp_bind_addr = "127.0.0.1:80"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = [%s]\n[tls]\nhttps_bind_addr = "127.0.0.1:443"\nhostname = "relay"\ncert_mode = "Manual"\nmanual_cert_path = "%s"\nmanual_key_path = "%s"\nprod_tls = false\n' "${urls%, }" "$t/cert.pem" "$t/key.pem" > "$t/relay.toml"
"$relay" --config-path "$t/relay.toml" > "${RELAY_LOG:-/dev/null}" 2>&1 & r=$!
sleep 0.5; kill -0 $r || { echo "the relay did not start"; exit 1; }
"$@"
