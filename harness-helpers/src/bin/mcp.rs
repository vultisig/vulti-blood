//! vulti-mcp in Blood against apple/MCP/main.swift as it is.
//!   mcp directed | ids N SEED | blank | sessions N SEED | update N SEED | lost
use serde_json::Value;
use std::path::Path;
use vb_helpers::{app::{self, App}, bin, gen, proc, same_json, scratch};
use vb_kit::Rng;

const DID_NOT_START: &str = "The Vulti app did not start";
const CLOSED: &str = "The Vulti app closed";

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let n = |i: usize, or: u64| a.get(i).map_or(or, |s| s.parse().expect("a number"));
    let dir = scratch("m");
    let bad = match a.get(1).map(String::as_str) {
        Some("directed") => directed(&dir),
        Some("ids") => ids(&dir, n(2, 200_000), n(3, 1)),
        Some("blank") => blank(&dir),
        Some("sessions") => sessions(&dir, n(2, 300), n(3, 1), false),
        Some("update") => sessions(&dir, n(2, 60), n(3, 1), true),
        Some("lost") => lost(&dir),
        _ => panic!("mcp directed | ids N SEED | blank | sessions N SEED | update N SEED | lost"),
    };
    std::fs::remove_dir_all(&dir).unwrap();
    println!("{} mismatches", bad);
    std::process::exit((bad > 0) as i32);
}

fn is_error(line: &[u8]) -> Option<Value> {
    let v = vb_helpers::read_json(line).ok()?;
    let e = v.get("error")?;
    (e["code"] == -32000 && (e["message"] == DID_NOT_START || e["message"] == CLOSED)).then_some(v)
}

/// The same bytes, but for the helper's own errors, whose keys Swift writes in
/// any order: those as JSON.
fn same_out(a: &[u8], b: &[u8]) -> bool {
    if a == b {
        return true;
    }
    let (x, y): (Vec<_>, Vec<_>) = (a.split(|c| *c == b'\n').collect(), b.split(|c| *c == b'\n').collect());
    x.len() == y.len()
        && x.iter().zip(&y).all(|(x, y)| x == y || matches!((is_error(x), is_error(y)), (Some(v), Some(w))
            // An id of over 4 KiB as it came (its escapes undone, perhaps a third of that) is null in Blood.
            if same_json(&v, &w) || w["id"].is_null() && x.len() > 1300 && v["error"] == w["error"]))
}

/// Lines without an app: which are requests, and with which id.
fn answers(program: &str, dir: &Path, lines: &[Vec<u8>]) -> Vec<Vec<Value>> {
    let mut h = proc::Helper::start(&mut proc::command(&bin(program), dir, &dir.join("none.sock")));
    let mut input = Vec::new();
    for (i, l) in lines.iter().enumerate() {
        input.extend_from_slice(l);
        input.extend_from_slice(format!("\n{{\"id\":\"marker {i}\"}}\n").as_bytes());
    }
    for part in input.chunks(50_001) {
        assert!(h.send(part));
    }
    let e = h.end();
    assert_eq!(e.code, Some(0));
    let mut all = vec![vec![]];
    for l in e.out.split(|c| *c == b'\n').filter(|l| !l.is_empty()) {
        let v = match is_error(l) {
            Some(v) => v,
            // Blood echoes a number that serde_json cannot hold.
            None if overflows(l) => serde_json::json!({"jsonrpc": "2.0", "id": 1.5, "error": {"message": DID_NOT_START}}),
            None => panic!("{program}: not its error: {:.300}", String::from_utf8_lossy(l)),
        };
        assert_eq!(v["error"]["message"], DID_NOT_START);
        assert_eq!(v["jsonrpc"], "2.0");
        if v["id"] == Value::String(format!("marker {}", all.len() - 1)) {
            all.push(vec![]);
        } else {
            all.last_mut().unwrap().push(v["id"].clone());
        }
    }
    all.pop();
    assert_eq!(all.len(), lines.len(), "{program}");
    all
}

/// Whether some number in the line is past f64's range.
fn overflows(line: &[u8]) -> bool {
    line.split(|b| !b"0123456789eE.+-".contains(b)).any(|n| std::str::from_utf8(n).unwrap().parse::<f64>().is_ok_and(f64::is_infinite))
}

