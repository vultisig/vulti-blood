#!/bin/sh
# Compile the phone's actual transport selection with a fixture turn.
# The only file round trip must be in an explicitly scripted run.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
core=$here/../../../blood/ui_app/core
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-transport.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
echo 'Package { name: "app", src: ".", caps: [.Fs, .Env, .Random], ffi: Ffi { symbols: [] } }' >"$d/package.blood"
sed -n '1,/^\/\/\/ The local network and tailcat/p; /^fn at(sid:/p' "$core/link.blood" >"$d/link.blood"
cp "$core"/offline*.blood "$d/"
grep -Fq '\nlight\n\nscript' "$here/../phone_walk.blood"
cat >"$d/phone_tests.blood" <<'BLOOD'
namespace app
struct Mode { scripted: bool, way: Vec<u8> = [] }
fn probe() -> bool needs { app.link.Link } {
    assert app.link.Link.name() == "This device"
    if !app.link.Link.send("test", true, 1, [4, 5, 6]) { return false }
    let .Some(bytes) = move app.link.Link.next("test", false, 1) else { return false }
    std.bytes.eq(bytes, [4, 5, 6])
}
fn route(k: Mode, folder: str) -> bool needs { std.sys.Fs, std.os.Libc } {
BLOOD
# Preserve all three dispatch conditions. The fixture has no live Road.
# Fail if it tries the network, or if extraction no longer sees Real.
awk '
    /^                let flags = if k.scripted {/ { emit=1 }
    emit && /^                } else if !k.way.is_empty\(\) {/ { print; real=1; next }
    real && /provide .*app.link.Real\(/ { found=1 }
    real && /^                } else {/ { print "                    { assert false; false }"; real=0 }
    emit && !real { print }
    emit && /^                }$/ { emit=0 }
    END { if (!found || real) exit 1 }
' "$here/../entry.blood" >"$d/dispatch.txt"
sed 's/turn(mut d, h, ev, text, still, bell, notices)/probe()/g' "$d/dispatch.txt" >>"$d/phone_tests.blood"
cat >>"$d/phone_tests.blood" <<'BLOOD'
    flags
}
test "only scripted iPhone turns exchange fixture frames" {
    provide { std.sys.Host, std.os.Libc } {
        let dir = std.r#test.TempDir.with_prefix("offline")?
        defer dir.close_quiet()
        assert !route(Mode { scripted: false }, dir.path())
        assert !std.sys.Fs.exists("${dir.path()}/link")?
        assert route(Mode { scripted: true }, dir.path())
        assert std.sys.Fs.exists("${dir.path()}/link")?
    }
}
BLOOD
cd "$d"
blood test
blood test --release
