#!/bin/bash
# Lines of the Rust reference at the pin, by migration tier, with the
# Blood lines written so far beside each module. Markdown on stdout.
#
#   scripts/loc.sh                      # the pin in harness/Cargo.toml
#   VULTI_REPO=/path/to/vulti scripts/loc.sh
#
# Reads the pinned commit straight from the Vulti clone's object store
# (git show), so the clone's working tree and branch do not matter and
# nothing in it is touched.
#
# Code and tests: a file's lines before its first `#[cfg(test)] mod x {`
# are code and the rest are in-file tests. A `#[cfg(test)] mod x;` is a
# declaration and splits nothing. `tests.rs` and `*_tests.rs` are all tests.
#
# Blood: the `.blood` files under blood/<module>/ (blood/picture/ for the
# whole of picture/), 0 while a module is not ported. The package
# manifest, the compiler's own `.blood/` store and other dot files are not
# source and are not counted. Each file's lines are split three ways:
#   glue   files named `seam*.blood` and anything under `tools/`: the C
#          exports and what serves only them
#   tests  `*_tests.blood`, and `test "..." { }` blocks in other files
#   code   the rest: the module itself, and any helper it had to bring
#          (a helper Rust takes from a dependency, such as a JSON reader,
#          is code here and shows in the per-file list)
# The tier table's "Blood" column is code only, to set beside "Code".
#
# Rust glue, for the same comparison: harness/src/<module>.rs (the seam's
# JSON in and out over the reference) and the exports in
# harness/src/seam_c.rs, up to where `CSeam` (the caller's side, which the
# Blood library does not need either) begins.
set -eu

here="$(cd "$(dirname "$0")/.." && pwd)"
repo="${VULTI_REPO:-$here/../vulti-new}"
rev="$(sed -n 's/.*vulti-core.*rev *= *"\([0-9a-f]\{7,40\}\)".*/\1/p' "$here/harness/Cargo.toml" | head -1)"
[ -n "$rev" ] || { echo "loc.sh: no pinned rev in harness/Cargo.toml" >&2; exit 1; }
git -C "$repo" cat-file -e "$rev^{commit}" 2>/dev/null ||
  { echo "loc.sh: $rev is not a commit in $repo" >&2; exit 1; }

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

# total, code and test lines of one file at the pin.
count() {
  git -C "$repo" show "$rev:$1" | awk -v name="$1" '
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

# "code tests glue" lines of all of blood/<dir>/.
blood_counts() {
  bc=0; bt=0; bg=0
  while read -r f; do
    [ -n "$f" ] || continue
    set -- $(blood_split "$f")
    bc=$((bc + $1)); bt=$((bt + $2)); bg=$((bg + $3))
  done < <(blood_files "$1")
  echo "$bc $bt $bg"
}

# Code lines under blood/<dir>/, 0 when there is none.
blood_lines() {
  set -- $(blood_counts "$1")
  echo "$1"
}

# Lines of the Rust glue for one module (see the header).
rust_glue() {
  g=0
  [ -f "$here/harness/src/$1.rs" ] && g=$((g + $(wc -l < "$here/harness/src/$1.rs")))
  if [ -f "$here/harness/src/seam_c.rs" ]; then
    g=$((g + $(awk '/^\/\/\/ The seam called through its C symbols/ { exit } { n++ } END { print n + 0 }' "$here/harness/src/seam_c.rs")))
  fi
  echo "$g"
}

tmp="$(mktemp -d "${TMPDIR:-/tmp}/vb-loc.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

# One row per Rust file: tier, module path, total, code, tests.
src=crates/vulti-core/src
git -C "$repo" ls-tree -r --name-only "$rev" -- "$src" | while read -r f; do
  m="${f#$src/}"
  case "$m" in
    *.rs) m="${m%.rs}"; set -- $(count "$f"); echo "$(tier_of "$m") $m $1 $2 $3" ;;
    *) echo "data $m $(git -C "$repo" show "$rev:$f" | wc -l | tr -d ' ') 0 0" ;;
  esac