fn compare_ids(dir: &Path, lines: &[Vec<u8>], show: bool) -> usize {
    // A negative one as the id ends the Swift helper: Foundation reads it as
    // -infinity and throws when it writes it back.
    let all = lines.len();
    let lines: Vec<Vec<u8>> = lines.iter().filter(|l| !(overflows(l) && l.contains(&b'-'))).cloned().collect();
    let lines = &lines[..];
    if all > lines.len() {
        println!("{} lines set aside: a negative number out of range can end the Swift helper", all - lines.len());
    }
    let (s, b) = (answers("swift-mcp", dir, lines), answers("blood-mcp", dir, lines));
    let (mut bad, mut answered, mut range, mut long) = (0, 0, 0, 0);
    for ((l, s), b) in lines.iter().zip(&s).zip(&b) {
        answered += s.len();
        if s.len() == b.len() && s.iter().zip(b).all(|(x, y)| same_json(x, y)) {
            continue;
        }
        // The documented difference: a number past f64's range.
        if overflows(l) && s.is_empty() {
            range += 1;
            continue;
        }
        // And an id of more than 4 KiB, answered as null.
        if l.len() > 4096 && s.len() == 1 && b[..] == [Value::Null] {
            long += 1;
            continue;
        }
        bad += 1;
        if show || bad <= 12 {
            println!("DIFFERS {:.300}\n  swift {:.300}\n  blood {:.300}", String::from_utf8_lossy(l), format!("{s:?}"), format!("{b:?}"));
        }
    }
    println!("{} lines without an app: {answered} answered,  {range} with a number out of range (Swift silent), {long} ids over 4 KiB (Blood: null)", lines.len());
    bad
}

fn ids(dir: &Path, n: u64, seed: u64) -> usize {
    let mut r = Rng::new(seed);
    let mut bad = 0;
    let mut left = n;
    while left > 0 {
        let batch = left.min(20_000);
        left -= batch;
        let lines: Vec<Vec<u8>> = (0..batch)
            .map(|_| {
                let id = r.chance(9, 10).then(|| gen::json(&mut r, 2));
                let l = gen::request(&mut r, id);
                if r.chance(1, 2) { gen::damage(&mut r, &l) } else { l.into_bytes() }
            })
            .collect();
        bad += compare_ids(dir, &lines, false);
    }
    bad
}

