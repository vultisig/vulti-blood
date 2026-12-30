#!/bin/bash
# Lines of Vulti's Rust, by migration tier, and of each ported module's
# Blood beside the Rust it ports. Markdown on stdout.
#
#   scripts/loc.sh > reports/loc.md
#   VULTI_REPO=/path/to/vulti scripts/loc.sh     (default: a clone named vulti beside this checkout)
#
# Reads the pinned commits straight from the Vulti clone's object store
# (git show), so the clone's working tree and branch do not matter and
# nothing in it is touched.
#
# Pins: each ported module is set beside the Rust at ITS OWN pin (the rev of
# harness-<module>/Cargo.toml, harness/ for usage, or the PIN of its
# tests/reference.rs where it copies the Rust instead), since hardening
# changed the Rust. The tier table is all at harness/'s pin.
#
# Rust code and tests: a file's lines before its first `#[cfg(test)] mod x {`
# are code and the rest are in-file tests. A `#[cfg(test)] mod x;` is a
# declaration and splits nothing. `tests.rs` and `*_tests.rs` are all tests.
#
# Blood: the `.blood` files under blood/<module>/. The package manifest, the
# compiler's own `.blood/` store and other dot files are not counted. Each
# file's lines are split:
#   glue    files named `seam*.blood` and anything under `tools/`: the C
#           exports and what serves only them
#   tests   `*_tests.blood`, and `test "..." { }` blocks in other files
# and the rest of a file is one of (see `kind_of` below):
#   data    generated tables: word lists, common passwords, Unicode casing.
#           Not code on either side (the Rust keeps its lists in .txt files,
#           which are not counted).
#   copied  a copy, whole or in part, of what another package owns and
#           counts.
#   extract a port of part of a Rust file the module is not compared with
#           (vault.rs's types, quick.rs, activity.rs, lib.rs), counted in the
#           one package that owns it.
#   code    the module itself, and the helpers it had to bring (what Rust
#           takes from std or serde). Only this is set beside the Rust.
#
# A new data or copied file must be added to `kind_of`: the script cannot
# tell one by itself.
set -eu

here="$(cd "$(dirname "$0")/.." && pwd)"
repo="${VULTI_REPO:-$here/../vulti}"
git -C "$repo" rev-parse --git-dir >/dev/null 2>&1 || {
  echo "loc.sh: no clone of Vulti at $repo: git clone https://github.com/vultisig/vulti \"$repo\", or set VULTI_REPO" >&2; exit 1; }
core=crates/vulti-core/src

# The commit one module's Rust is read at.
pin_of() {
  d="$here/harness-$1"
  [ "$1" = usage ] && d="$here/harness"
  r="$(sed -E -n 's/^vulti-(core|ffi) *=.*rev *= *"([0-9a-f]{40})".*/\2/p' "$d/Cargo.toml" 2>/dev/null | head -1)"
  [ -n "$r" ] || r="$(sed -E -n 's/.*const PIN.*"([0-9a-f]{40})".*/\1/p' "$d/tests/reference.rs" 2>/dev/null | head -1)"
  echo "$r"
}
need_commit() {
  [ -n "$1" ] || { echo "loc.sh: no pinned rev for $2" >&2; exit 1; }
  git -C "$repo" cat-file -e "$1^{commit}" 2>/dev/null ||
    { echo "loc.sh: $1 is not a commit in $repo" >&2; exit 1; }
}
rev="$(pin_of usage)"
need_commit "$rev" usage

# The Rust files each Blood package ports. Nothing for a package whose
# original is not Rust.
rust_files() {
  case "$1" in
    behind) echo crates/vulti-ffi/src/behind.rs ;;
    picture) for f in conv fft image par; do echo "$core/picture/hidden/$f.rs"; done ;;
    picture_gallery) echo "$core/picture/hidden/gallery.rs $core/picture/hidden/attack.rs" ;;
    picture_key) for f in embed read mod; do echo "$core/picture/hidden/$f.rs"; done ;;
    list_model|password_import|sjson) ;;
    # Not ports of a Rust file: drawn with the platform's own views.
    apple_glass) ;;
    *) echo "$core/$1.rs" ;;
  esac
}

