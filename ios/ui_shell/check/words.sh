#!/bin/sh
# Pack a generated table per language and read it through the phone host.
# No application bundle, Apple tools or external translations are needed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
assembled=$(cd "${1:?assembled iOS workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-words.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
WORDS="$d/input"
app="$d/phone"
mkdir "$app" "$WORDS" "$d/broken" "$d/override" "$d/override/words"
python3 - "$WORDS" "$root/blood/ui_app/core/words.blood" <<'PY'
from pathlib import Path
import json,re,sys
folder=Path(sys.argv[1])
decl=next(line for line in Path(sys.argv[2]).read_text().splitlines() if line.startswith('pub const LANGUAGES:'))
languages=re.findall(r'"([^"]+)"',decl)
assert len(languages)==11
for lang in languages:
    rows={f"sample{i}":f"{lang} example {i}" for i in range(50)}
    rows["count"]={"one":lang+" one","other":lang+" many"}
    (folder/(lang+".json")).write_text(json.dumps(rows))
PY
# Use the packaging step itself, outside any build or signing commands.
sed -n '/^if \[ -n "${WORDS:-}" \]; then$/,/^fi$/p' "$here/../build.sh" >"$d/resources.sh"
. "$d/resources.sh"
test -f "$app/words/en.json"
test ! -e "$app/words/fr.json"
test -s "$app/words.pack"
cp "$app/words.pack" "$d/override/"
printf '%s' '{"sample0":"override"}' >"$d/override/words/fr.json"
printf 'VWP1' >"$d/broken/words.pack"
cp "$assembled/app/shares/sjson.blood" "$assembled/app/core/this_os.blood" "$root/blood/ui_app/core/os.blood" "$d/"
sed -n '1,/^fn Words.stands(/p; /^fn Words.stands(/,/^}/ { /^fn Words.stands(/!p; }' "$root/blood/ui_app/core/words.blood" >"$d/translations.blood"
echo 'Package { name: "app", src: ".", caps: [.Env, .Fs] }' >"$d/package.blood"
{
    echo 'namespace app'
    sed -n '/^fn words(/,/^}/p' "$here/../entry.blood"
    cat <<'BLOOD'
test "phone reads the packed language and preserves its plural forms" {
    provide { std.sys.Host } {
        let dir = std.sys.Env.var("VB_TEST_LANGUAGES") ?? ""
        assert !dir.is_empty()
        for code in app.words.LANGUAGES {
            let table = words("$dir/phone", code)
            assert table.language == code
            assert table.t("sample0") == "$code example 0"
            assert table.many.lookup("count|other") == .Some("$code many")
        }
    }
}
test "a loose table takes precedence and unavailable tables fall back to English" {
    provide { std.sys.Host } {
        let dir = std.sys.Env.var("VB_TEST_LANGUAGES") ?? ""
        assert words("$dir/override", "fr-CA").t("sample0") == "override"
        assert words("$dir/broken", "de").is_english()
        assert words("$dir/missing", "it").is_english()
    }
}
BLOOD
} >"$d/phone_tests.blood"
cd "$d"
export VB_TEST_LANGUAGES="$d"
blood test app
blood test app --release