fn directed(dir: &Path) -> usize {
    let mut lines: Vec<Vec<u8>> = [
        r#"{"id":1}"#, r#"{"id":"a"}"#, r#"{"id":null}"#, r#"{"id":null,"id":2}"#, r#"{"id":1,"id":2}"#, r#"{"id":5,}"#, r#"{"id":[1,2,],}"#,
        r#"{,"id":5}"#, r#"{"id":5,,}"#, r#"{"id":[,]}"#, r#"{"id":[1,,2]}"#, r#"{"id":{}}"#, r#"{"id":{"a":[{"id":null}]}}"#, r#"[{"id":1}]"#,
        r#"{"id":01}"#, r#"{"id":-0}"#, r#"{"id":-}"#, r#"{"id":1.}"#, r#"{"id":.5}"#, r#"{"id":+1}"#, r#"{"id":1.5e3}"#, r#"{"id":1E-2}"#,
        r#"{"id":1e}"#, r#"{"id":1e+}"#, r#"{"id":0.0}"#, r#"{"id":00}"#, r#"{"id":0e0}"#, r#"{"id":12345678901234567890123}"#,
        r#"{"id":1e308}"#, r#"{"id":4e-400}"#, r#"{"id":1e999}"#, r#"{"id":1,"x":1e999}"#, r#"{"id":"\ud800"}"#, r#"{"id":"\udc00"}"#, r#"{"id":"\ud83d\ude00"}"#,
        r#"{"id":"\ud83dx"}"#, r#"{"id":"\ud83d\n"}"#, r#"{"id":"\ud83d\u0041"}"#, r#"{"id":"\u00g0"}"#, r#"{"id":"\x"}"#, r#"{"id":"\/"}"#, r#"{"id":"/"}"#,
        r#"{"i\u0064":7}"#, r#"{"\u0069\u0064":7}"#, r#"{"id\u0000":7}"#, r#"{"ID":7}"#, r#"{"id":7}x"#, r#"{"id":7}}"#, r#"{"id":7"#, r#"{"id"}"#, r#"{"id":}"#, r#"{id:7}"#,
        r#"{"id":true}"#, r#"{"id":truex}"#, r#"{"id":tru}"#, r#"{"id":nul}"#, r#"{"id":NaN}"#, r#"{"id":'a'}"#, "{\"id\":\"\u{7f}\"}", "{\"id\":\"a\tb\"}",
        "\u{feff}{\"id\":7}", "\u{feff}\u{feff}{\"id\":7}", " \u{feff}{\"id\":7}", "\u{feff} {\"id\":7}", "{\u{feff}\"id\":7}", "\u{a0}{\"id\":7}", "\u{b}{\"id\":7}", "{\"id\":7}\0", "\0{\"id\":7}",
        "{\"id\":\"\u{fffd}\u{ffff}\u{10ffff}\"}", "null", "7", "\"id\"", "{}", "", " ", "/**/{\"id\":7}", "{\"id\":7}//",
    ]
    .iter()
    .map(|s| s.as_bytes().to_vec())
    .collect();
    for raw in [
        &b"{\"id\":\"\xff\"}"[..], b"{\"id\":\"\xe2\x82\"}", b"{\"id\":\"\xf0\x9f\x98\"}", b"{\"id\":\"\xed\xa0\x80\"}", b"{\"id\":\"\xc0\x80\"}", b"{\"id\":\"\xf4\x90\x80\x80\"}",
        b"{\"id\":\"\xe0\x9f\xbf\xe1\x80\"}", b"\xff{\"id\":7}", b"{\"id\":7}\xff", b"\xef\xbb{\"id\":7}", b"{\"id\":7}\r", b"{\"id\":7}\r\r",
    ] {
        lines.push(raw.to_vec());
    }
    for n in [100, 509, 510, 511, 512, 513, 514, 600, 5000] {
        for (open, close) in [("[", "]"), ("{\"a\":", "}")] {
            lines.push(format!("{{\"id\":3,\"x\":{}1{}}}", open.repeat(n), close.repeat(n)).into_bytes());
            lines.push(format!("{{\"id\":{n},\"x\":{}[]{}}}", open.repeat(n - 1), close.repeat(n - 1)).into_bytes());
        }
    }
    lines.push(format!("{{\"id\":{}1{}}}", "[".repeat(100), "]".repeat(100)).into_bytes());
    let mut bad = compare_ids(dir, &lines, true);
    // Sizes around the limit, and far past it, with and without an app.
    for n in [(1 << 20) - 1, 1 << 20, (1 << 20) + 1, (1 << 20) + 2, 3 << 20, 40 << 20] {
        for (up, end) in [(true, "\n"), (false, "\n"), (true, "\r\n"), (true, "")] {
            let pad = "a".repeat(n - 20);
            let line = format!("{{\"id\":\"sync-\",\"x\":\"{pad}");
            let line = format!("{}\"}}", &line[..n - 2]);
            assert_eq!(line.len(), n);
            let mut input = format!("{line}{end}").into_bytes();
            if !end.is_empty() {
                input.extend_from_slice(b"{\"id\":\"sync-after\"}\n");
            }
            bad += pair(dir, 7, &[if up { Step::Up } else { Step::Down }, Step::Send(input)], &format!("{n} bytes, app {up}, ending {end:?}"));
        }
    }
    bad
}

/// Which characters alone do not make a line: each of the BMP, and samples past
/// it, as a line of its own to an app that answers nothing.
fn blank(dir: &Path) -> usize {
    let mut input = Vec::new();
    let mut n = 0;
    for c in (1..=0xFFFFu32).chain((0x10000..0x110000).step_by(911)).filter_map(char::from_u32).filter(|c| *c != '\n') {
        for s in [format!("{c}\n"), format!(" {c}\t{c}\n")] {
            input.extend_from_slice(s.as_bytes());
            n += 1;
        }
    }
    input.extend_from_slice(b"\0\n");
    println!("{n} lines of one character");
    pair(dir, app::QUIET, &[Step::Up, Step::Send(input)], "blank lines")
}