# What a Blood file's code counts as: "data", "copied <owner>", "extract
# <of>" or "code". The path is under blood/.
kind_of() {
  case "$1" in
    sjson/sjson.blood) echo code ;;
    */sjson.blood) echo "copied sjson" ;;
    genpass/bip39_english.blood|health/words.blood|health/common.blood) echo data ;;
    idscan/casing.blood|item/casing.blood|list_model/tables.blood) echo data ;;
    code_import/casing.blood) echo "copied idscan" ;;
    code_import/totp.blood) echo "copied totp" ;;
    code_import/error.blood) echo "copied totp" ;;
    code_import/vault.blood) echo "copied merge" ;;
    csv/entry.blood|csv/quick.blood) echo "copied merge" ;;
    csv/login_page.blood) echo "copied login_page" ;;
    health/genpass.blood) echo "copied genpass" ;;
    health/usage.blood) echo "copied usage" ;;
    health/vault.blood) echo "copied merge" ;;
    idscan/item.blood) echo "copied item" ;;
    login_page/quick_host.blood) echo "copied merge" ;;
    login_page/health_url.blood) echo "copied health" ;;
    picture_gallery/base/*|picture_key/base/*) echo "copied picture" ;;
    picture_key/gallery/*) echo "copied picture_gallery" ;;
    merge/entry.blood) echo "extract vault.rs" ;;
    merge/quick.blood) echo "extract quick.rs" ;;
    merge/activity.blood) echo "extract activity.rs" ;;
    behind/lib.blood) echo "extract lib.rs" ;;
    picture/rng.blood) echo "extract picture/mod.rs" ;;
    *) echo code ;;
  esac
}

# The tiers (PHASES.md). A module missing here is listed as unassigned, so
# a file added upstream shows up after a pin bump.
tier_of() {
  case "$1" in
    usage|idscan|login_page|item|code_import|merge|csv|error) echo 1 ;;
    picture|picture/*) echo 1b ;;
    health|totp|genpass) echo 2 ;;
    sync|quick|activity|passkey|ssh|backup|vaults|device|share|blob) echo 3 ;;
    vault|emergency|pairing|sharing|frost|cosign|group|seal3|vault3|pq_share|unlock|pq_identity|seal|rng) echo 4 ;;
    lib) echo other ;;
    *) echo unassigned ;;
  esac
}
tier_title() {
  case "$1" in
    1) echo "Tier 1: plain logic, no crypto library" ;;
    1b) echo "Tier 1b: the picture key's signal processing" ;;
    2) echo "Tier 2: needs only hashes or randomness" ;;
    3) echo "Tier 3: storage and protocol built on crypto calls" ;;
    4) echo "Tier 4: the cryptography itself" ;;
    other) echo "Other: the crate root" ;;
    unassigned) echo "Unassigned: not in any tier yet" ;;
  esac
}

# total, code and test lines of one file at a commit ($2, else the pin).
count() {
  git -C "$repo" show "${2:-$rev}:$1" | awk -v name="$1" '
    { n = NR }
    /^[[:space:]]*#\[cfg\(test\)\]/ { pending = NR; next }
    pending && !cutat {
      if ($0 ~ /^[[:space:]]*(pub[[:space:]]+)?mod[[:space:]]+[A-Za-z0-9_]+[[:space:]]*\{/) cutat = pending
      if ($0 !~ /^[[:space:]]*(#\[|\/\/)/) pending = 0
    }
    END {
      code = cutat ? cutat - 1 : n
      if (name ~ /(^|\/)tests\.rs$/ || name ~ /_tests\.rs$/) code = 0
      printf "%d %d %d\n", n, code, n - code
    }'
}

# The Blood source files of blood/<dir>/, one path a line.
blood_files() {
  [ -d "$here/blood/$1" ] || return 0
  find "$here/blood/$1" -type d -name '.*' -prune -o -type f -name '*.blood' \
    ! -name 'package.blood' ! -name 'workspace.blood' ! -name '.*' -print | sort
}

# "code tests glue" lines of one Blood file.
blood_split() {
  case "$1" in
    */tools/*|*/seam*.blood) echo "0 0 $(wc -l < "$1" | tr -d ' ')"; return ;;
    *_tests.blood) echo "0 $(wc -l < "$1" | tr -d ' ') 0"; return ;;
  esac
  awk '
    !intest && /^test[[:space:]]+"/ { intest = 1 }
    { if (intest) t++; else c++ }
    intest && /^}/ { intest = 0 }
    END { printf "%d %d 0\n", c, t }' "$1"
}

