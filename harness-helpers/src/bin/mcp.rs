//! vulti-mcp in Blood against Vulti's own: apple/MCP/main.swift, byte for byte,
//! and `vulti-relay mcp` where the two of Vulti's agree by design.
//!   mcp probe N SEED | directed | ids N SEED | blank | sessions N SEED
//!       | update N SEED | swap N SEED | pending | rust N SEED | long N SEED
//!       | twice | late
use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use vb_helpers::{
    app::{self, act, Act, App, MAX},
    bin, gen, proc, scratch,
};
use vb_kit::Rng;

const DID_NOT_START: &str = r#","error":{"code":-32000,"message":"The Vulti app did not start"}}"#;
const LIST_CHANGED: &[u8] = br#"{"jsonrpc":"2.0","method":"notifications/tools/list_changed"}"#;
/// What Vulti's Mac helper holds: a line, its "\r\n" and one more read.
const ROOM: usize = MAX + 2 + (1 << 16);

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let n = |i: usize, or: u64| a.get(i).map_or(or, |s| s.parse().expect("a number"));
    let dir = scratch("m");
    let bad = match a.get(1).map(String::as_str) {
        Some("probe") => probe(&dir, n(2, 200_000), n(3, 1)),
        Some("directed") => directed(&dir),
        Some("ids") => ids(&dir, n(2, 200_000), n(3, 1)),
        Some("blank") => blank(&dir),
        Some("sessions") => sessions(&dir, n(2, 300), n(3, 1), Kind::Plain),
        Some("update") => sessions(&dir, n(2, 60), n(3, 1), Kind::Update),
        Some("swap") => sessions(&dir, n(2, 60), n(3, 1), Kind::Swap),
        Some("rust") => sessions(&dir, n(2, 300), n(3, 1), Kind::Rust),
        Some("pending") => pending(&dir),
        Some("long") => long(&dir, n(2, 1000), n(3, 1)),
        Some("twice") => twice(&dir),
        Some("late") => late(&dir),
        _ => panic!("mcp probe N SEED | directed | ids N SEED | blank | sessions N SEED | update N SEED | swap N SEED | rust N SEED | pending | long N SEED | twice | late"),
    };
    std::fs::remove_dir_all(&dir).unwrap();
    println!("{} mismatches", bad);
    std::process::exit((bad > 0) as i32);
}

/// Vulti's helper, then at each update the other of the two: what one hands over the other reads.
const MIXED: &str = "mixed-mcp";

fn command(program: &str, exe: &Path, dir: &Path, socket: &Path) -> std::process::Command {
    let mut c = proc::command(exe, dir, socket);
    if program == "vulti-relay" {
        c.arg("mcp");
    }
    c
}

fn text(b: &[u8]) -> String {
    format!("{:.300}", String::from_utf8_lossy(b))
}

// ------------------------------------------------------- what is read of a line

/// RawJSON.swift, and PassingId of vulti-mcp, alone against their ports, over any bytes at all.
fn probe(dir: &Path, n: u64, seed: u64) -> usize {
    let mut r = Rng::new(seed);
    let (mut bad, mut left, mut found, mut cut, mut words, mut marks, mut alone) = (0, n, 0, 0, [0; 3], 0, 0);
    while left > 0 {
        let batch = left.min(50_000);
        left -= batch;
        let all: Vec<Vec<u8>> = (0..batch).map(|_| message(&mut r)).collect();
        let input: Vec<u8> = all.iter().flat_map(|m| [&(m.len() as u32).to_le_bytes()[..], m].concat()).collect();
        let ask = |program: &str| {
            let mut h = proc::Helper::start(&mut proc::command(&bin(program), dir, &dir.join("none")));
            assert!(h.send(&input));
            let e = h.end();
            assert_eq!(e.code, Some(0), "{program}");
            let lines: Vec<String> = String::from_utf8(e.out).unwrap().lines().map(String::from).collect();
            assert_eq!(lines.len(), all.len(), "{program}");
            lines
        };
        for ((m, s), b) in all.iter().zip(ask("swift-rawjson")).zip(ask("blood-probe")) {
            let w: Vec<&str> = s.split(' ').collect();
            found += (w[0] != "-") as usize;
            cut += (w[0] == "-" && w[1] != "-") as usize;
            (0..3).for_each(|i| words[i] += (w[4 + i] == "y") as usize);
            if s == b {
                continue;
            }
            // Swift's hasPrefix goes by characters as they are seen: a mark after "agent-" joins its last one.
            let v: Vec<&str> = b.split(' ').collect();
            if w[..5] == v[..5] && w[6] == v[6] && w[5] == "n" && joined(m) {
                marks += 1;
                continue;
            }
            // Foundation takes the byte A9 on its own for text, and no other byte that is no UTF-8.
            if w[..5] == v[..5] && w[6] == v[6] && w[5] == "y" && only_a9(m, w[3]) {
                alone += 1;
                continue;
            }
            bad += 1;
            if bad <= 10 {
                println!("DIFFERS {}\n  swift {s}\n  blood {b}", text(m));
            }
        }
    }
    println!("{n} messages: {found} with an id, {cut} more as it goes by, {} initialize, {} agent-, {} code-ask-status; {marks} with a mark joined to agent-, {alone} with A9 on its own after it", words[0], words[1], words[2]);
    bad
}