#[derive(Debug)]
enum Step {
    Up,
    Down,
    Send(Vec<u8>),
    /// Sends one line that has an id, and waits for what answers it.
    Sync(String),
    /// The helper's file is replaced by a new one.
    Replace,
}

struct Run {
    reached: Vec<Vec<u8>>,
    end: proc::Ended,
    stubs: String,
}

fn run(program: &str, dir: &Path, seed: u64, steps: &[Step]) -> Run {
    let d = dir.join(&program[..1]);
    let _ = std::fs::remove_dir_all(&d);
    std::fs::create_dir_all(d.join("home")).unwrap();
    // A copy only where it is to be replaced: macOS looks at each new file first.
    let exe = if steps.iter().any(|s| matches!(s, Step::Replace)) { d.join("helper") } else { bin(program) };
    if exe.starts_with(&d) {
        std::fs::copy(bin(program), &exe).unwrap();
    }
    let (socket, log) = (d.join("a"), d.join("stubs"));
    let mut app = App::new(&socket, seed);
    let mut up = false;
    if let Some(Step::Up) = steps.first() {
        app.start();
        up = true;
    }
    let mut c = proc::command(&exe, &d, &socket);
    c.env("VULTI_HELPER_STUB", "exec").env("VULTI_HELPER_STUB_LOG", &log);
    let mut h = proc::Helper::start(&mut c);
    let mut cut = Rng::new(seed);
    for (i, s) in steps.iter().enumerate() {
        match s {
            Step::Up if !up => {
                app.start();
                up = true;
            }
            Step::Down if up => {
                app.stop();
                up = false;
            }
            Step::Up | Step::Down => {}
            Step::Send(b) => {
                let mut rest = &b[..];
                while !rest.is_empty() {
                    let most = if cut.chance(1, 2) { 200 } else { 100_000 };
                    let n = (1 + cut.below(most) as usize).min(rest.len());
                    assert!(h.send(&rest[..n]), "{program} reads on");
                    rest = &rest[n..];
                }
            }
            Step::Sync(line) => {
                let id = format!("sync-{i}.");
                let from = h.out_len();
                assert!(h.send(line.replace("SYNC", &id).as_bytes()));
                h.wait_for(id.as_bytes(), from);
            }
            Step::Replace => {
                // Its start-up reads its own stamp first.
                let new = d.join("new");
                std::fs::copy(bin(program), &new).unwrap();
                std::fs::rename(&new, &exe).unwrap();
            }
        }
    }
    let end = h.end();
    Run { reached: app.finish(), end, stubs: std::fs::read_to_string(log).unwrap_or_default() }
}

/// Differences shown so far.
static SHOWN: std::sync::atomic::AtomicUsize = std::sync::atomic::AtomicUsize::new(0);

fn pair(dir: &Path, seed: u64, steps: &[Step], what: &str) -> usize {
    let k = SHOWN.fetch_add(0, std::sync::atomic::Ordering::Relaxed);
    let (s, b) = (run("swift-mcp", dir, seed, steps), run("blood-mcp", dir, seed, steps));
    let same = [s.reached == b.reached, same_out(&s.end.out, &b.end.out), s.end.code == b.end.code && s.end.code == Some(0)];
    if same == [true; 3] {
        return 0;
    }
    SHOWN.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    println!(
        "DIFFERS {what}: socket {} stdout {} exit {}: connections {} and {}, stdout {} and {} bytes, exits {:?} {:?}; stubs {:?}",
        same[0], same[1], same[2], s.reached.len(), b.reached.len(), s.end.out.len(), b.end.out.len(), s.end.code, b.end.code, b.stubs
    );
    if !same[1] && k < 3 {
        for (x, y) in s.end.out.split(|c| *c == b'\n').zip(b.end.out.split(|c| *c == b'\n')).filter(|(x, y)| x != y).take(2) {
            println!("  swift {:.200}\n  blood {:.200}", String::from_utf8_lossy(x), String::from_utf8_lossy(y));
        }
    }
    1
}

