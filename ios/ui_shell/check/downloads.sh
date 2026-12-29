#!/bin/sh
# Compile the exact reply mailbox and URL filter with a counting cancellation
# signal. No live request, Foundation, UIKit or session delegate.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
shared=$here/../../../blood/ui_shell
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-downloads.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/src"
echo 'Workspace { members: ["src"] }' >"$d/workspace.blood"
echo 'Package { name: "ui_shell", caps: [] }' >"$d/src/package.blood"
echo 'namespace ui_shell.jobs
pub enum Answer { Bytes { bytes: Vec<u8> }, Failed, Cancelled }' >"$d/src/jobs.blood"
echo 'namespace ui_shell.wait
@derive(Copy) pub struct Semaphore { pub number: u64 }
pub fn Semaphore.came(s: Semaphore) -> bool { std.hot.with_box<u64, bool>(s.number) { n => n > 0 } }
pub fn Semaphore.signal(s: Semaphore) { std.hot.with_box_mut<u64, ()>(s.number) { mut n => n += 1 } }' >"$d/src/wait.blood"
sed -n '/^namespace /p; /^pub fn is_web(/,/^}/p; /^fn starts(/,/^}/p' "$shared/open.blood" >"$d/src/open.blood"
sed '/^\/\/\/ STAND-IN/,$d' "$shared/fetch.blood" >"$d/src/filter.blood"
sed -n '/^namespace /p; /^layer Web.Said(/,/^}/p; /^test "five hex digits /,/^}/p' "$shared/fetch_tests.blood" >"$d/src/range_tests.blood"
sed -n '/^namespace /p; /^enum Resource /,/^}/p; /^struct Download /,/^}/p; /^fn load_page(/,/^}/p; /^struct DownloadReply /p; /^fn supported(/,/^}/p; /^fn finish_download(/,/^}/p; /^fn wipe_page(/,/^}/p; /^fn take_download(/,/^}/p' "$here/../pages_ios.blood" |
    sed 's/ needs { ui_shell.wait.Dispatch }//; s/ needs { Web, ui_shell.wait.Dispatch }/ needs { Web }/' >"$d/src/pages.blood"
cat >"$d/src/download_tests.blood" <<'BLOOD'
namespace ui_shell.fetch
test "health requests use the fixed range service and cancelled requests stay local" {
    let log = std.hot.box_new<Vec<str>>([])
    let n = std.hot.box_new<u64>(0)
    let gone = ui_shell.wait.Semaphore { number: n }
    provide { Web.Said(log, .Some(b"example")) } {
        let d = Download { reply: 0, gone, resource: .Range { prefix: "A0B1C" } }
        assert load_page(d) is .Bytes { bytes } && bytes == b"example"
        let bad = Download { reply: 0, gone, resource: .Range { prefix: "wrong length" } }
        assert load_page(bad) is .Failed
        gone.signal()
        assert load_page(d) is .Cancelled
    }
    let .Some(lines) = std.hot.try_box_into_inner<Vec<str>>(log) else { assert false; return }
    assert lines.len() == 1
    assert lines[0] == "https://api.pwnedpasswords.com/range/A0B1C 1048576 stays Add-Padding=true User-Agent=Vulti"
    assert std.hot.try_box_into_inner<u64>(n) == .Some(1)
}
test "only bounded public help requests use this worker" {
    assert supported("https://example.invalid/help", "application/json", 100)
    assert supported("https://example.invalid/day", "image/*", 4000000)
    assert !supported("https://example.invalid/day", "image/*", 4000001)
    assert !supported("https://example.invalid/day", "image/*", 0)
    assert !supported("https://example.invalid/day", "text/html", 10)
    for url in ["file:///test", "http://example.invalid/", "https://user@example.invalid/", "https://", "https://example.invalid/a b"] {
        assert !supported(url, "image/*", 10)
    }
}
test "a completed public help response transfers exactly once" {
    let n = std.hot.box_new<u64>(0)
    let id = std.hot.box_new_shared<DownloadReply>(DownloadReply { gone: ui_shell.wait.Semaphore { number: n } })
    assert take_download(id, false).is_none()
    finish_download(id, .Bytes { bytes: [1, 2] })
    assert take_download(id, false) is .Some(.Bytes { bytes }) && bytes == [1u8, 2]
    assert take_download(id, false) is .Some(.Failed)
    assert std.hot.try_box_into_inner<u64>(n) == .Some(0)
}
test "only an unfinished request receives a cancellation signal" {
    let n = std.hot.box_new<u64>(0)
    let gone = ui_shell.wait.Semaphore { number: n }
    let old = std.hot.box_new_shared<DownloadReply>(DownloadReply { gone })
    assert take_download(old, true).is_none()
    let fresh = std.hot.box_new_shared<DownloadReply>(DownloadReply { gone })
    finish_download(old, .Bytes { bytes: [1] })
    assert take_download(fresh, false).is_none()
    finish_download(fresh, .Bytes { bytes: [2] })
    assert take_download(fresh, true).is_none()
    assert std.hot.try_box_into_inner<u64>(n) == .Some(1)
}
BLOOD
cd "$d"
blood test ui_shell
blood test ui_shell --release