/// Whether the value at `at` ("from-to") is no UTF-8, and is without each A9 that stands alone.
fn only_a9(m: &[u8], at: &str) -> bool {
    let Some((from, to)) = at.split_once('-') else { return false };
    let mut rest = &m[from.parse::<usize>().unwrap()..to.parse::<usize>().unwrap()];
    let mut some = false;
    while let Err(e) = std::str::from_utf8(rest) {
        if rest[e.valid_up_to()] != 0xA9 {
            return false;
        }
        some = true;
        rest = &rest[e.valid_up_to() + 1..];
    }
    some
}

/// Whether its type is `agent-` and then a mark that joins what is before it.
fn joined(m: &[u8]) -> bool {
    let kind = vb_helpers::read_json(m).ok().and_then(|v| v.get("type").and_then(|t| t.as_str().map(String::from)));
    kind.is_some_and(|k| k.strip_prefix("agent-").and_then(|t| t.chars().next()).is_some_and(|c| !c.is_ascii()))
}

fn escaped(r: &mut Rng, s: &str) -> String {
    s.chars().map(|c| if r.chance(1, 4) { format!("\\u{:04x}", c as u32) } else { c.to_string() }).collect()
}

fn message(r: &mut Rng) -> Vec<u8> {
    let id = r.chance(5, 6).then(|| gen::json(r, 3));
    let mut m = gen::request(r, id);
    if r.chance(1, 3) {
        let word = *r.pick(&["agent-", "agent-fill", "agent", "code-ask-status", "code-ask-statu", "query"]);
        let tail = if r.chance(1, 3) { let t = gen::text(r); t[1..t.len() - 1].to_string() } else { String::new() };
        let kind = format!("{{\"{}\":\"{}{tail}\",", if r.chance(1, 5) { escaped(r, "type") } else { "type".into() }, if r.chance(1, 3) { escaped(r, word) } else { word.into() });
        m = m.replacen('{', &kind, 1);
    }
    match r.below(4) {
        0 | 1 => m.into_bytes(),
        2 => gen::damage(r, &m),
        _ => {
            let mut b = m.into_bytes();
            b.truncate(r.below(b.len() as u64 + 1) as usize);
            b
        }
    }
}

// ------------------------------------------------------------- without an app

/// What a helper with no app says to each line.
fn answers(program: &str, dir: &Path, lines: &[Vec<u8>]) -> Vec<Vec<u8>> {
    let mut h = proc::Helper::start(&mut command(program, &bin(program), dir, &dir.join("none.sock")));
    let mark = |i: usize| format!("{{\"jsonrpc\":\"2.0\",\"id\":\"marker {i}\"{DID_NOT_START}\n").into_bytes();
    let mut input = Vec::new();
    for (i, l) in lines.iter().enumerate() {
        input.extend_from_slice(l);
        input.extend_from_slice(format!("\n{{\"id\":\"marker {i}\"}}\n").as_bytes());
    }
    for part in input.chunks(50_001) {
        assert!(h.send(part));
    }
    let e = h.end();
    assert_eq!(e.code, Some(0), "{program}");
    let mut rest = &e.out[..];
    let all: Vec<Vec<u8>> = (0..lines.len())
        .map(|i| {
            let m = mark(i);
            let at = rest.windows(m.len()).position(|w| w == m).unwrap_or_else(|| panic!("{program}: no answer to marker {i}: {}", text(&lines[i])));
            let got = rest[..at].to_vec();
            rest = &rest[at + m.len()..];
            got
        })
        .collect();
    assert!(rest.is_empty(), "{program}: more than was asked");
    all
}

/// Whether an escape names half of a surrogate pair without its other half.
fn lone_half(l: &[u8]) -> bool {
    serde_json::from_slice::<&serde_json::value::RawValue>(l).is_ok() && vb_helpers::read_json(l).is_err_and(|e| e.to_string().contains("surrogate") || e.to_string().contains("hex escape"))
}

