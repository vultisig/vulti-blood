//! The browser's native-messaging host in Blood: against
//! apple/NativeHost/main.swift as it is, byte for byte; against `vulti-relay`
//! where Vulti's two agree by design; and, with crates/vulti-host as it is for
//! the app behind it, against that host spoken to directly.
//!   host sessions N SEED | rust N SEED | sizes | dev-host N SEED | launch
use serde_json::json;
use std::io::{Read, Write};
use std::path::Path;
use std::sync::Mutex;
use vb_helpers::{
    app::{act, Act, App, MAX},
    bin, gen, proc, scratch,
};
use vb_kit::Rng;

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let n = |i: usize, or: u64| a.get(i).map_or(or, |s| s.parse().expect("a number"));
    let dir = scratch("h");
    let bad = match a.get(1).map(String::as_str) {
        Some("sessions") => sessions(&dir, n(2, 300), n(3, 1), "swift-host"),
        Some("rust") => sessions(&dir, n(2, 300), n(3, 1), "vulti-relay"),
        Some("sizes") => sizes(&dir),
        Some("dev-host") => dev_host(&dir, n(2, 200), n(3, 1)),
        Some("launch") => launch(&dir),
        _ => panic!("host sessions N SEED | rust N SEED | sizes | dev-host N SEED | launch"),
    };
    std::fs::remove_dir_all(&dir).unwrap();
    println!("{bad} mismatches");
    std::process::exit((bad > 0) as i32);
}

fn framed(b: &[u8]) -> Vec<u8> {
    [&(b.len() as u32).to_ne_bytes()[..], b].concat()
}

/// The whole frames of a stream.
fn frames(mut b: &[u8]) -> Vec<&[u8]> {
    let mut all = vec![];
    while b.len() >= 4 {
        let n = u32::from_ne_bytes(b[..4].try_into().unwrap()) as usize;
        if b.len() < 4 + n {
            break;
        }
        all.push(&b[4..4 + n]);
        b = &b[4 + n..];
    }
    all
}

enum Step {
    Up,
    Down,
    /// Bytes in; then waits until this many frames have come out in all.
    Send(Vec<u8>, usize),
}

fn run(program: &str, dir: &Path, seed: u64, steps: &[Step]) -> (Vec<Vec<u8>>, proc::Ended) {
    let d = dir.join(&program[..1]);
    let _ = std::fs::remove_dir_all(&d);
    std::fs::create_dir_all(d.join("home")).unwrap();
    let mut app = App::new(&d.join("a"), seed);
    let mut h = proc::Helper::start(&mut proc::command(&bin(program), &d, &d.join("a")));
    let mut up = false;
    let mut cut = Rng::new(seed);
    for s in steps {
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
            Step::Send(b, want) => {
                let mut rest = &b[..];
                while !rest.is_empty() {
                    let most = if cut.chance(1, 2) { 200 } else { 100_000 };
                    let n = (1 + cut.below(most) as usize).min(rest.len());
                    // After a frame that ends it the host no longer reads.
                    if !h.send(&rest[..n]) {
                        break;
                    }
                    rest = &rest[n..];
                }
                h.wait_out(|o| frames(o).len() >= *want, "frames");
            }
        }
    }
    let end = h.end();
    (app.finish(), end)
}

/// How often each of the host's own words came from the Blood.
static WORDS: Mutex<[usize; 3]> = Mutex::new([0; 3]);

fn pair(dir: &Path, other: &str, seed: u64, steps: &[Step], what: &str) -> usize {
    let (s, b) = (run(other, dir, seed, steps), run("blood-native_host", dir, seed, steps));
    for f in frames(&b.1.out) {
        for (n, w) in WORDS.lock().unwrap().iter_mut().zip(["Vulti app did not start", "Vulti app closed", "Message too large"]) {
            *n += (f == format!("{{\"ok\":false,\"error\":\"{w}\"}}").as_bytes()) as usize;
        }
    }
    let same = [s.0 == b.0, s.1.out == b.1.out, s.1.code == b.1.code && b.1.code == Some(0)];
    if same != [true; 3] {
        println!("DIFFERS {what}: socket {} stdout {} exit {}: {} and {} connections, {} and {} bytes out", same[0], same[1], same[2], s.0.len(), b.0.len(), s.1.out.len(), b.1.out.len());
    }
    (same != [true; 3]) as usize
}