done > "$tmp/rows"

echo "Pin: \`$rev\` ($(git -C "$repo" log -1 --format='%cd, %s' --date=short "$rev"))"
echo
echo "## vulti-core/src by tier"
echo
echo "| Module | Lines | Code | In-file tests | Blood code |"
echo "|---|---:|---:|---:|---:|"

all_t=0; all_c=0; all_x=0; all_b=0
for tier in 1 1b 2 3 4 other unassigned; do
  grep -q "^$tier " "$tmp/rows" || continue
  echo "| **$(tier_title "$tier")** | | | | |"
  st=0; sc=0; sx=0; sb=0
  # picture/ is ported as one Blood module; the others one each.
  [ "$tier" = 1b ] && sb="$(blood_lines picture)"
  while read -r t m total code tests; do
    [ "$t" = "$tier" ] || continue
    if [ "$tier" = 1b ]; then b=""; else b="$(blood_lines "$m")"; sb=$((sb + b)); fi
    echo "| \`$m\` | $total | $code | $tests | $b |"
    st=$((st + total)); sc=$((sc + code)); sx=$((sx + tests))
  done < <(sort -k1,1 -k3,3nr "$tmp/rows")
  echo "| *Subtotal* | *$st* | *$sc* | *$sx* | *$sb* |"
  all_t=$((all_t + st)); all_c=$((all_c + sc)); all_x=$((all_x + sx)); all_b=$((all_b + sb))
done
echo "| **Total (Rust files)** | **$all_t** | **$all_c** | **$all_x** | **$all_b** |"
echo
if grep -q '^data ' "$tmp/rows"; then
  echo "Data files in \`src\`, not counted above:"
  echo
  while read -r t m total _; do
    [ "$t" = data ] && echo "- \`$m\`: $total lines"
  done < "$tmp/rows"
  echo
fi

# Ported modules: Blood beside Rust, code with code, tests with tests,
# glue with glue.
ported=0
for d in "$here"/blood/*/; do
  [ -d "$d" ] || continue
  m="$(basename "$d")"
  [ -n "$(blood_files "$m")" ] || continue
  if [ "$ported" = 0 ]; then
    ported=1
    echo "## Ported modules: Blood beside Rust"
    echo
    echo "| Module | Rust code | Blood code | Blood / Rust | Rust tests | Blood tests | Rust glue | Blood glue |"
    echo "|---|---:|---:|---:|---:|---:|---:|---:|"
  fi
  rc=0; rx=0
  while read -r t mm total code tests; do
    case "$mm" in "$m"|"$m"/*) rc=$((rc + code)); rx=$((rx + tests)) ;; esac
  done < "$tmp/rows"
  set -- $(blood_counts "$m")
  ratio="n/a"
  [ "$rc" -gt 0 ] && ratio="$(awk -v b="$1" -v r="$rc" 'BEGIN { printf "%.2f", b / r }')"
  echo "| \`$m\` | $rc | $1 | $ratio | $rx | $2 | $(rust_glue "$m") | $3 |"
done
if [ "$ported" = 1 ]; then
  echo
  echo "Rust glue: \`harness/src/<module>.rs\` and the exports of \`harness/src/seam_c.rs\`. Rust tests: the module's in-file tests only (its cases in \`vulti-core/tests\` and the vectors are shared by both sides)."
  echo
  echo "| Blood file | Lines | Code | Tests | Glue |"
  echo "|---|---:|---:|---:|---:|"
  for d in "$here"/blood/*/; do
    [ -d "$d" ] || continue
    while read -r f; do
      [ -n "$f" ] || continue
      set -- $(blood_split "$f")
      echo "| \`${f#$here/}\` | $(($1 + $2 + $3)) | $1 | $2 | $3 |"
    done < <(blood_files "$(basename "$d")")
  done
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