fn deeper_than(l: &[u8], most: usize) -> bool {
    let (mut now, mut deepest) = (0usize, 0);
    for b in l {
        match b {
            b'[' | b'{' => now += 1,
            b']' | b'}' => now = now.saturating_sub(1),
            _ => {}
        }
        deepest = deepest.max(now);
    }
    deepest > most
}

fn compare_ids(dir: &Path, lines: &[Vec<u8>], show: bool) -> usize {
    let (s, b) = (answers("swift-mcp", dir, lines), answers("blood-mcp", dir, lines));
    // A line that is no UTF-8 ends the Rust relay: it gets an empty one.
    let plain: Vec<Vec<u8>> = lines.iter().map(|l| if std::str::from_utf8(l).is_ok() { l.clone() } else { vec![] }).collect();
    let u = answers("vulti-relay", dir, &plain);
    let (mut bad, mut answered, mut rust, mut by_design, mut asked) = (0, 0, 0, [0; 3], 0);
    for i in 0..lines.len() {
        answered += !s[i].is_empty() as usize;
        if s[i] != b[i] {
            bad += 1;
            if show || bad <= 12 {
                println!("DIFFERS {}\n  swift {}\n  blood {}", text(&lines[i]), text(&s[i]), text(&b[i]));
            }
        }
        if plain[i].is_empty() {
            continue;
        }
        asked += 1;
        if u[i] == b[i] {
        } else if lone_half(&lines[i]) {
            by_design[0] += 1;
        } else if deeper_than(&lines[i], 512) {
            by_design[1] += 1;
        } else if lines[i].len() > MAX && serde_json::from_slice::<&serde_json::value::RawValue>(&lines[i]).is_err() && text(&u[i]).contains("\"id\":null,") {
            by_design[2] += 1;
        } else {
            rust += 1;
            if show || rust <= 12 {
                println!("DIFFERS FROM RUST {}\n  rust  {}\n  blood {}", text(&lines[i]), text(&u[i]), text(&b[i]));
            }
        }
    }
    println!(
        "{} lines without an app: {answered} answered, {bad} not as the Swift; {asked} of them to the Rust, {rust} not as it, but for {} with half a surrogate pair, {} over 512 deep and {} too long and broken",
        lines.len(), by_design[0], by_design[1], by_design[2]
    );
    bad + rust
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
        r#"{"id":1}"#, r#"{"id":"a"}"#, r#"{"id":null}"#, r#"{"id":null,"id":2}"#, r#"{"id":2,"id":null}"#, r#"{"id":1,"id":2}"#, r#"{"id":5,}"#, r#"{"id":[1,2,],}"#,
        r#"{,"id":5}"#, r#"{"id":5,,}"#, r#"{"id":[,]}"#, r#"{"id":[1,,2]}"#, r#"{"id":{}}"#, r#"{"id":{"a":[{"id":null}]}}"#, r#"[{"id":1}]"#,
        r#"{"id":[1 , 2 ,{ "a" : null } ] }"#, r#"{"id": [ ] }"#, r#"{"id": { } }"#, "{\"id\":[1,\r2]}", "{\"id\"\t:\t7\t}",
        r#"{"id":01}"#, r#"{"id":-0}"#, r#"{"id":-}"#, r#"{"id":1.}"#, r#"{"id":.5}"#, r#"{"id":+1}"#, r#"{"id":1.5e3}"#, r#"{"id":1E-2}"#, r#"{"id":1E+2}"#, r#"{"id":1.0}"#, r#"{"id":0.1000}"#,
        r#"{"id":1e}"#, r#"{"id":1e+}"#, r#"{"id":0.0}"#, r#"{"id":00}"#, r#"{"id":0e0}"#, r#"{"id":12345678901234567890123}"#, r#"{"id":-123456789012345678901234567890.5}"#,
        r#"{"id":1e308}"#, r#"{"id":4e-400}"#, r#"{"id":1e999}"#, r#"{"id":-1e999}"#, r#"{"id":[-1e999]}"#, r#"{"id":1,"x":1e999}"#, r#"{"id":1,"x":-1e999}"#,
        r#"{"id":"\ud800"}"#, r#"{"id":"\udc00"}"#, r#"{"id":"\ud83d\ude00"}"#, r#"{"id":1,"\ud800":2}"#,
        r#"{"id":"\ud83dx"}"#, r#"{"id":"\ud83d\n"}"#, r#"{"id":"\ud83d\u0041"}"#, r#"{"id":"\u00g0"}"#, r#"{"id":"\x"}"#, r#"{"id":"\/"}"#, r#"{"id":"/"}"#, r#"{"id":"\u00E9\u00e9é"}"#,
        r#"{"i\u0064":7}"#, r#"{"\u0069\u0064":7}"#, r#"{"id\u0000":7}"#, r#"{"id\u0022":7}"#, r#"{"ID":7}"#, r#"{"id":7}x"#, r#"{"id":7}}"#, r#"{"id":7"#, r#"{"id"}"#, r#"{"id":}"#, r#"{id:7}"#,
        r#"{"id":true}"#, r#"{"id":false}"#, r#"{"id":truex}"#, r#"{"id":tru}"#, r#"{"id":nul}"#, r#"{"id":nullx}"#, r#"{"id":NaN}"#, r#"{"id":'a'}"#, "{\"id\":\"\u{7f}\"}", "{\"id\":\"a\tb\"}",
        "\u{feff}{\"id\":7}", "\u{feff}\u{feff}{\"id\":7}", " \u{feff}{\"id\":7}", "{\u{feff}\"id\":7}", "\u{a0}{\"id\":7}", "\u{b}{\"id\":7}", "{\"id\":7}\0", "\0{\"id\":7}",
        "{\"id\":\"\u{fffd}\u{ffff}\u{10ffff}\"}", "null", "7", "\"id\"", "{}", "", " ", "/**/{\"id\":7}", "{\"id\":7}//", "{\"id\":7}\r", "{\"id\":7}\r\r", "{\"id\u{301}\":7}",
    ]
    .iter()
    .map(|s| s.as_bytes().to_vec())
    .collect();
    for raw in [
        &b"{\"id\":\"\xff\"}"[..], b"{\"id\":\"\xe2\x82\"}", b"{\"id\":\"\xf0\x9f\x98\"}", b"{\"id\":\"\xed\xa0\x80\"}", b"{\"id\":\"\xc0\x80\"}", b"{\"id\":\"\xf4\x90\x80\x80\"}",
        b"{\"id\":\"\xe0\x9f\xbf\xe1\x80\"}", b"\xff{\"id\":7}", b"{\"id\":7}\xff", b"\xef\xbb{\"id\":7}", b"{\"id\":7,\"x\":\"\xff\"}", b"{\"\xff\":1,\"id\":7}",
    ] {
        lines.push(raw.to_vec());
    }
    for n in [100, 126, 127, 128, 129, 509, 510, 511, 512, 513, 514, 600, 5000] {
        for (open, close) in [("[", "]"), ("{\"a\":", "}")] {
            lines.push(format!("{{\"id\":3,\"x\":{}1{}}}", open.repeat(n), close.repeat(n)).into_bytes());
            lines.push(format!("{{\"id\":{n},\"x\":{}[]{}}}", open.repeat(n - 1), close.repeat(n - 1)).into_bytes());
            lines.push(format!("{{\"id\":{}1{}}}", open.repeat(n), close.repeat(n)).into_bytes());
        }
    }
    // An id longer than any answer the Blood helper once kept.
    lines.push(format!("{{\"id\":\"{}\"}}", "i\\u00e9".repeat(100_000)).into_bytes());
    let mut bad = compare_ids(dir, &lines, true);
    // Sizes around the limit, and far past it, with and without an app; the id first or last.
    let mut sizes = 0;
    for n in [MAX - 1, MAX, MAX + 1, MAX + 2, MAX + 3, ROOM - 1, ROOM, ROOM + 1, ROOM + 2, 3 * MAX, 40 * MAX] {
        for (up, end) in [(true, "\n"), (false, "\n"), (true, "\r\n"), (true, "")] {
            for last in [false, true] {
                let (a, z) = if last { ("{\"x\":\"", "\",\"id\":\"sync-\"}") } else { ("{\"id\":\"sync-\",\"x\":\"", "\"}") };
                let mut input = format!("{a}{}{z}{end}", "a".repeat(n - a.len() - z.len())).into_bytes();
                if !end.is_empty() {
                    input.extend_from_slice(b"{\"id\":\"sync-after\"}\n");
                }
                sizes += 1;
                bad += pair(dir, "swift-mcp", 7, &[if up { Step::Up } else { Step::Down }, Step::Send(input)], &format!("{n} bytes, app {up}, ending {end:?}, id last {last}")).0;
            }
        }
    }
    println!("{sizes} cases of a size");
    bad
}

