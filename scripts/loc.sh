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
# Blood: lines of every file under blood/<module>/ (blood/picture/ for the
# whole of picture/), 0 while a module is not ported.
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

# Lines under blood/<dir>/, 0 when there is none.
blood_lines() {
  if [ -d "$here/blood/$1" ]; then
    find "$here/blood/$1" -type f ! -name '.*' -print0 | xargs -0 cat 2>/dev/null | wc -l | tr -d ' '
  else
    echo 0
  fi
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
echo "| Module | Lines | Code | In-file tests | Blood |"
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
