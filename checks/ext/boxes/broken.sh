#!/usr/bin/env bash
# Copies of the rules with one fault each: the differential has to notice every one.
#   broken.sh <workspace with members sjson and boxes> <clone at v26.9> <unchanged extension> <made extension>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); ws=$1; clone=$2; before=$3; made=$4; of="$here/../../../blood/ext/boxes"; all=""; n=0
put() { cp "$of"/*.blood "$ws/boxes/"; }
trap put EXIT
one() { # file, old, new
  put; n=$((n + 1))
  python3 - "$ws/boxes/$1" "$2" "$3" <<'P'
import sys
p, a, b = sys.argv[1:]; s = open(p).read()
if s.count(a) < 1: sys.exit(f"broken: not there: {a}")
open(p, "w").write(s.replace(a, b, 1))
P
  (cd "$ws" && blood build boxes --target wasm32-unknown-unknown --emit cdylib --release --opt z --lto full -o "broken-$n.wasm" >/dev/null)
  echo "broken-$n: $1: $2 -> $3"; all="$all,$ws/broken-$n.wasm"
}
one boxes.blood 'passcode|verif|backup.?code' 'passcode|verif'
one boxes.blood 'b.most >= 4 && b.most <= 10' 'b.most >= 4 && b.most <= 9'
one boxes.blood 't.boxes[i].fills != "new-password" { o.password' 't.boxes[i].fills != "" { o.password'
one boxes.blood 'if t.boxes[i].before.contains(o.password.to_u64()) { o.user = i.to_i64() }' 'if t.boxes[i].before.contains(o.password.to_u64()) { o.user = i.to_i64(); break }'
one boxes.blood 'ones.len() == a.code' 'ones.len() >= a.code'
one boxes.blood 'for _ in 0..6 {' 'for _ in 0..1 {'
one boxes.blood 'if secrets >= 2' 'if secrets >= 3'
one boxes.blood 'names.in(no_address(boxes.pattern.units(label(x))))' 'names.in(boxes.pattern.units(label(x)))'
one boxes.blood 'b.is != "password" || p == .Cvv { out.push((i, p)) } }
    }
    let number' 'b.is != "password" { out.push((i, p)) } }
    }
    let number'
one boxes.blood '.len > 80' '.len > 40'
one boxes.blood 'month != .Some(i) && years' 'years'
one boxes.blood 'std.num.min(from + 2' 'std.num.min(from + 1'
one boxes.blood 'if at > 0 && rest' 'if at > 1 && rest'
one boxes.blood 'for _ in 0..3 {' 'for _ in 0..1 {'
one boxes.blood 'b.fills == "username" && (a.mail || b.is != "email")' 'b.fills == "username"'
one table.blood 't.nodes[at.to_u64()].out; while' 't.nodes[at.to_u64()].up; while'
one pattern.blood "e == 'b'" "e == 'B'"
node "$here/diff.mjs" "$clone" "$before" "$made" --no-sites --forms 3000 --broken "$all"