/// Lines past the limit with anything in them, whole and damaged: requests in which
/// one member is long, wherever it and the id are.
fn long(dir: &Path, n: u64, seed: u64) -> usize {
    let mut r = Rng::new(seed);
    let (mut bad, mut left) = (0, n);
    while left > 0 {
        let batch = left.min(50);
        left -= batch;
        let lines: Vec<Vec<u8>> = (0..batch)
            .map(|_| {
                let id = r.chance(9, 10).then(|| gen::json(&mut r, 2));
                let l = gen::request(&mut r, id);
                let l = if r.chance(1, 3) { gen::damage(&mut r, &l) } else { l.into_bytes() };
                let over = *r.pick(&[3, 1000, 1 << 16, 1 << 18]);
                let filler = vec![*r.pick(b"a ,"); MAX + 1 + r.below(over) as usize];
                // After the first brace, or before the last.
                let member = [&b"\"z\":\""[..], &filler, b"\""].concat();
                match (r.chance(1, 2), l.iter().position(|b| *b == b'{'), l.iter().rposition(|b| *b == b'}')) {
                    (true, Some(at), _) => [&l[..at + 1], &member, b",", &l[at + 1..]].concat(),
                    (_, _, Some(at)) => [&l[..at], b",", &member, &l[at..]].concat(),
                    _ => [&l[..], &member].concat(),
                }
            })
            .map(|l| l.into_iter().map(|b| if b == b'\n' { b' ' } else { b }).collect())
            .collect();
        bad += compare_ids(dir, &lines, false);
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
    for b in 0..=255u8 {
        input.extend_from_slice(&[b, b'\n', b' ', b, b'\r', b'\n']);
        n += 2;
    }
    println!("{n} lines of one character or byte");
    pair(dir, "swift-mcp", app::QUIET, &[Step::Up, Step::Send(input)], "blank lines").0
}

// ------------------------------------------------------------------- sessions

#[derive(Debug)]
enum Step {
    Up,
    Down,
    Send(Vec<u8>),
    /// Sends one line that has an id, and waits for what answers it.
    Sync(String),
    /// The helper's file is replaced by a new one.
    Replace,
    /// Set for the helper; only before all else.
    Env(&'static str, Vec<u8>),
}

struct Run {
    reached: Vec<Vec<u8>>,
    end: proc::Ended,
    /// Lines at which the app went away with the helper's file replaced.
    cuts: usize,
    /// Blank lines it took to have an answer.
    nudges: usize,
}

/// Another file in the place of the helper's, as an update leaves it.
fn replace(program: &str, exe: &Path) {
    let new = exe.with_extension("new");
    let size = |p: &Path| std::fs::metadata(p).unwrap().len();
    let next = match program {
        MIXED if size(exe) == size(&bin("swift-mcp")) => bin("blood-mcp"),
        MIXED => bin("swift-mcp"),
        _ => bin(program),
    };
    std::fs::copy(next, &new).unwrap();
    std::fs::rename(&new, exe).unwrap();
}

/// The app of a run. A frame with `cut-N.` in it is refused the first time, and
/// the helper's file is another one by then. For the Rust relay, which makes text
/// of every reply, `ascii` replies.
fn an_app(program: &str, seed: u64, exe: PathBuf, socket: &Path, cuts: Arc<AtomicUsize>, ascii: bool) -> App {
    let (cut, program) = (Mutex::new(HashSet::new()), program.to_string());
    App::with(socket, move |f| {
        if let Some(at) = f.windows(4).position(|w| w == b"cut-") {
            let name: Vec<u8> = f[at..].iter().copied().take_while(|b| *b != b'.').collect();
            if cut.lock().unwrap().insert(name) {
                replace(&program, &exe);
                cuts.fetch_add(1, Ordering::SeqCst);
                return Act::Close;
            }
        }
        let plain = |b: Vec<u8>| if ascii { b.into_iter().map(|b| if b.is_ascii() { b } else { b'x' }).collect() } else { b };
        match act(seed, f) {
            Act::Reply(b) if !b.starts_with(b"{\"echo\":") => Act::Reply(plain(b)),
            Act::Slowly(b, n) => Act::Slowly(plain(b), n),
            other => other,
        }
    })
}

fn run(program: &str, dir: &Path, seed: u64, steps: &[Step], ascii: bool) -> Run {
    let d = dir.join(&program[..1]);
    let _ = std::fs::remove_dir_all(&d);
    std::fs::create_dir_all(d.join("home")).unwrap();
    // A copy only where it is to be replaced: macOS looks at each new file first.
    let replaced = steps.iter().any(|s| match s {
        Step::Replace => true,
        Step::Send(b) => b.windows(4).any(|w| w == b"cut-"),
        _ => false,
    });
    let replaced = replaced || program == MIXED;
    let exe = if replaced { d.join("helper") } else { bin(program) };
    if replaced {
        std::fs::copy(bin(if program == MIXED { "swift-mcp" } else { program }), &exe).unwrap();
    }
    let socket = d.join("a");
    let cuts = Arc::new(AtomicUsize::new(0));
    let mut app = an_app(program, seed, exe.clone(), &socket, cuts.clone(), ascii);
    let mut up = false;
    let mut c = command(program, &exe, &d, &socket);
    for s in steps {
        if let Step::Env(k, v) = s {
            c.env(k, std::os::unix::ffi::OsStrExt::from_bytes(&v[..]) as &std::ffi::OsStr);
        }
    }
    if let Some(Step::Up) = steps.iter().find(|s| !matches!(s, Step::Env(..))) {
        app.start();
        up = true;
    }
    let mut h = proc::Helper::start(&mut c);
    let mut cut = Rng::new(seed);
    let mut nudges = 0;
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
            Step::Up | Step::Down | Step::Env(..) => {}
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
                // None should wait for the client here (`twice`); a blank line would wake it, and is counted as wrong.
                // Twenty seconds first: macOS looks at each new file, which takes its time.
                while replaced && !h.came(id.as_bytes(), from, 20_000) {
                    nudges += 1;
                    assert!(nudges < 60 && h.send(b" \n"), "{program}: no {id}");
                }
                h.wait_for(id.as_bytes(), from);
            }
            // Its start-up reads its own stamp first: after a line that was answered.
            Step::Replace => replace(program, &exe),
        }
    }
    let end = h.end();
    Run { reached: app.finish(), end, cuts: cuts.load(Ordering::SeqCst), nudges }
}

