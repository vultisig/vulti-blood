#!/bin/sh
# make.sh <folder>: the app's core with the library, no toolkit
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=${VB_ROOT:-$(cd "$here/../../.." && pwd)}; to=$1
rm -rf $to; mkdir -p $to/ports $to/app/mac
modules="genpass totp usage health psl sites item idscan list_model password_import login_page
    shares seal unlock cosign emergency sshroot code_import csv picture_key vault sync actlog behind quick pairing passkey share device"
files="blob/blob blob/cryp xchacha/xchacha vaults/vaults vaults/text vaults/tables vaults/cryp vaults/base32"
git -C $root archive HEAD $(for m in $modules; do echo blood/$m; done; for f in $files; do echo blood/$f.blood; done) | tar -xf - -C $to/ports
find $to/ports \( -name '*_tests.blood' -o -name package.blood -o -name 'seam*.blood' -o -name '*_seam.blood' \) -exec rm {} +
python3 $root/mac/blood-ffi/gather.py $to/ports/blood $to/app --app
cp $root/mac/blood-ffi/*.blood $to/app/mac/
sed -i -e 's/\([^a-z_.]\)item\.text\./\1vault.text./g' $to/app/mac/*.blood
python3 $root/blood/ui_app/direct.py $to/app/mac
python3 $here/make.py $root $to/app
printf 'Package {\n    name: "vulti_app"\n    caps: [.Random, .Clock, .Stdio, .Fs, .Env, .Scheduler]\n    ffi: Ffi { symbols: ["vc_*", "getentropy", "sin", "cos", "pow", "exp", "expf", "cosf", "logf", "powf", "hypotf"] }\n}\n' > $to/app/package.blood
mkdir -p $to/app/tests
echo "namespace vulti_app" > $to/app/vulti_app.blood