/// One message; with `long`, some are past the limit.
fn message(r: &mut Rng, long: bool) -> Vec<u8> {
    match r.below(10) {
        0 => vec![],
        1 => {
            let n = r.below(5000) as usize;
            r.bytes(n)
        }
        2 if r.chance(1, 4) => {
            let n = MAX - r.below(3) as usize;
            r.bytes(n)
        }
        3 if long && r.chance(1, 5) => {
            let over = *r.pick(&[3, 1 << 16, 3 << 20]);
            vec![b'l'; MAX + 1 + r.below(over) as usize]
        }
        3 => {
            let j = gen::json(r, 3);
            gen::damage(r, &j)
        }
        _ => gen::json(r, 4).into_bytes(),
    }
}

fn sessions(dir: &Path, n: u64, seed: u64, other: &str) -> usize {
    let (mut bad, mut messages, mut ends) = (0, 0, [0; 4]);
    for k in 0..n {
        let mut r = Rng::new(vb_helpers::hash(seed, &k.to_le_bytes()));
        let mut steps = vec![if r.chance(4, 5) { Step::Up } else { Step::Down }];
        let mut want = 0;
        for _ in 0..r.range(1, 8) {
            let mut b = vec![];
            for _ in 0..r.below(12) {
                b.extend(framed(&message(&mut r, other == "swift-host")));
                want += 1;
            }
            messages = messages + frames(&b).len();
            steps.push(Step::Send(b, want));
            if r.chance(1, 3) {
                steps.push(if r.chance(1, 2) { Step::Up } else { Step::Down });
            }
        }
        // How the browser's end stops.
        let how = r.below(4) as usize;
        ends[how] += 1;
        let after = framed(b"{\"type\":\"status\"}");
        let last = match how {
            0 => vec![],
            // Longer than what comes; or, past 64 MiB, no frame at all.
            1 => [&(MAX as u32 + 1 + (r.next_u64() as u32 >> r.range(0, 11)).min(u32::MAX - MAX as u32 - 1)).to_ne_bytes()[..], &after].concat(),
            2 => vec![1; r.range(1, 3) as usize],
            _ => [&100u32.to_ne_bytes()[..], &vec![b'x'; r.below(100) as usize]].concat(),
        };
        steps.push(Step::Send(last, want));
        bad += pair(dir, other, seed ^ k, &steps, &format!("session {k}"));
    }
    println!("{n} sessions, {messages} messages; ended by EOF {}, too long {}, a cut length {}, a cut message {}; {}", ends[0], ends[1], ends[2], ends[3], words());
    bad
}

fn words() -> String {
    let [a, b, c] = *WORDS.lock().unwrap();
    format!("the Blood said \"did not start\" {a} times, \"closed\" {b}, \"too large\" {c}")
}