# "code extract copied data tests glue" lines of all of blood/<dir>/.
blood_counts() {
  bc=0; be=0; bp=0; bd=0; bt=0; bg=0
  while read -r f; do
    [ -n "$f" ] || continue
    k="$(kind_of "${f#$here/blood/}")"
    set -- $(blood_split "$f")
    case "$k" in
      data) bd=$((bd + $1)) ;;
      copied*) bp=$((bp + $1)) ;;
      extract*) be=$((be + $1)) ;;
      *) bc=$((bc + $1)) ;;
    esac
    bt=$((bt + $2)); bg=$((bg + $3))
  done < <(blood_files "$1")
  echo "$bc $be $bp $bd $bt $bg"
}

# The seam glue of the Rust reference, kept apart from its harness only for
# usage: harness/src/usage.rs and the exports of harness/src/seam_c.rs.
rust_glue() {
  [ "$1" = usage ] || { echo "-"; return; }
  g="$(wc -l < "$here/harness/src/usage.rs")"
  echo $((g + $(awk '/^\/\/\/ The seam called through its C symbols/ { exit } { n++ } END { print n + 0 }' "$here/harness/src/seam_c.rs")))
}

tmp="$(mktemp -d "${TMPDIR:-/tmp}/vb-loc.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

# One row per Rust file: tier, module path, total, code, tests.
src=$core
git -C "$repo" ls-tree -r --name-only "$rev" -- "$src" | while read -r f; do
  m="${f#$src/}"
  case "$m" in
    *.rs) m="${m%.rs}"; set -- $(count "$f"); echo "$(tier_of "$m") $m $1 $2 $3" ;;
    *) echo "data $m $(git -C "$repo" show "$rev:$f" | wc -l | tr -d ' ') 0 0" ;;
  esac
done > "$tmp/rows"

echo "# Lines of code"
echo
echo "Written by \`scripts/loc.sh\`, whose header says how lines are split."
echo