fn sync(r: &mut Rng) -> Step {
    let id = Some("\"SYNC\"".to_string());
    Step::Sync(format!("{}\n", gen::request(r, id)))
}

fn sessions(dir: &Path, n: u64, seed: u64, update: bool) -> usize {
    let only: Option<u64> = std::env::var("VB_ONLY").ok().map(|s| s.parse().unwrap());
    let (mut bad, mut frames, mut conns, mut errors, mut changed, mut execs, mut lines) = (0, 0, 0, 0, 0, 0, 0);
    for k in 0..n {
        if only.is_some_and(|o| o != k) {
            continue;
        }
        let mut r = Rng::new(vb_helpers::hash(seed, &k.to_le_bytes()));
        let mut steps = vec![if r.chance(4, 5) { Step::Up } else { Step::Down }];
        for _ in 0..r.range(1, 10) {
            if update {
                // One line at a time: the Swift loses what it had read past the
                // line it execs on (`lost`).
                for _ in 0..r.below(5) {
                    steps.push(sync(&mut r));
                    lines += 1;
                }
            } else {
                let mut b = Vec::new();
                for _ in 0..r.below(12) {
                    lines += 1;
                    let id = r.chance(2, 3).then(|| gen::json(&mut r, 1));
                    let l = gen::request(&mut r, id);
                    match r.below(12) {
                        0 => b.extend(gen::damage(&mut r, &l)),
                        1 => b.extend(["", " ", "\t \t", "\r", "\u{3000}"][r.below(5) as usize].bytes()),
                        2 if r.chance(1, 6) => {
                            b.extend(l.trim_end().trim_end_matches('}').bytes());
                            b.extend(b" ".repeat((1 << 20) - r.below(200) as usize));
                            b.push(b'}');
                        }
                        _ => b.extend(l.bytes()),
                    }
                    b.extend(if r.chance(1, 8) { &b"\r\n"[..] } else { b"\n" });
                }
                steps.push(Step::Send(b));
            }
            steps.push(sync(&mut r));
            if r.chance(1, 3) {
                steps.push(if r.chance(1, 2) { Step::Up } else { Step::Down });
            }
            if update && r.chance(1, 2) {
                steps.push(Step::Replace);
            }
        }
        if !update && r.chance(1, 4) {
            // The last line without a line break.
            let l = gen::request(&mut r, Some("\"last\"".into()));
            steps.push(Step::Send(l.trim_end().into()));
        }
        if std::env::var("VB_STEPS").is_ok() {
            println!("session {k}");
        }
        bad += pair(dir, seed ^ k, &steps, &format!("session {k}"));
        let b = run("blood-mcp", dir, seed ^ k, &steps);
        conns += b.reached.len();
        execs += b.stubs.lines().filter(|l| l.starts_with("exec")).count();
        for l in b.end.out.split(|c| *c == b'\n') {
            errors += is_error(l).is_some() as usize;
            changed += (l == b"{\"jsonrpc\":\"2.0\",\"method\":\"notifications/tools/list_changed\"}") as usize;
        }
        for c in &b.reached {
            let mut at = 0;
            while at + 4 <= c.len() {
                at += 4 + u32::from_le_bytes(c[at..at + 4].try_into().unwrap()) as usize;
                frames += 1;
            }
        }
    }
    println!("{n} sessions, {lines} lines and the syncs: {conns} connections, {frames} frames, {errors} errors, {changed} list_changed, {execs} execs");
    bad
}

/// What the Swift helper loses when it execs with more lines already read.
fn lost(dir: &Path) -> usize {
    let mut at_once = Vec::new();
    for i in 0..5 {
        at_once.extend(format!("{{\"id\":\"sync-l{i}\"}}\n").bytes());
    }
    let steps = [Step::Up, Step::Sync("{\"id\":\"SYNC\"}\n".into()), Step::Replace, Step::Down, Step::Up, Step::Send(at_once)];
    for p in ["swift-mcp", "blood-mcp"] {
        let r = run(p, dir, 1, &steps);
        let got: Vec<bool> = (0..5).map(|i| String::from_utf8_lossy(&r.end.out).contains(&format!("sync-l{i}"))).collect();
        println!("{p}: five requests in one write to a replaced helper; answered: {got:?}");
    }
    0
}
