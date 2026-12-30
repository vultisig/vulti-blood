#!/bin/sh
# A stand-in for the system formatter, with the real phone startup and
# resume lines. No window, calendar, network or stored entries required.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root="$here/../.."
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-dates.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
cd "$out"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
cp "$root/blood/ui_app/core/dates.blood" "$here/host.blood" .
cat >phone_tests.blood <<'BLOOD'
namespace app
struct Words { book: u64 = 0 }
struct App { words: Words = Words {}, used_said: Option<(str, str)> = .None, version: u64 = 0 }
BLOOD
sed -n '/^fn App.refresh_phone_dates(/,/^}/p; /^fn App.close_phone_dates(/,/^}/p' "$root/blood/ui_app/work.blood" >>phone_tests.blood
for os in ios android; do
    file="$root/$os/ui_shell/entry.blood"
    event=FOREGROUND
    if [ "$os" = android ]; then event=app.phone.SHOWN; fi
    # Drawing a new label must wake a visible phone. Release the book at END.
    grep -F 'app.dates.wants(d.front.s.words.book)' "$file" | grep -Fq REQ_WANTS_FRAME
    grep -q 'ev.kind == END.*end_app(); d.front.s.close_phone_dates()' "$file"
    {
        echo "test \"$os asks for new local dates on return\" {"
        echo '    let s = App {}'
        if [ "$os" = ios ]; then echo '    let scripted = false'; fi
        sed -n '/let s = App.new(/,/s.view_root =/ { /s.words.book =/p; }' "$file"
        cat <<'BLOOD'
    let book = s.words.book
    assert book != 0
    assert app.dates.said(book, 3600, .DayTime, 0).is_none()
    provide { app.host.Local("east") } { assert app.dates.tell(book, 4000) }
    assert app.dates.said(book, 3600, .DayTime, 0) == .Some("east time 3600")
    assert !app.dates.wants(book)
    s.used_said = .Some(("row", "old"))
BLOOD
        sed -n "/^ *$event => {/,/^            }/p" "$file" |
            sed -n 's/^ *d\.front\.s\.refresh_phone_dates()$/    s.refresh_phone_dates()/p'
        cat <<'BLOOD'
    assert s.used_said.is_none() && s.version == 1
    assert app.dates.said(book, 3600, .DayTime, 0).is_none()
    provide { app.host.Local("west") } { assert app.dates.tell(book, 4000) }
    assert app.dates.said(book, 3600, .DayTime, 0) == .Some("west time 3600")
    assert !app.dates.wants(book)
    s.close_phone_dates()
    assert s.words.book == 0
    s.close_phone_dates()
    assert s.words.book == 0
}
BLOOD
    } >>phone_tests.blood
done
blood test --show-output
blood test --release --show-output