/// Differences shown so far.
static SHOWN: AtomicUsize = AtomicUsize::new(0);

/// The original `other` and the Blood through the same steps, and what the Blood did.
fn pair(dir: &Path, other: &str, seed: u64, steps: &[Step], what: &str) -> (usize, Run) {
    let (bad, _, b) = both(dir, other, "blood-mcp", seed, steps, what);
    (bad, b)
}

fn both(dir: &Path, other: &str, subject: &str, seed: u64, steps: &[Step], what: &str) -> (usize, Run, Run) {
    let ascii = other == "vulti-relay";
    let (s, b) = (run(other, dir, seed, steps, ascii), run(subject, dir, seed, steps, ascii));
    let same = [s.reached == b.reached, s.end.out == b.end.out, s.end.code == b.end.code && s.end.code == Some(0), s.cuts == b.cuts];
    if same == [true; 4] {
        return (0, s, b);
    }
    let k = SHOWN.fetch_add(1, Ordering::Relaxed);
    println!(
        "DIFFERS {what}: socket {} stdout {} exit {} cuts {}: connections {} and {}, stdout {} and {} bytes, exits {:?} {:?}, cuts {} {}",
        same[0], same[1], same[2], same[3], s.reached.len(), b.reached.len(), s.end.out.len(), b.end.out.len(), s.end.code, b.end.code, s.cuts, b.cuts
    );
    if !same[1] && k < 3 {
        for (x, y) in s.end.out.split(|c| *c == b'\n').zip(b.end.out.split(|c| *c == b'\n')).filter(|(x, y)| x != y).take(2) {
            println!("  {other} {:.200}\n  blood {:.200}", text(x), text(y));
        }
    }
    (1, s, b)
}

