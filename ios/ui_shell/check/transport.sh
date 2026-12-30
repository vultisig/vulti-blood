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
# The live road and the keychain's stand-in are named by the block and not exercised: stubs that exchange nothing.
cat >"$d/stubs.blood" <<'BLOOD'
namespace app.net_identity
pub service Items { fn none() -> bool; }
pub layer Paper(move folder: str): Items { fn none() -> bool { folder.is_empty() } }
pub fn test_store() -> u8 { 0 }
namespace app.link
pub layer Real(road: u8, identity: u8, store: u8, logged: u8): Link {
    fn name() -> str { "This device" }
    fn send(_sid: str, _host: bool, _n: u64, _frame: [u8]) -> bool { road + identity + store + logged > 255 }
    fn next(_sid: str, _host: bool, _n: u64) -> Option<Vec<u8>> { .None }
    fn address() -> Option<str> { .None }
    fn dial(_sid: str, _address: str) { }
    fn over(_sid: str) -> bool { true }
    fn way(_sid: str) -> str { "" }
    fn auto(_host: bool, _guest: bool, _round: u64, _hurry: bool, _dial: [(u8, str)]) { }
    fn met() -> Option<(str, bool, u8)> { .None }
    fn done(_sid: str, _again: Option<u64>) { }
    fn tried(_id: u8) -> str { "" }
    fn map_wanted() -> Option<str> { .None }
    fn map_read(_text: str) { }
    fn keep(_all: [(str, bool)]) { }
}
BLOOD
cat >"$d/phone_tests.blood" <<'BLOOD'
namespace app
struct Mode { scripted: bool, way: Vec<u8> = [], identity: u8 = 0, logged: u8 = 0 }
fn probe() -> bool needs { app.link.Link } {
    assert app.link.Link.name() == "This device"
    if !app.link.Link.send("test", true, 1, [4, 5, 6]) { return false }
    let .Some(bytes) = move app.link.Link.next("test", false, 1) else { return false }
    std.bytes.eq(bytes, [4, 5, 6])
}
fn route(k: Mode, folder: str) -> bool needs { std.sys.Fs, std.os.Libc } {
BLOOD
sed -n '/^                let flags = if k.scripted {/,/^                }$/p' "$here/../entry.blood" |
    sed 's/turn(mut d, h, ev, text, still, bell, notices)/probe()/g' >>"$d/phone_tests.blood"
cat >>"$d/phone_tests.blood" <<'BLOOD'
    flags
}
test "only scripted iPhone turns exchange fixture frames" {
    provide { std.sys.Host, std.os.Libc } {
        let dir = std.r#test.TempDir.with_prefix("offline")?
        defer dir.close_quiet()
        assert !route(Mode { scripted: false }, dir.path())
        assert !std.sys.Fs.exists("${dir.path()}/link")?
        assert !route(Mode { scripted: false, way: [1] }, dir.path())
        assert !std.sys.Fs.exists("${dir.path()}/link")?
        assert route(Mode { scripted: true }, dir.path())
        assert std.sys.Fs.exists("${dir.path()}/link")?
    }
}
BLOOD
cd "$d"
blood test
blood test --release