/// Both ways at the limit and past it.
fn sizes(dir: &Path) -> usize {
    let mut bad = 0;
    let all = [0, 1, MAX - 1, MAX, MAX + 1, MAX + 2, 2 * MAX, 2 * MAX + 1, 64 << 20, (64 << 20) + 1];
    for n in all {
        // The browser's message; one past the limit is refused, and past 64 MiB ends the host.
        let mut b = framed(&vec![b'q'; n]);
        b.extend(framed(b"\"sync-\""));
        let want = if n <= 64 << 20 { 2 } else { 0 };
        bad += pair(dir, "swift-host", 5, &[Step::Up, Step::Send(b, want)], &format!("a message of {n}"));
    }
    // The app's: act() answers some frames past the limit.
    let claims = |f: &[u8]| matches!(act(9, f), Act::Broken(n, _) if n as usize > MAX);
    let ask: Vec<Vec<u8>> = (0..4000u32).map(|i| i.to_string().into_bytes()).filter(|f| claims(f)).take(40).collect();
    let b: Vec<u8> = ask.iter().flat_map(|f| framed(f)).collect();
    bad += pair(dir, "swift-host", 9, &[Step::Up, Step::Send(b, ask.len())], "replies past the limit");
    println!("{} message sizes, {} replies past the limit; {}", all.len(), ask.len(), words());
    bad
}

/// crates/vulti-host, the development host that is the browser's peer and the
/// vault in one, with a home and a folder of its own.
struct DevHost(std::process::Child);

impl DevHost {
    fn start(dir: &Path) -> DevHost {
        std::fs::create_dir_all(dir.join("dev")).unwrap();
        std::fs::create_dir_all(dir.join("home")).unwrap();
        let mut c = std::process::Command::new(bin("vulti-host"));
        c.env_clear().env("HOME", dir.join("home")).env("VULTI_DEV_DIR", dir.join("dev")).current_dir(dir);
        DevHost(c.stdin(std::process::Stdio::piped()).stdout(std::process::Stdio::piped()).spawn().unwrap())
    }
    fn ask(&mut self, m: &[u8]) -> Vec<u8> {
        self.0.stdin.as_mut().unwrap().write_all(&framed(m)).unwrap();
        let out = self.0.stdout.as_mut().unwrap();
        let mut n = [0; 4];
        out.read_exact(&mut n).unwrap();
        let mut b = vec![0; u32::from_ne_bytes(n) as usize];
        out.read_exact(&mut b).unwrap();
        b
    }
}