fn sync(r: &mut Rng) -> Step {
    loop {
        // One that is JSON: only that is sure of an answer.
        let l = gen::request(r, Some("\"SYNC\"".into()));
        if serde_json::from_str::<&serde_json::value::RawValue>(&l).is_ok() {
            return Step::Sync(l + "\n");
        }
    }
}

#[derive(Clone, Copy, PartialEq)]
enum Kind {
    /// Against the Swift: any bytes, any size.
    Plain,
    /// The same, with updates between the bursts and in them.
    Update,
    /// The same, the Swift alone against the Swift and the Blood by turns.
    Swap,
    /// Against the Rust: UTF-8, no line both over the limit and broken, no update.
    Rust,
}

/// Over 1 MiB: with its id near the start, far from it, null, or none.
fn too_long(r: &mut Rng, broken: bool) -> Vec<u8> {
    let over = *r.pick(&[3, 1 << 16, 1 << 17, 2 << 20]);
    let n = MAX + 1 + r.below(over) as usize;
    let id = gen::json(r, 1);
    let (a, z) = match r.below(5) {
        0 => ("{\"x\":\"".into(), "\"}".into()),
        1 => ("{\"x\":\"".into(), format!("\",\"id\":{id}}}")),
        2 => (format!("{{\"params\":{{\"id\":{id}}},\"x\":\""), "\"}".into()),
        // Ends as nothing does.
        3 if broken => (format!("{{\"id\":{id},\"x\":\""), String::new()),
        _ => (format!("{{\"id\":{id},\"x\":\""), "\"}".into()),
    };
    [a.as_bytes(), &vec![b'a'; n.saturating_sub(a.len() + z.len())], z.as_bytes()].concat()
}

