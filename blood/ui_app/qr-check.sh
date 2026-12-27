#!/bin/sh
# The app's QR codes against another encoder's, the one npm carries (qrcode-terminal,
# after Kazuhiko Arase): every module, under the mask that one chose.
#   qr-check.sh <vulti-ui>
set -eu
lib=$(ls -d "$(npm root -g)"/npm/node_modules/qrcode-terminal/vendor/QRCode | head -1)
f=$(mktemp); trap 'rm -f "$f"' EXIT
node -e '
const QR = require(process.argv[1]), L = require(process.argv[1] + "/QRErrorCorrectLevel")
// Every level is read; Q, the one the app draws, is made again the same.
for (const level of [L.Q, L.M, L.L, L.H]) for (let k = 1; k < (level == L.H ? 1200 : 1400); k = k < 60 ? k + 1 : Math.floor(k * 1.09)) {
  let t = ""; for (let i = 0; i < k; i++) t += String.fromCharCode(33 + (i * 31 + k * 7) % 90)
  const q = new QR(-1, level); q.addData(t); q.make()
  const n = q.getModuleCount(); let s = ""
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) s += q.isDark(y, x) ? "1" : "0"
  console.log(n + " " + s + " " + t)
}' "$lib" > "$f"
awk '{ print $1 }' "$f" | sort -n | uniq | tr '\n' ' '; echo "modules a side"
"$1" qr "$f"