# Ported modules: each beside the Rust it ports, at its own pin.
echo "## Ported modules: Blood beside Rust"
echo
echo "| Module | Rust rev | Rust code | Blood code | Blood / Rust | Extract | Copied | Data | Rust tests | Blood tests | Rust glue | Blood glue |"
echo "|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
tc=0; te=0; tp=0; td=0; alone=""
for d in "$here"/blood/*/; do
  m="$(basename "$d")"
  [ -n "$(blood_files "$m")" ] && [ -f "${d}package.blood" ] || continue
  rc=0; rx=0; at="-"; ratio="n/a"; r=""
  files="$(rust_files "$m")"
  # A package with no pin of its own, or whose `<module>.rs` is not in the Rust at its pin, has no single Rust file beside
  # it (the cryptography, the screens, what ports part of another file): listed with its Blood alone, and named below.
  if [ -n "$files" ]; then
    r="$(pin_of "$m")"
    if [ -n "$r" ]; then need_commit "$r" "$m"; for f in $files; do git -C "$repo" cat-file -e "$r:$f" 2>/dev/null || r=""; done; fi
    [ -n "$r" ] || { files=""; alone="$alone $m"; }
  fi
  if [ -n "$files" ]; then
    at="\`$(echo "$r" | cut -c1-8)\`"
    for f in $files; do
      set -- $(count "$f" "$r")
      rc=$((rc + $2)); rx=$((rx + $3))
    done
  fi
  set -- $(blood_counts "$m")
  [ "$rc" -gt 0 ] && ratio="$(awk -v b="$1" -v r="$rc" 'BEGIN { printf "%.2f", b / r }')"
  [ -n "$files" ] || { rc="-"; rx="-"; }
  tc=$((tc + $1)); te=$((te + $2)); tp=$((tp + $3)); td=$((td + $4))
  echo "| \`$m\` | $at | $rc | $1 | $ratio | $2 | $3 | $4 | $rx | $5 | $(rust_glue "$m") | $6 |"
done
echo "| **Total** | | | **$tc** | | **$te** | **$tp** | **$td** | | | | |"
echo
echo "- Rust code: the files the package ports, at that revision: \`<module>.rs\`; for behind, vulti-ffi's \`behind.rs\`; for picture, \`picture/hidden/{conv,fft,image,par}.rs\`; for picture_gallery, \`gallery.rs\` and \`attack.rs\`; for picture_key, \`embed.rs\`, \`read.rs\` and \`hidden/mod.rs\`."
echo "- list_model and password_import port the apps' Kotlin and Swift, not Rust: no ratio."
[ -z "$alone" ] || echo "- No one Rust file at a pin of their own, so no ratio:$alone."
echo "- Extract: ports of parts of other Rust files, not in the ratio. Copied: counted where its owner is. Data: generated tables."
echo "- Helpers standing in for Rust's std and serde are in Blood code."
echo
echo "| Blood file | Lines | Code | Tests | Glue | Code counts as |"
echo "|---|---:|---:|---:|---:|---|"
for d in "$here"/blood/*/; do
  [ -f "${d}package.blood" ] || continue
  while read -r f; do
    [ -n "$f" ] || continue
    k="$(kind_of "${f#$here/blood/}")"
    set -- $(blood_split "$f")
    [ "$1" -gt 0 ] || k="-"
    echo "| \`${f#$here/}\` | $(($1 + $2 + $3)) | $1 | $2 | $3 | $k |"
  done < <(blood_files "$(basename "$d")")
done
echo

echo "## vulti-core/src by tier"
echo
echo "All at \`$rev\` ($(git -C "$repo" log -1 --format='%cd, %s' --date=short "$rev")), the pin of \`harness/\`."
echo
echo "| Module | Lines | Code | In-file tests |"
echo "|---|---:|---:|---:|"

all_t=0; all_c=0; all_x=0
for tier in 1 1b 2 3 4 other unassigned; do
  grep -q "^$tier " "$tmp/rows" || continue
  echo "| **$(tier_title "$tier")** | | | |"
  st=0; sc=0; sx=0
  while read -r t m total code tests; do
    [ "$t" = "$tier" ] || continue
    echo "| \`$m\` | $total | $code | $tests |"
    st=$((st + total)); sc=$((sc + code)); sx=$((sx + tests))
  done < <(sort -k1,1 -k3,3nr "$tmp/rows")
  echo "| *Subtotal* | *$st* | *$sc* | *$sx* |"
  all_t=$((all_t + st)); all_c=$((all_c + sc)); all_x=$((all_x + sx))
done
echo "| **Total (Rust files)** | **$all_t** | **$all_c** | **$all_x** |"
echo
if grep -q '^data ' "$tmp/rows"; then
  echo "Data files in \`src\`, not counted above:"
  echo
  while read -r t m total _; do
    [ "$t" = data ] && echo "- \`$m\`: $total lines"
  done < "$tmp/rows"
  echo
fi

# The rest of the workspace: Rust lines per crate, tests apart.
echo "## The rest of the workspace"
echo
echo "| Part | Files | Lines | Code | Tests |"
echo "|---|---:|---:|---:|---:|"
part() { # label, path, all-tests (1 when every line is test code)
  files=0; lt=0; lc=0; lx=0
  while read -r f; do
    set -- "$1" "$2" "$3" $(count "$f")
    files=$((files + 1)); lt=$((lt + $4))
    if [ "$3" = 1 ]; then lx=$((lx + $4)); else lc=$((lc + $5)); lx=$((lx + $6)); fi
  done < <(git -C "$repo" ls-tree -r --name-only "$rev" -- "$2" | grep '\.rs$' || true)
  echo "| $1 | $files | $lt | $lc | $lx |"
}
part "\`vulti-core/tests\`" crates/vulti-core/tests 1
part "\`vulti-ffi/src\`" crates/vulti-ffi/src 0
part "\`vulti-ffi/tests\`" crates/vulti-ffi/tests 1
part "\`vulti-net\`" crates/vulti-net 0
part "\`vulti-relay\`" crates/vulti-relay 0
part "\`vulti-host\`" crates/vulti-host 0
