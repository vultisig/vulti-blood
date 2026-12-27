#!/bin/sh
# run.sh EXTENSION NEWFOLDER      EXTENSION: extension/ of vultisig/vulti at 3f6bfc16. Whether a rule of the extension is better off as WebAssembly out of Blood (decision 58).
set -eu
here=$(cd "$(dirname "$0")" && pwd); ext=$(cd "$1" && pwd); mkdir "$2"; out=$(cd "$2" && pwd)
cp -R "$here/sites" "$out/"; echo 'Workspace { members: ["sites"] }' > "$out/workspace.blood"
(cd "$out" && blood build sites --target wasm32-unknown-unknown --emit cdylib --release --opt z -o sites.wasm)
node "$here/compare.mjs" "$ext" "$out/sites.wasm"
# The comparison can fail: a rule that forgets the dot at the end of a host.
sed 's/if h.len() > 0 \&\& h\[h.len() - 1\] == 46 { h\[0..h.len() - 1\] } else { h }/h/' "$here/sites/sites.blood" > "$out/sites/sites.blood"
cmp -s "$here/sites/sites.blood" "$out/sites/sites.blood" && { echo "the fault does not fit"; exit 1; }
(cd "$out" && blood build sites --target wasm32-unknown-unknown --emit cdylib --release --opt z -o broken.wasm)
if node "$here/compare.mjs" "$ext" "$out/broken.wasm" > "$out/broken.txt"; then echo "the broken one was NOT noticed"; exit 1; else echo "the broken one is noticed: $(head -1 "$out/broken.txt")"; fi