fn a_line(r: &mut Rng, kind: Kind) -> Vec<u8> {
    let id = r.chance(2, 3).then(|| gen::json(r, 1));
    let l = gen::request(r, id);
    match r.below(12) {
        0 => {
            let b = gen::damage(r, &l);
            if kind == Kind::Rust && std::str::from_utf8(&b).is_err() { l.into_bytes() } else { b }
        }
        1 => ["", " ", "\t \t", "\r", if kind == Kind::Rust { "" } else { "\u{3000}" }][r.below(5) as usize].into(),
        2 if r.chance(1, 6) => {
            let mut b = l.trim_end().trim_end_matches('}').as_bytes().to_vec();
            b.extend(b" ".repeat((MAX - b.len().min(MAX) - 1).saturating_sub(r.below(200) as usize)));
            b.push(b'}');
            b
        }
        3 if r.chance(1, 4) => too_long(r, kind != Kind::Rust),
        _ => l.into_bytes(),
    }
}

fn sessions(dir: &Path, n: u64, seed: u64, kind: Kind) -> usize {
    let only: Option<u64> = std::env::var("VB_ONLY").ok().map(|s| s.parse().unwrap());
    let (mut bad, mut frames, mut conns, mut errors, mut large, mut changed, mut cuts, mut lines) = (0, 0, 0, 0, 0, 0, 0, 0);
    let mut nudges = [0; 2];
    let updates = matches!(kind, Kind::Update | Kind::Swap);
    for k in 0..n {
        if only.is_some_and(|o| o != k) {
            continue;
        }
        let mut r = Rng::new(vb_helpers::hash(seed, &k.to_le_bytes()));
        let mut steps = vec![if r.chance(4, 5) { Step::Up } else { Step::Down }];
        for i in 0..r.range(1, 10) {
            let mut b = Vec::new();
            for j in 0..r.below(if updates { 30 } else { 12 }) {
                lines += 1;
                let mut l = a_line(&mut r, kind);
                if updates && r.chance(1, 8) {
                    let id = Some(format!("\"cut-{i}-{j}.\""));
                    l = gen::request(&mut r, id).into_bytes();
                    if r.chance(1, 6) {
                        // Long enough to fill the socket it is handed over in.
                        l = [&l[..], &vec![b' '; r.below((MAX - l.len()) as u64) as usize]].concat();
                    }
                }
                b.extend(l);
                b.extend(if r.chance(1, 8) { &b"\r\n"[..] } else { b"\n" });
            }
            steps.push(Step::Send(b));
            steps.push(sync(&mut r));
            if r.chance(1, 3) {
                steps.push(if r.chance(1, 2) { Step::Up } else { Step::Down });
            }
            if updates && r.chance(1, 3) {
                steps.push(Step::Replace);
            }
        }
        if r.chance(1, 4) {
            // The last line without a line break.
            let l = gen::request(&mut r, Some("\"last\"".into()));
            steps.push(Step::Send(l.trim_end().into()));
        }
        if std::env::var("VB_STEPS").is_ok() {
            println!("session {k}");
        }
        let (differs, s, b) = both(dir, if kind == Kind::Rust { "vulti-relay" } else { "swift-mcp" }, if kind == Kind::Swap { MIXED } else { "blood-mcp" }, seed ^ k, &steps, &format!("session {k}"));
        bad += differs;
        conns += b.reached.len();
        cuts += b.cuts;
        nudges = [nudges[0] + s.nudges, nudges[1] + b.nudges];
        for l in b.end.out.split(|c| *c == b'\n') {
            errors += l.ends_with(b"\"The Vulti app closed\"}}") as usize + l.ends_with(b"\"The Vulti app did not start\"}}") as usize;
            large += l.ends_with(b"\"Message too large: 1 MiB at most\"}}") as usize;
            changed += (l == LIST_CHANGED) as usize;
        }
        for c in &b.reached {
            let mut at = 0;
            while at + 4 <= c.len() {
                at += 4 + u32::from_le_bytes(c[at..at + 4].try_into().unwrap()) as usize;
                frames += 1;
            }
        }
    }
    println!("{n} sessions, {lines} lines and the syncs: {conns} connections, {frames} frames, {errors} errors, {large} too large, {changed} list_changed, {cuts} updates in a burst");
    if updates {
        println!("blank lines it took to wake them: Swift {}, the other {}", nudges[0], nudges[1]);
        bad += nudges[0] + nudges[1];
    }
    bad
}

