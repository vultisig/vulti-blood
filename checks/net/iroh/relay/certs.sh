#!/bin/sh
# certs.sh DIR: test certificates for relays on this machine, made anew: ca.pem, and signed by it good (localhost, two.localhost, three.localhost, 127.0.0.1), other
# (another name) and old (over since 2021); self is good's name signed by a CA that nobody has. No key here is used anywhere else.
set -eu
cd "$1"
key() { openssl ecparam -name prime256v1 -genkey -noout 2> /dev/null | openssl pkcs8 -topk8 -nocrypt -out "$1.key"; }
ca() { key "$1"; openssl req -x509 -new -key "$1.key" -sha256 -days 30 -subj "/CN=test $1" -out "$1.pem" -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,keyCertSign,cRLSign; }
ca ca; ca stranger
leaf() { # name CA SAN from to
    key "$1"; openssl req -new -key "$1.key" -subj "/CN=$1" -out "$1.csr"
    printf 'subjectAltName=%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\nauthorityKeyIdentifier=keyid\nsubjectKeyIdentifier=hash\n' "$3" > "$1.ext"
    mkdir -p "db$1"; : > "db$1/index"; echo 1234567890 > "db$1/serial"
    printf '[ca]\ndefault_ca=c\n[c]\ndatabase=db%s/index\nserial=db%s/serial\nnew_certs_dir=db%s\ndefault_md=sha256\npolicy=p\n[p]\ncommonName=supplied\n' "$1" "$1" "$1" > "$1.cnf"
    openssl ca -batch -notext -config "$1.cnf" -cert "$2.pem" -keyfile "$2.key" -in "$1.csr" -out "$1.pem" -extfile "$1.ext" -startdate "$4" -enddate "$5" 2> /dev/null
}
from=$(date -u -d yesterday +%Y%m%d%H%M%SZ) to=$(date -u -d '+30 days' +%Y%m%d%H%M%SZ)
leaf good ca DNS:localhost,DNS:two.localhost,DNS:three.localhost,IP:127.0.0.1 "$from" "$to"
leaf other ca DNS:relay.invalid "$from" "$to"
leaf old ca DNS:localhost,IP:127.0.0.1 20200101000000Z 20210101000000Z
leaf self stranger DNS:localhost,IP:127.0.0.1 "$from" "$to"
