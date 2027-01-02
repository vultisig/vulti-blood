#!/bin/sh
# build.sh driver FOLDER TAR     the same app of the checkout in FOLDER as a test build with the tests' driver, packaged as the other (no crash text, where its app.sh knows of it)
# build.sh compiler|app     what scripts/test-now/mac-release.sh does in its dry run ("Vulti Upgrade Test", org.vulti.blood.upgrade), up to the signature: that wants a
# certificate and two profiles of Apple's, and a runner has none.
set -eu
export W=$HOME/w; mkdir -p "$W"; [ "$1" = driver ] && cd "$2" || cd prog
if [ "$1" != compiler ] && [ ! -f "$W/blood/of" ]; then tar xf "$HOME/blood.tar" -C "$W"; fi
if [ "$1" = driver ]; then exec /bin/sh -c 'set -eu; TOOLS_ONLY=yes; . scripts/test-now/tools.sh; export VB_KIND=test VB_PACKAGED=yes; t=$W/d-$2
sh mac/ui-shell/app.sh --driver "$t" > "$t.log" 2>&1 || echo "app.sh ended with $?"; grep -v "^blood" "$t.log" | tail -12 | cut -c1-300; [ -x "$t/vulti-ui-driver" ] || { tail -40 "$t.log"; exit 1; }
tar cf "$HOME/$2.tar" -C "$t" vulti-ui-driver' scripts/test-now/mac-start.sh "$1" "$3"; fi
export VB_TRIAL=upgrade VB_DRY_RUN=yes VULTI_TEAM=243DQ8379V
# tools.sh finds the checkout by $0.
exec /bin/sh -c 'set -eu; TOOLS_ONLY=yes; . scripts/test-now/tools.sh
if [ "$1" = compiler ]; then shasum -a 256 "$W/blood/fork/blood"; rm -rf "$W/blood/cache"; tar cf "$HOME/blood.tar" -C "$W" blood/of blood/fork blood/seed/blood; ls -l "$HOME/blood.tar"; exit; fi
export VULTI_SRC="$VULTI"; s=$(date +%s)
sh release/build.sh mac "$W/built" || { for l in "$W"/built/work/*.log; do echo "== $l"; tail -15 "$l"; done; exit 1; }
echo "the package took $(($(date +%s) - s)) s"; cat "$W/built/BUILT-WITH"
rm -rf "$W/built/work"; tar cf "$HOME/built.tar" -C "$W" built; ls -l "$HOME/built.tar"' scripts/test-now/mac-start.sh "$1"