impl Drop for DevHost {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

/// Browser, Blood host, the dev host as the app, against browser, dev host.
fn dev_host(dir: &Path, n: u64, seed: u64) -> usize {
    let (behind, alone) = (dir.join("behind"), dir.join("alone"));
    let app = Mutex::new(DevHost::start(&behind));
    let mut direct = DevHost::start(&alone);
    let d = dir.join("b");
    std::fs::create_dir_all(d.join("home")).unwrap();
    let mut fake = App::with(&d.join("a"), move |f| Act::Reply(app.lock().unwrap().ask(f)));
    fake.start();
    let mut h = proc::Helper::start(&mut proc::command(&bin("blood-native_host"), &d, &d.join("a")));
    let mut r = Rng::new(seed);
    let (mut bad, mut at, mut saved, mut filled) = (0, 0, 0, 0);
    for _ in 0..n {
        let site = ["a.example", "b.example", "https://C.example/x", "", "not a host "][r.below(5) as usize];
        let m = match r.below(8) {
            0 => json!({"type": "status"}).to_string().into_bytes(),
            1..=3 => json!({"type": "query", "host": site}).to_string().into_bytes(),
            4 | 5 => {
                let made: String = (0..r.below(40)).map(|_| r.range(33, 126) as u8 as char).collect();
                json!({"type": "save", "host": site, "username": format!("u{}", r.below(4)), "password": made}).to_string().into_bytes()
            }
            6 => gen::json(&mut r, 3).into_bytes(),
            _ => {
                let j = json!({"type": "query", "host": site}).to_string();
                gen::damage(&mut r, &j)
            }
        };
        let want = framed(&direct.ask(&m));
        assert!(h.send(&framed(&m)));
        h.wait_len(at + want.len());
        let got = h.out_from(at);
        at += got.len();
        bad += (got != want) as usize;
        saved += (m.starts_with(b"{\"host\"") && want[4..] == b"{\"ok\":true}"[..]) as usize;
        filled += want.windows(10).any(|w| w == b"\"password\"") as usize;
    }
    let e = h.end();
    bad += (e.code != Some(0) || e.out.len() != at) as usize;
    println!("{n} messages to the dev host, through the Blood host and directly: {saved} saves, {filled} replies with logins");
    bad
}

/// What starts the app, watched, with a script in place of `/usr/bin/open`: only a helper inside `<x>.app/Contents/MacOS` asks
/// for its app, never for an agent's fill, and then waits for the socket.
fn launch(dir: &Path) -> usize {
    let mut bad = 0;
    let cases: [(&str, &str, bool, &str, bool); 10] = [
        ("blood-native_host", "X.app/Contents/MacOS", true, r#"{"type":"status"}"#, true),
        ("blood-native_host", "X.app/Contents/MacOS", true, "no json", true),
        ("blood-native_host", "X.app/Contents/MacOS", true, r#"{"type":"agent-fill","host":"a.example"}"#, false),
        ("blood-native_host", "X.app/Contents/MacOS", true, r#"{"x":1, "type" : "code-ask-status"}"#, false),
        ("blood-native_host", "X.app/Contents/MacOS", true, r#"{"type":"agent-sites","hosts":["a.example"]}"#, false),
        ("blood-native_host", "X.app/Contents/MacOS", false, r#"{"type":"status"}"#, true),
        ("blood-native_host", "X/Contents/MacOS", true, r#"{"type":"status"}"#, false),
        ("blood-mcp", "X.app/Contents/MacOS", true, r#"{"id":"sync-1"}"#, true),
        ("blood-mcp", "X.app/Contents/MacOS", false, r#"{"id":"sync-1"}"#, true),
        ("blood-mcp", "bin", true, r#"{"id":"sync-1"}"#, false),
    ];
    for (i, (program, place, comes, line, asks)) in cases.into_iter().enumerate() {
        let d = dir.join(i.to_string());
        let at = d.join(place);
        std::fs::create_dir_all(&at).unwrap();
        std::fs::create_dir_all(d.join("home")).unwrap();
        let exe = at.join("helper");
        std::fs::copy(bin(program), &exe).unwrap();
        let (log, open) = (d.join("opened"), d.join("open"));
        std::fs::write(&open, format!("#!/bin/sh\necho \"$*\" > '{}'\n", log.display())).unwrap();
        std::fs::set_permissions(&open, std::os::unix::fs::PermissionsExt::from_mode(0o755)).unwrap();
        let mut app = App::new(&d.join("a"), 1);
        let mut c = proc::command(&exe, &d, &d.join("a"));
        c.env("VULTI_HELPER_OPEN", &open);
        let mut h = proc::Helper::start(&mut c);
        let mcp = program.ends_with("mcp");
        h.send(&if mcp { format!("{line}\n").into_bytes() } else { framed(line.as_bytes()) });
        let began = std::time::Instant::now();
        if asks {
            while std::fs::read(&log).unwrap_or_default().is_empty() && began.elapsed().as_secs() < 5 {
                std::thread::sleep(std::time::Duration::from_millis(5));
            }
            if comes {
                std::thread::sleep(std::time::Duration::from_millis(500));
                app.start();
            }
        }
        h.wait_out(|o| o.len() > 4, "a reply");
        let took = began.elapsed();
        let out = String::from_utf8_lossy(&h.end().out).into_owned();
        let noted = std::fs::read_to_string(&log).unwrap_or_default();
        let real = std::fs::canonicalize(&d).unwrap();
        let want = if asks { format!("-g {}\n", real.join("X.app").display()) } else { String::new() };
        let failed = out.contains("did not start");
        let ok = noted == want && failed == !(asks && comes) && (!asks || comes || (19..23).contains(&took.as_secs()));
        println!("{program} in {place}, {line}: asked for the app {}, {} after {} ms", !noted.is_empty(), if failed { "not reached" } else { "reached" }, took.as_millis());
        bad += !ok as usize;
    }
    bad
}
