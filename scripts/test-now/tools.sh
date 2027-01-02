# Sourced by mac.sh, iphone.sh and mac-release.sh (TOOLS_ONLY=yes: the compiler, the toolkit's clone and vulti's, and no names): a Mac's tools for a TEST build under the installed app's own names, in $W (default ~/vulti-test-now).
# What is there already stays, so a second run is short. The first takes the compiler from source: about 10 minutes, 8 GB of memory, 10 GB of disk.
#   W           the folder                         BLOOD_SRC   a clone of vultisig/blood, if one is there (else it is cloned)
#   VULTI       a clone of vultisig/vulti (else it is cloned): only read, at v26.9
root=$(cd "$(dirname "$0")/../.." && pwd); W=${W:-$HOME/vulti-test-now}; mkdir -p "$W"; W=$(cd "$W" && pwd)
die() { echo "test-now: $*" >&2; exit 1; }
[ "$(uname -sm)" = "Darwin arm64" ] || die "for a Mac with Apple silicon"
[ -z "$(git -C "$root" status --porcelain)" ] || die "the checkout has changes: a clean one, please"
for t in xcrun xcodebuild python3 git curl; do command -v $t > /dev/null || die "$t is not on the PATH"; done
pin() { sed -n "s/^$1=//p" "$root/release/pins"; }
team=243DQ8379V
# The seed is upstream's own 0.0.27 for a Mac, by its SHA-256; the compiler, its std and the toolkit are the commits of release/pins.
if [ ! -x "$W/blood/seed/blood" ]; then
    mkdir -p "$W/blood/seed"; f=$W/blood/seed.tgz
    # One that stands still for half a minute is begun again where it stopped; the SHA-256 below says whether it is whole.
    for n in 1 2 3 4 5 6; do curl -fL -C - --connect-timeout 20 --speed-limit 1000 --speed-time 30 -o "$f" https://github.com/anomalyco/blood/releases/download/v0.0.27/blood-0.0.27-macos-arm64.tar.gz && break; echo "test-now: the download stopped ($n of 6)" >&2; sleep 3; done
    echo "cc95dee3f8a31e936fe7514a99278d6b0498cbb72079a117b37cb08515e1ce2a  $W/blood/seed.tgz" | shasum -a 256 -c - || { rm -f "$f"; die "the seed did not come whole, or is not the one that was meant: it is taken away, run this again"; }
    tar xzf "$W/blood/seed.tgz" -C "$W/blood/seed"
fi
export BLOOD_SRC=${BLOOD_SRC:-$W/blood/git}
[ -d "$BLOOD_SRC" ] || git clone -q https://github.com/vultisig/blood "$BLOOD_SRC"
for c in "$(pin BLOOD_COMPILER)" "$(pin BLOOD_UI)"; do git -C "$BLOOD_SRC" cat-file -e "$c^{commit}" 2> /dev/null || git -C "$BLOOD_SRC" fetch -q origin "$c"; done
unset BLOOD_STD_STORE BLOOD_DB BLOOD_CPU BLOOD_LTO BLOOD_CC BLOOD_RELEASE_CC BLOOD_LIBLLVM; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
if [ "$(cat "$W/blood/of" 2> /dev/null)" != "$(pin BLOOD_COMPILER)" ]; then
    rm -rf "$W/blood/fork" "$W/blood/cache"; mkdir -p "$W/blood/fork"
    [ ! -d "$W/blood/src" ] || git -C "$BLOOD_SRC" worktree remove --force "$W/blood/src" 2> /dev/null || rm -rf "$W/blood/src"
    git -C "$BLOOD_SRC" worktree prune; git -C "$BLOOD_SRC" worktree add -q --detach "$W/blood/src" "$(pin BLOOD_COMPILER)"
    echo "test-now: the compiler, once; it says nothing for some minutes"
    (cd "$W/blood/src" && BLOOD_CACHE_DIR="$W/blood/cache/seed" "$W/blood/seed/blood" build --release blood.drive.main -o "$W/blood/fork/blood" \
        && BLOOD_CACHE_DIR="$W/blood/cache/fork" "$W/blood/fork/blood" build --std-store "$W/blood/fork/std") || die "the compiler was not built"
    rm -rf "$W/blood/cache/seed"; pin BLOOD_COMPILER > "$W/blood/of"
fi
export PATH="$W/blood/fork:$PATH" BLOOD_STD_STORE="$W/blood/fork/std" BLOOD_CACHE_DIR="$W/blood/cache/app"
blood --version
export VULTI=${VULTI:-$W/vulti}; [ -d "$VULTI" ] || git clone -q https://github.com/vultisig/vulti "$VULTI"
export VB_PACKAGED=yes      # no crash text in what is installed (release/lib.sh, decision 116)
[ "${TOOLS_ONLY:-}" != yes ] || return 0
# The words, and the extensions' reasons for Face ID, are read out of the commit, so that a checkout which something else has changed does no harm.
rm -rf "$W/words"; mkdir "$W/words"; git -C "$VULTI" archive v26.9 i18n/words apple | tar -xf - -C "$W/words"; export VULTI="$W/words" VULTI_WORDS="$W/words/i18n/words"
# The names of the app that is installed (org.vulti.blood): this is a test build all the same. UPGRADE_TEST=yes: those of the rehearsal of the update from the
# released app (decision 102), "Vulti Upgrade Test", org.vulti.blood.upgrade: no installed app's.
export VB_KIND=test; unset VB_TRIAL VB_DRY_RUN VB_OVER_INSTALLED VB_RELEASE REPLACES_RELEASED VB_APP_PATCHES
case ${UPGRADE_TEST:-} in
    yes) export VB_TRIAL=upgrade ;;
    release) die "UPGRADE_TEST=release is scripts/test-now/mac-release.sh" ;;
    '') export VB_OVER_INSTALLED=yes ;;
    *) die "UPGRADE_TEST is $UPGRADE_TEST: yes, or not set" ;;
esac
say() { python3 "$root/release/names.py" --say "$1"; }
NAME=$(say NAME) ID=$(say ID)
. "$root/release/version"; out=$W/$(git -C "$root" rev-parse --short=9 HEAD)-$(date +%H%M%S); mkdir "$out"
