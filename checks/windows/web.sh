#!/bin/bash
# web.sh PROGRAMS      in Git Bash on a real Windows, as an administrator: a page of the web (`vp_web` of c/pictures.c), asked of a server on this machine alone,
# whose certificate the machine is told to trust and then not: for a machine that is thrown away. No other server is spoken to.
set -u; export MSYS2_ARG_CONV_EXCL='*'; here=$(cd "$(dirname "$0")" && pwd) p=$(cd "$1" && pwd) t=$(mktemp -d); w=$(cygpath -m "$t"); L=https://localhost
# Git Bash argument conversion is disabled above. Native Python needs a
# Windows path for the script too, including when the runner uses D:.
server=$(cygpath -m "$here/web.py") || exit 1
is() { if [ "$3" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${3:0:300}\", not \"$2\""; fi | tee -a "$t/lines"; }
ask() { "$p/keys-port.exe" pictures "$@" 2> /dev/null | tr -d '\r'; }; web() { ask web "$1" "${2:-}" "${3:-1000}"; }
make() { openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=localhost" -addext "subjectAltName=DNS:$2" -addext "basicConstraints=critical,CA:TRUE" -keyout "$w/$1.key" -out "$w/$1.crt" 2> /dev/null; cat "$t/$1.key" "$t/$1.crt" > "$t/$1.pem"; }
make good localhost; make other localhost; make name elsewhere.example; for c in good name; do certutil -addstore -f Root "$(cygpath -w "$t/$c.crt")" > /dev/null || echo "not trusted: $c"; done
python "$server" "$w/good.pem" 9443 & a=$!; python "$server" "$w/other.pem" 9444 & b=$!; python "$server" "$w/good.pem" 9445 plain & c=$!; python "$server" "$w/name.pem" 9446 & d=$!
cleanup() {
    kill "$a" "$b" "$c" "$d" 2>/dev/null || true
    for c in good name; do certutil -delstore Root "$(openssl x509 -in "$w/$c.crt" -noout -serial | cut -d= -f2)" > /dev/null; done
}
trap cleanup EXIT
# The log is created before bind. Only count a server once it can answer.
for ((i=0; i<150; i++)); do
    [[ -f "$t/good.pem.9443.log.ready" && -f "$t/other.pem.9444.log.ready" &&
       -f "$t/good.pem.9445.log.ready" && -f "$t/name.pem.9446.log.ready" ]] && break
    sleep .1
done
if ((i == 150)); then
    echo "FAIL Windows web fixtures did not start" >&2
    exit 1
fi
for n in 1 2 3 4 5 6; do s=$SECONDS; got=$("$p/keys-port.exe" pictures web $L:9443/ok '' 1000 2>&1 | tr -d '\r' | paste -sd' '); echo "the first page, try $n: $got, $((SECONDS - s)) s"; case $got in *hello*) break;; esac; sleep 1; done
case $got in *hello*) ;; *) curl -sk --max-time 5 $L:9443/ok; echo " (curl: $?)"; exit 1;; esac; : > "$t/good.pem.9443.log"
is "a page" hello "$(web $L:9443/ok)"
is "asked with nothing of the person's: no name of a program, no cookie, no language" "/ok pragma=no-cache" "$(tr -d '\r' < "$t/good.pem.9443.log" | sed 's/cache-control=no-cache; //; s/; accept=[^;]*//; s/accept=[^;]*; //')"
web $L:9443/ok 'application/json' > /dev/null; is "with the kind that is wanted" 1 "$(tail -1 "$t/good.pem.9443.log" | grep -c 'accept=application/json')"
is "a cookie that came is not sent back" 0 "$(grep -c cookie "$t/good.pem.9443.log")"
is "the longest that is allowed, and one byte more" "1000 bytes failed" "$(ask web $L:9443/just '' 1000 web $L:9443/long '' 1000 | paste -sd' ')"
is "one that does not say how long it is" "unsaid failed" "$(ask web $L:9443/unsaid '' 1000 web $L:9443/long-unsaid '' 1000 | paste -sd' ')"
is "one that is cut short, is not there, or wants a password" "failed failed failed" "$(ask web $L:9443/cut '' 1000 web $L:9443/gone '' 1000 web $L:9443/password '' 1000 | paste -sd' ')"
is "another address that is https is followed" hello "$(web $L:9443/moved)"
is "one that is not is not, nor a circle" "failed failed" "$(ask web $L:9443/down '' 1000 web $L:9443/round '' 1000 | paste -sd' ')"
is "and the plain server was not asked" "" "$(cat "$t/good.pem.9445.log" 2> /dev/null)"
is "a query goes, what is after # does not" "hello 1" "$(web "$L:9443/ok?a=1&b=2#part") $(grep -c '^/ok?a=1&b=2 ' "$t/good.pem.9443.log")"
is "a certificate that nobody trusts, and one of another name" "failed failed" "$(ask web $L:9444/ok '' 1000 web $L:9446/ok '' 1000 | paste -sd' ')"
is "no such server, plain http, a name in the address" "failed failed failed" "$(ask web $L:9999/ok '' 1000 web http://localhost:9445/ok '' 1000 web https://a:b@localhost:9443/ok '' 1000 | paste -sd' ')"
s=$SECONDS; r=$(web $L:9443/still); s=$((SECONDS - s)); is "a server that says nothing is left after a quarter of a minute" "failed yes" "$r $([ $s -ge 10 ] && [ $s -le 25 ] && echo yes || echo "$s seconds")"
is "a prefix of a hash that is none is not asked for" "failed failed failed" "$(ask range 5BAA6X range 5BAA range 'zzzzz' | paste -sd' ')"
is "a quit waits for no server" "at once" "$(ask quit $L:9443/still)"
good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ] && [ "$good" = 16 ]
