#!/bin/sh
# fast-tests.sh all|1|2|3      in an assembled workspace: the app's fast tests, all of them or one part of three (checks/ci/fast.sh)
# The parts are made from Blood's own list, by turns, so that neighbours with the same long ground are on different machines. Exit 2, and no test run,
# unless every test of the list is in exactly one part. Exit 1 unless Blood picked as many as the part has names and says that all is well.
set -eu; export LC_ALL=C
part=${1:?all, 1, 2 or 3}; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
[ "$part" != all ] || { blood test app --skip-tag slow --slowest 12 < /dev/null; exit; }
blood test app --skip-tag slow --list < /dev/null > "$t/said"
grep '^app\.' "$t/said" | sed 's/ (depth [0-9]*, [A-Za-z]*)$//' > "$t/all"; n=$(wc -l < "$t/all")
grep -q "^ok listed=$n picked=$n " "$t/said" && [ "$n" -gt 0 ] || { echo "fast-tests: $n names read, and Blood says: $(tail -1 "$t/said")" >&2; exit 2; }
of() { awk -v p="$1" 'BEGIN { split("1 2 3 2 3", turn, " ") } turn[(NR - 1) % 5 + 1] == p' "$t/all"; }
for p in 1 2 3; do of $p; done | sort > "$t/parts"; sort -u "$t/all" > "$t/once"
cmp -s "$t/parts" "$t/once" || { echo "fast-tests: the parts together are not every test once:" >&2; diff "$t/once" "$t/parts" | head >&2; exit 2; }
of "$part" > "$t/mine"; m=$(wc -l < "$t/mine"); [ "$m" -gt 0 ] || { echo "fast-tests: no part $part" >&2; exit 2; }
echo "fast-tests: part $part of 3, $m of $n tests; the whole list has SHA-256 $(sha256sum < "$t/all" | cut -c1-16)"
# Without --all-reaching Blood refuses more than 500 names (27.9: 519 and 520); the names stay what is run, and their number is asked for below.
set --; while IFS= read -r x; do set -- "$@" "$x"; done < "$t/mine"
end=0; { blood test "$@" --all-reaching --skip-tag slow --slowest 12 < /dev/null || echo "$?" > "$t/end"; } | tee "$t/out"
[ ! -s "$t/end" ] || end=1
grep -q " picked=$m " "$t/out" || { echo "fast-tests: $m names were asked for, and Blood did not pick as many" >&2; end=1; }
exit $end
