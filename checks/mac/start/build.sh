#!/bin/sh
# build.sh compiler|app     what scripts/test-now/mac-release.sh does in its dry run ("Vulti Upgrade Test", org.vulti.blood.upgrade), up to the signature: that wants a
# certificate and two profiles of Apple's, and a runner has none.
set -eu
export W=$HOME/w; mkdir -p "$W"; cd prog
if [ "$1" = app ] && [ ! -f "$W/blood/of" ]; then tar xf "$HOME/blood.tar" -C "$W"; fi
export VB_TRIAL=upgrade VB_DRY_RUN=yes VULTI_TEAM=243DQ8379V
# tools.sh finds the checkout by $0.
exec /bin/sh -c 'set -eu; TOOLS_ONLY=yes; . scripts/test-now/tools.sh
if [ "$1" = compiler ]; then shasum -a 256 "$W/blood/fork/blood"; rm -rf "$W/blood/cache"; tar cf "$HOME/blood.tar" -C "$W" blood/of blood/fork blood/seed/blood; ls -l "$HOME/blood.tar"; exit; fi
export VULTI_SRC="$VULTI"; s=$(date +%s)
sh release/build.sh mac "$W/built" || { for l in "$W"/built/work/*.log; do echo "== $l"; tail -15 "$l"; done; exit 1; }
echo "the package took $(($(date +%s) - s)) s"; cat "$W/built/BUILT-WITH"
rm -rf "$W/built/work"; tar cf "$HOME/built.tar" -C "$W" built; ls -l "$HOME/built.tar"' scripts/test-now/mac-start.sh "$1"