/// What a helper before this one may have left in the environment.
fn pending(dir: &Path) -> usize {
    let (p, s, h) = ("VULTI_MCP_PENDING", "VULTI_MCP_SEEN", "VULTI_MCP_HANDOVER");
    let after = || Step::Send(b"{\"id\":\"sync-901\"}\n".to_vec());
    let seen = || Step::Env(s, b"1".to_vec());
    let long = |n: usize| format!("{{\"id\":\"sync-900\",\"x\":\"{}\"}}", "y".repeat(n)).into_bytes();
    let mut cases: Vec<(String, Vec<Step>)> = vec![];
    for (what, line) in [
        ("a request", b"{\"id\":\"sync-900\"}".to_vec()), ("nothing", vec![]), ("no JSON", b"x".to_vec()), ("a notification", b"{\"method\":\"n\"}".to_vec()),
        ("not UTF-8", b"{\"id\":\"sync-900\",\"x\":\"\xff\"}".to_vec()), ("two lines", b"{\"id\":\"sync-1\"}\n{\"id\":\"sync-2\"}".to_vec()), ("long", long(300_000)), ("initialize", b"{\"id\":\"sync-1\",\"method\":\"initialize\"}".to_vec()),
    ] {
        for up in [true, false] {
            for with in [true, false] {
                let mut steps = vec![Step::Env(p, line.clone())];
                if with {
                    steps.push(seen());
                }
                steps.extend([if up { Step::Up } else { Step::Down }, after()]);
                cases.push((format!("{what}, app {up}, seen {with}"), steps));
            }
        }
    }
    for v in ["", "x", "0", "1", "2", "-1", "99", "2147483648", " 5"] {
        cases.push((format!("handover {v:?}"), vec![Step::Env(h, v.into()), seen(), Step::Up, after()]));
    }
    cases.push(("seen alone".into(), vec![seen(), Step::Up, after()]));
    cases.push(("all three".into(), vec![Step::Env(p, long(9)), Step::Env(h, "77".into()), seen(), Step::Up, after()]));
    println!("{} environments", cases.len());
    cases.iter().map(|(what, steps)| pair(dir, "swift-mcp", 1, steps, what).0).sum()
}

// ------------------------------------------- where the Swift once hung, or answered by timing

/// One request, and an update twice before it is answered: neither helper waits
/// for the client to say more.
fn twice(dir: &Path) -> usize {
    let mut bad = 0;
    for program in ["swift-mcp", "blood-mcp"] {
        let d = dir.join(&program[..1]);
        std::fs::create_dir_all(d.join("home")).unwrap();
        let (exe, socket) = (d.join("helper"), d.join("a"));
        std::fs::copy(bin(program), &exe).unwrap();
        let (met, at, name) = (AtomicUsize::new(0), exe.clone(), program.to_string());
        let mut app = App::with(&socket, move |f| {
            if met.fetch_add(1, Ordering::SeqCst) < 2 {
                replace(&name, &at);
                return Act::Close;
            }
            Act::Reply(f.to_vec())
        });
        app.start();
        let mut h = proc::Helper::start(&mut command(program, &exe, &d, &socket));
        h.send(b"{\"id\":1}\n");
        let began = std::time::Instant::now();
        while h.out_len() == 0 && began.elapsed().as_secs() < 8 {
            std::thread::sleep(std::time::Duration::from_millis(5));
        }
        let alone = h.out_len() > 0;
        h.send(b"{\"id\":2}\n");
        let out = h.end().out;
        app.finish();
        println!("{program}: answered while the client waits: {alone}; after its next line: {:?}", String::from_utf8_lossy(&out).replace('\n', " "));
        let whole = out.starts_with(b"{\"id\":1}\n") && out.ends_with(b"{\"id\":2}\n");
        bad += (!alone || !whole) as usize;
    }
    bad
}

/// The id at the end of a line a little over 1 MiB, the line written in one piece
/// or in two: found every time.
fn late(dir: &Path) -> usize {
    let mut bad = 0;
    let (a, z) = ("{\"x\":\"", "\",\"id\":7}");
    for program in ["swift-mcp", "blood-mcp"] {
        let mut seen = std::collections::BTreeMap::<String, usize>::new();
        for pause in [false, true] {
            for _ in 0..20 {
                let line = format!("{a}{}{z}\n", "a".repeat(MAX + 1000 - a.len() - z.len())).into_bytes();
                let mut h = proc::Helper::start(&mut command(program, &bin(program), dir, &dir.join("none.sock")));
                let cut = MAX + 500;
                h.send(&line[..cut]);
                if pause {
                    std::thread::sleep(std::time::Duration::from_millis(40));
                }
                h.send(&line[cut..]);
                let out = h.end().out;
                let id = if out.starts_with(b"{\"jsonrpc\":\"2.0\",\"id\":7,") { "found" } else { "null" };
                *seen.entry(format!("{} {id}", if pause { "a pause in it:" } else { "none:" })).or_default() += 1;
            }
        }
        println!("{program}: {seen:?}");
        bad += seen.keys().any(|k| k.ends_with("null")) as usize;
    }
    bad
}
