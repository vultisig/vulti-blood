//! The Blood vulti-agent against the Kotlin, over one fake core (../core.rs):
//!   agent words              ../../blood/helpers/agent/words.blood, from the Kotlin's replies
//!   agent steps SESSIONS SEED
//!   agent serve CORE DIR     the Blood agent as a program, on stdin and stdout
//!   agent bench              start-up and memory of both, median of 9
//!   agent wipe               where a secret still lies in each program after its call
//!   agent live               both as programs: waits, cancelling, the end of input
use std::path::Path;
use std::sync::{Arc, Mutex};
use vb_helpers::{agent, core::World, same_json};
use vb_kit::Rng;

const NAME: &str = "Bot \"7\"";

#[cfg(blood_agent)]
mod blood {
    use std::cell::RefCell;
    use std::sync::Mutex;
    use vb_helpers::{agent::Shared, core::VERSION};
    extern "C" {
        fn vb_agent_run(dir: *const u8, dn: u64, name: *const u8, nn: u64, version: *const u8, vn: u64) -> i32;
        fn vb_agent_serve(dir: *const u8, dn: u64, name: *const u8, nn: u64, version: *const u8, vn: u64, input: i32, output: i32) -> i32;
        fn blood_last_trap_msg() -> *const std::ffi::c_char;
    }
    pub static WORLD: Mutex<Option<Shared>> = Mutex::new(None);
    /// For the program: its core is at a socket.
    static CORE: Mutex<Option<std::os::unix::net::UnixStream>> = Mutex::new(None);
    thread_local!(static ANSWER: RefCell<Vec<u8>> = const { RefCell::new(vec![]) });

    /// # Safety
    /// The Blood side gives a slice.
    #[no_mangle]
    pub unsafe extern "C" fn vh_agent_call(request: *const u8, n: u64) -> i64 {
        let call = unsafe { std::slice::from_raw_parts(request, n as usize) };
        let mut core = CORE.lock().unwrap();
        let a = match core.as_mut() {
            Some(s) => vb_helpers::agent::call(s, call),
            None => {
                let w = WORLD.lock().unwrap().clone().expect("a world");
                let a = w.lock().unwrap().frame(call);
                a
            }
        };
        ANSWER.with(|x| {
            *x.borrow_mut() = a;
            x.borrow().len() as i64
        })
    }

    /// # Safety
    /// The Blood side gives a slice with the room the call before said.
    #[no_mangle]
    pub unsafe extern "C" fn vh_agent_take(out: *mut u8, cap: u64) {
        ANSWER.with(|x| {
            let mut a = x.borrow_mut();
            assert!(a.len() as u64 <= cap);
            unsafe { std::ptr::copy_nonoverlapping(a.as_ptr(), out, a.len()) };
            a.fill(0);
        });
    }

    pub fn serve(core: &str, dir: &str, name: &str) -> bool {
        *CORE.lock().unwrap() = Some(std::os::unix::net::UnixStream::connect(core).expect("the core's socket"));
        let v = VERSION;
        unsafe { vb_agent_serve(dir.as_ptr(), dir.len() as u64, name.as_ptr(), name.len() as u64, v.as_ptr(), v.len() as u64, 0, 1) == 1 }
    }

    /// One agent in `dir` for as long as the world's script goes on.
    pub fn run(w: &Shared, dir: &str, name: &str) -> Result<(), String> {
        *WORLD.lock().unwrap() = Some(w.clone());
        let v = VERSION;
        let ok = unsafe { vb_agent_run(dir.as_ptr(), dir.len() as u64, name.as_ptr(), name.len() as u64, v.as_ptr(), v.len() as u64) };
        if ok == 1 {
            return Ok(());
        }
        Err(unsafe { std::ffi::CStr::from_ptr(blood_last_trap_msg()) }.to_string_lossy().into())
    }
}

/// What the server says of itself and its tools, as the Kotlin writes it.
fn words(kt: &mut agent::Kotlin) -> String {
    let mut ask = |m: &str| String::from_utf8(kt.line(format!("{{\"id\":1,\"method\":\"{m}\"}}").as_bytes()).unwrap()).unwrap();
    let hello: serde_json::Value = serde_json::from_str(&ask("initialize")).unwrap();
    let list = ask("tools/list");
    let list = list.split_once("\"tools\":[").unwrap().1.strip_suffix("]}}").unwrap();
    let lit = |s: &str| format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\"").replace('$', "\\$"));
    let mut out = String::from(
        "// The server's instructions and its tools, word for word as AgentMcp.kt has\n// them: written by `agent words` (harness/helpers) from its replies.\nnamespace agent\n\n",
    );
    out += "const VERSIONS: [str; 3] = [\"2025-06-18\", \"2025-03-26\", \"2024-11-05\"]\n\n";
    out += &format!("const INSTRUCTIONS: str = {}\n\n", lit(hello["result"]["instructions"].as_str().unwrap()));
    let tools: Vec<String> = list.split(",{\"name\":\"vulti_").enumerate().map(|(i, t)| if i == 0 { t.into() } else { format!("{{\"name\":\"vulti_{t}") }).collect();
    out += &format!("const TOOLS: [str; {}] = [\n", tools.len());
    for t in tools {
        serde_json::from_str::<serde_json::Value>(&t).expect("a tool");
        out += &format!("    {},\n", lit(&t));
    }
    out + "]\n"
}

/// A line, and what came of it.
struct Step {
    line: String,
    reply: Option<Vec<u8>>,
    trace: Vec<String>,
    files: [Option<Vec<u8>>; 2],
    /// Secrets in the reply that it may not show.
    leaks: usize,
    shown: usize,
}

/// One session's lines, for a world: the same for equal worlds. In parts: the
/// agent starts anew for each.
struct Script {
    r: Rng,
    left: u64,
    dir: std::path::PathBuf,
    open: Option<(String, Vec<String>)>,
    steps: Vec<Step>,
}

/// Each made-up secret's mark and its 12 hex digits (a random password may hold the mark alone).
fn secrets(b: &[u8]) -> Vec<&[u8]> {
    b.windows(16).filter(|w| (w.starts_with(b"pw~") || w.starts_with(b"pp~")) && w[3..15].iter().all(u8::is_ascii_hexdigit)).map(|w| &w[..15]).collect()
}

impl Script {
    fn next(&mut self, w: &mut World) -> Option<Vec<u8>> {
        if let Some((line, may)) = self.open.take() {
            let reply = w.reply.take();
            let may: Vec<_> = may.into_iter().chain(w.may_show()).collect();
            let found = secrets(reply.as_deref().unwrap_or_default());
            let leaks = found.iter().filter(|s| !may.iter().any(|m| m.as_bytes().starts_with(s))).count();
            let files = ["saves.json", "grants.json"].map(|f| std::fs::read(self.dir.join(f)).ok());
            assert!(files[0].as_ref().is_none_or(|f| secrets(f).is_empty()), "a password in saves.json");
            self.steps.push(Step { line, trace: std::mem::take(&mut w.trace), leaks, shown: found.len(), reply, files });
        }
        if self.left == 0 {
            return None;
        }
        self.left -= 1;
        w.happens();
        let may = w.may_show();
        // The same again, now and then: an ask that is still open.
        let again = self.steps.last().filter(|_| self.r.chance(1, 6)).map(|s| s.line.clone());
        if again.as_ref().is_some_and(|l| l.contains("vulti_need_")) && self.r.chance(1, 2) {
            // And just before the ask runs out.
            w.now += *self.r.pick(&[85_000, 115_000, 560_000, 595_000]);
        }
        let line = again.unwrap_or_else(|| agent::line(&mut self.r, w));
        self.open = Some((line.clone(), may));
        Some(line.into_bytes())
    }
}

type Shared = Arc<Mutex<Script>>;

fn session(seed: u64, size: u64, dir: std::path::PathBuf) -> (agent::Shared, Shared) {
    let script = Arc::new(Mutex::new(Script { r: Rng::new(seed), left: 0, dir, open: None, steps: vec![] }));
    let mut w = World::new(seed, size);
    let s = script.clone();
    w.script = Some(Box::new(move |w| s.lock().unwrap().next(w)));
    (Arc::new(Mutex::new(w)), script)
}

/// The same reply, but for how an id that is no text or whole number is written,
/// and for a password that was made at random.
fn same_reply(line: &str, a: &Option<Vec<u8>>, b: &Option<Vec<u8>>) -> bool {
    let (Some(a), Some(b)) = (a, b) else { return a.is_none() && b.is_none() };
    if a == b {
        return true;
    }
    let read = |x: &[u8]| serde_json::from_slice::<serde_json::Value>(x).ok();
    let (Some(x), Some(y)) = (read(a), read(b)) else { return false };
    let rest = |v: &[u8]| {
        let s = String::from_utf8(v.to_vec()).unwrap();
        s.rfind(",\"result\":").or(s.rfind(",\"error\":")).map(|k| s[k..].to_string())
    };
    if !same_json(&x["id"], &y["id"]) {
        return false;
    }
    // The Kotlin cuts a long list after so many UTF-16 units: it may be half a
    // character, which then goes out as a question mark.
    if rest(a).is_some_and(|r| rest(b).is_some_and(|s| s.contains("\\n(capped at") && s == r.replace("?\\n(capped at", "\\n(capped at"))) {
        return true;
    }
    if rest(a) == rest(b) {
        return true;
    }
    let text = |v: &serde_json::Value| v["result"]["content"][0]["text"].as_str().unwrap_or("").to_string();
    let (p, q) = (text(&x), text(&y));
    let good = |p: &str| {
        (12..=64).contains(&p.len())
            && p.bytes().all(|c| b"ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!#%+-=?@_~".contains(&c))
            && p.bytes().any(|c| c.is_ascii_uppercase()) && p.bytes().any(|c| c.is_ascii_lowercase()) && p.bytes().any(|c| c.is_ascii_digit())
    };
    let other = |p: &str| p.bytes().any(|c| !c.is_ascii_alphanumeric());
    line.contains("vulti_generate_password") && p.len() == q.len() && good(&p) && good(&q) && other(&p) == other(&q)
        && x["result"]["isError"] == y["result"]["isError"]
}

/// A piece of each thing the agent can say, so that a run tells which it did not.
const SAYINGS: &str = "parse error|method not found|unknown tool|missing \\\"|No shared login for|\\\"ask\\\":true|pending_change|allowed_until|passphrase|\
A secret key is ask first|Keep it in memory only|No shared sites|No shared login matches|filter is one of|none at offset|next_offset|capped at|untitled|[allowed]|2fa|\
secret keys (|always (|ids with query|Allowed until|for the first 8 hours|Not allowed:|The owner declined. |Still waiting for the owner (ask|No answer from the owner. Ask|\
give logins|each of logins is|wait_seconds is|purpose is|give a reason|1 to 50 logins|is always available|no ask-first login|10 asks in an hour|\
has a 2FA code the owner keeps|declined to send|Still waiting for the owner to send|No answer from the owner's devices|expired before you read|next_valid_for|\
Type it now|Several logins on|not a site|is already shared|queued for the owner|Saved the new password|nothing to change|second_factor is one of|gets its 2FA|\
to retire|Not done:|no logins given|at most 2000|each login needs a label|label is one of|Labelled |give add (a line|empty note|500 characters|end with that line|\
read the notes with|those are the notes|Added the line|Replaced the notes|no save|already delivered|another edit of this login|cannot put this login back|\
Get here gives the owner's|Get here may still|it will not reach the owner|give id, or|no shared login with id|vulti_get lists them|vulti_add adds one|is ask first: ask|\
no longer shared: the|nothing shared yet: run|No longer shared: the|Nothing shared yet: run|Shared by the owner|They go when one|Last reached the owner|\
Not in touch|waiting to be delivered|delivered; the owner keeps it or not (|delivered, not kept yet|kept as a second login|\u{b7} kept|applies a label as it arrives|\
older (|from before this list|Allowed now|to allow |to send the 2FA code for|Vulti: ";

#[cfg(blood_agent)]
fn steps(kt: &mut agent::Kotlin, dir: &Path, sessions: u64, seed: u64) -> bool {
    let (mut lines, mut calls, mut bad, mut traps, mut leaks, mut shown) = (0, 0, 0, 0, 0, 0);
    let mut kinds = std::collections::BTreeMap::<String, usize>::new();
    let sayings: Vec<&str> = SAYINGS.split('|').collect();
    let mut said = vec![0; sayings.len()];
    let mut time = [std::time::Duration::ZERO; 2];
    'all: for s in 0..sessions {
        let seed = seed << 32 | s;
        let size = if s % 13 == 7 { 500 } else { [3, 8, 8, 40][s as usize % 4] };
        let dirs = ["k", "b"].map(|d| dir.join(format!("{d}{s}")));
        let (kw, ks) = session(seed, size, dirs[0].clone());
        let (bw, bs) = session(seed, size, dirs[1].clone());
        *kt.world.lock().unwrap() = kw.clone();
        std::fs::create_dir_all(&dirs[1]).unwrap();
        let mut r = Rng::new(!seed);
        let mut done = 0;
        for _ in 0..r.range(1, 3) {
            let n = r.range(1, 40);
            ks.lock().unwrap().left = n;
            bs.lock().unwrap().left = n;
            let t = std::time::Instant::now();
            kt.open(dirs[0].to_str().unwrap());
            loop {
                let line = ks.lock().unwrap().next(&mut kw.lock().unwrap());
                let Some(line) = line else { break };
                let reply = kt.line(&line);
                kw.lock().unwrap().reply = reply;
            }
            kt.open("");
            time[0] += t.elapsed();
            let t = std::time::Instant::now();
            let ran = blood::run(&bw, dirs[1].to_str().unwrap(), NAME);
            time[1] += t.elapsed();
            let (k, b) = (ks.lock().unwrap(), bs.lock().unwrap());
            for i in done..k.steps.len() {
                lines += 1;
                let x = &k.steps[i];
                calls += x.trace.len();
                let Some(y) = b.steps.get(i) else {
                    traps += 1;
                    println!("TRAP {ran:?} at {:.300}", x.line);
                    continue 'all;
                };
                leaks += y.leaks;
                if y.leaks > 0 {
                    println!("SHOWS session {s} step {i}: {:.300}", y.line);
                }
                shown += y.shown;
                let v: serde_json::Value = x.reply.as_ref().map(|b| serde_json::from_slice(b).unwrap()).unwrap_or_default();
                let t = v["result"]["content"][0]["text"].as_str().unwrap_or(if v.is_null() { "(none)" } else { "(other)" });
                *kinds.entry(t.chars().filter(|c| c.is_ascii_alphabetic() || *c == ' ').take(18).collect()).or_default() += 1;
                let r = String::from_utf8_lossy(x.reply.as_deref().unwrap_or_default());
                sayings.iter().zip(&mut said).filter(|(s, _)| r.contains(**s)).for_each(|(_, n)| *n += 1);
                let what = [("reply", !same_reply(&x.line, &x.reply, &y.reply)), ("calls", x.trace != y.trace), ("saves", x.files[0] != y.files[0]), ("grants", x.files[1] != y.files[1])];
                let what: Vec<_> = what.iter().filter(|w| w.1).map(|w| w.0).collect();
                if !what.is_empty() {
                    bad += 1;
                    if bad <= 5 {
                        let show = |r: &Option<Vec<u8>>| r.as_ref().map(|b| String::from_utf8_lossy(b).chars().take(700).collect::<String>());
                        println!("DIFFERS {what:?} session {s} step {i}: {:.400}\n  kotlin {:?}\n  blood  {:?}", x.line, show(&x.reply), show(&y.reply));
                        if what.contains(&"calls") {
                            println!("  kotlin {:?}\n  blood  {:?}", x.trace, y.trace);
                        }
                    }
                    continue 'all;
                }
            }
            done = k.steps.len();
        }
        for d in dirs {
            std::fs::remove_dir_all(d).unwrap();
        }
    }
    println!("{sessions} sessions, {lines} lines, {calls} calls of the core, {} kinds of result; {shown} secrets shown, {leaks} that may not be", kinds.len());
    let never: Vec<_> = sayings.iter().zip(&said).filter(|x| *x.1 == 0).map(|x| x.0).collect();
    println!("of {} sayings, never said: {never:?}", sayings.len());
    println!("kotlin {:.1?}, blood {:.1?}", time[0], time[1]);
    println!("{bad} mismatches, {traps} traps");
    bad + traps + leaks == 0
}

/// An agent as a program, its replies as they come.
struct Live {
    child: std::process::Child,
    input: Option<std::process::ChildStdin>,
    replies: std::sync::mpsc::Receiver<(std::time::Instant, Vec<u8>)>,
    world: agent::Shared,
}

impl Live {
    fn start(kotlin: bool, dir: &Path) -> Live {
        Live::with(kotlin, dir, |_| ())
    }

    fn with(kotlin: bool, dir: &Path, set: impl FnOnce(&mut std::process::Command)) -> Live {
        std::fs::create_dir_all(dir).unwrap();
        let mut w = World::new(11, 8);
        w.real = Some(std::time::Instant::now());
        while w.ask.iter().filter(|a| a.kind != "secret").count() < 2 || !w.logins.iter().any(|l| l.owner_code && !l.deleted && !l.retired && !l.file) {
            w = World::new(w.now as u64, 8);
            w.now += 1;
            w.real = Some(std::time::Instant::now());
        }
        let world = Arc::new(Mutex::new(w));
        let core = dir.join("core");
        agent::listen(&core, Arc::new(Mutex::new(world.clone())));
        let mut c = if kotlin {
            let mut c = std::process::Command::new(agent::java());
            c.env_clear().arg("-cp").arg(agent::jar()).args(["com.vulti.desktop.agent.MainKt", "serve"]);
            c
        } else {
            let mut c = std::process::Command::new(std::env::current_exe().unwrap());
            c.env_clear().arg("serve");
            c
        };
        c.arg(&core).arg(dir);
        set(&mut c);
        let mut child = c.stdin(std::process::Stdio::piped()).stdout(std::process::Stdio::piped()).spawn().unwrap();
        let (tx, replies) = std::sync::mpsc::channel();
        let out = child.stdout.take().unwrap();
        std::thread::spawn(move || {
            for l in std::io::BufRead::split(std::io::BufReader::new(out), b'\n') {
                let _ = tx.send((std::time::Instant::now(), l.unwrap()));
            }
        });
        Live { input: child.stdin.take(), child, replies, world }
    }

    fn send(&mut self, b: &[u8]) {
        std::io::Write::write_all(self.input.as_mut().unwrap(), &[b, b"\n"].concat()).unwrap();
    }

    fn call(&mut self, id: u32, name: &str, args: &str) {
        self.send(format!("{{\"id\":{id},\"method\":\"tools/call\",\"params\":{{\"name\":\"{name}\",\"arguments\":{args}}}}}").as_bytes());
    }

    /// The next reply: its id and its text, ids of asks and saves made one.
    fn next(&self, ms: u64) -> Option<(u32, String)> {
        let (_, b) = self.replies.recv_timeout(std::time::Duration::from_millis(ms)).ok()?;
        let v: serde_json::Value = serde_json::from_slice(&b).unwrap();
        let t = v["result"]["content"][0]["text"].as_str().map(|s| s.to_string()).unwrap_or(v.to_string());
        let mut out = String::new();
        for w in t.split_inclusive(|c: char| !c.is_ascii_alphanumeric()) {
            let hex = w.trim_end_matches(|c: char| !c.is_ascii_alphanumeric());
            let t = hex.len() == 16 && hex.bytes().all(|c| c.is_ascii_hexdigit());
            // Seconds left and times depend on when it ran.
            out += if hex.is_empty() { w } else if t { "ID " } else if hex.bytes().all(|c| c.is_ascii_digit()) || hex.contains('T') && hex.starts_with(|c: char| c.is_ascii_digit()) || hex.ends_with('Z') { "N " } else { w };
        }
        Some((v["id"].as_u64().unwrap_or(0) as u32, out))
    }
}

/// What a client sees of each program, compared; and what only the Blood does.
#[cfg(blood_agent)]
fn live(dir: &Path) -> bool {
    use vb_helpers::core::Reply;
    let see = |kotlin: bool| -> Vec<String> {
        let mut l = Live::start(kotlin, &dir.join(if kotlin { "lk" } else { "lb" }));
        let mut seen = vec![];
        let mut note = |what: &str, x: Option<(u32, String)>| seen.push(format!("{what}: {x:?}"));
        let ask: Vec<String> = l.world.lock().unwrap().ask.iter().filter(|a| a.kind != "secret").map(|a| format!("{:?}", a.id)).collect();
        let (site, user) = l.world.lock().unwrap().logins.iter().find(|x| x.owner_code && !x.deleted && !x.retired && !x.file).map(|x| (x.host.clone(), x.username.clone())).unwrap();
        l.send(b"{\"id\":1,\"method\":\"initialize\",\"params\":{}}");
        note("hello", l.next(20_000));
        l.send(b"");
        l.send(b"{\"method\":\"notifications/initialized\"}");
        l.send(b"no json");
        note("no json", l.next(5000));
        // A ping while a call waits; the owner says yes after 1.5 s.
        l.world.lock().unwrap().answers.push((1500, Reply::Allow { seconds: 86_400, all_but: 0 }));
        l.call(2, "vulti_need_logins", &format!("{{\"logins\":[{}],\"purpose\":\"use\",\"reason\":\"to sign in\",\"wait_seconds\":20}}", ask[0]));
        std::thread::sleep(std::time::Duration::from_millis(400));
        l.send(b"{\"id\":3,\"method\":\"ping\"}");
        note("ping first", l.next(900));
        note("then the logins", l.next(5000));
        l.call(4, "vulti_get", &format!("{{\"id\":{}}}", ask[0]));
        let got = l.next(5000);
        note("allowed", got);
        // One taken back gets no reply; the ask stays open.
        let code = format!("{{\"site\":{site:?},\"username\":{},\"wait_seconds\":30}}", serde_json::to_string(&user).unwrap());
        l.call(5, "vulti_need_code", &code);
        std::thread::sleep(std::time::Duration::from_millis(400));
        l.send(b"{\"method\":\"notifications/cancelled\",\"params\":{\"requestId\":5}}");
        note("taken back", l.next(900));
        l.call(6, "vulti_status", "{}");
        note("status", l.next(5000));
        l.call(7, "vulti_need_code", &code.replace("30}", "1}"));
        note("a second's wait", l.next(3000));
        l.call(8, "vulti_need_code", &code.replace("30}", "0}"));
        note("none", l.next(700));
        // The end of input: what waits is still answered, then it ends.
        l.world.lock().unwrap().answers.push((1000, Reply::Decline));
        l.call(9, "vulti_need_logins", &format!("{{\"logins\":[{}],\"purpose\":\"change\",\"reason\":\"r\"}}", ask[1]));
        l.input = None;
        note("after the end", l.next(5000));
        let code = l.child.wait().unwrap().code();
        seen.push(format!("exit {code:?}, more: {:?}", l.next(100)));
        seen
    };
    let (k, b) = (see(true), see(false));
    let mut bad = 0;
    for (x, y) in k.iter().zip(&b) {
        println!("{} {:.150}", if x == y { "same   " } else { "DIFFERS" }, x);
        if x != y {
            bad += 1;
            println!("        {y:.300}");
        }
    }
    // Only the Blood: its own limits.
    let mut l = Live::start(false, &dir.join("only"));
    let mut check = |what: &str, ok: bool| {
        println!("{} {what}", if ok { "ok     " } else { "WRONG  " });
        bad += !ok as usize;
    };
    let mut long = b"{\"id\":1,\"method\":\"ping\",\"x\":\"".to_vec();
    long.resize(5 << 20, b'x');
    long.extend(b"\"}");
    l.send(&long);
    check("a line past 4 MiB is a parse error", l.next(5000).unwrap().1.contains("parse error"));
    l.send(b"{\"id\":1,\"method\":\"ping\",\"x\":\"\xff\"}");
    check("bytes that are no UTF-8 are a parse error", l.next(5000).unwrap().1.contains("parse error"));
    l.send(b"{\"id\":1,\"method\":\"ping\",\"x\":\"\\ud800\"}");
    check("half a surrogate pair is a parse error", l.next(5000).unwrap().1.contains("parse error"));
    let ask = l.world.lock().unwrap().ask.iter().find(|a| a.kind != "secret").unwrap().id.clone();
    for i in 0..70 {
        l.call(100 + i, "vulti_need_logins", &format!("{{\"logins\":[\"{ask}\"],\"purpose\":\"use\",\"reason\":\"r\",\"wait_seconds\":2}}"));
    }
    l.input = None;
    let all: Vec<_> = std::iter::from_fn(|| l.next(5000)).collect();
    let refused = all.iter().filter(|a| a.1.contains("Too many")).count();
    check("70 calls that wait: 64 do, 6 are refused, each is answered", all.len() == 70 && refused == 6);
    check("it ends well", l.child.wait().unwrap().success());
    println!("{bad} wrong");
    bad == 0
}

/// A secret goes through each program in turn; then its memory is searched.
#[cfg(blood_agent)]
fn wipe(dir: &Path) -> bool {
    use vb_helpers::{core::Reply, wipe::{secret, Scan}};
    let mut r = Rng::new(std::process::id() as u64);
    let mut bad = 0;
    for kotlin in [false, true] {
        let d = dir.join(if kotlin { "wk" } else { "wb" });
        std::fs::create_dir_all(&d).unwrap();
        let mut scan = None;
        let mut l = Live::with(kotlin, &d, |c| scan = Some(Scan::into(c, &d.join("scan"))));
        let scan = scan.unwrap();
        let s: Vec<String> = (0..5).map(|_| String::from_utf8(secret(&mut r, 60)).unwrap()).collect();
        let (first, always) = {
            let mut w = l.world.lock().unwrap();
            let k = w.ask.iter().position(|a| a.kind != "secret").unwrap();
            w.ask[k].password = s[0].clone();
            w.ask[k].notes = s[1].clone();
            let a = w.ask[k].id.clone();
            let k = w.logins.iter().position(|l| !l.deleted && !l.retired && !l.file && l.id.as_bytes()[0] != b'7').unwrap();
            w.logins[k].password = s[2].clone();
            w.answers.push((0, Reply::Allow { seconds: 86_400, all_but: 0 }));
            (a, w.logins[k].id.clone())
        };
        l.call(1, "vulti_need_logins", &format!("{{\"logins\":[{first:?}],\"purpose\":\"change\",\"reason\":\"r\"}}"));
        l.next(20_000).expect("allowed");
        let has = |l: &Live, id: u32, want: &str| {
            let (_, b) = l.replies.recv_timeout(std::time::Duration::from_secs(9)).expect("a reply");
            assert!(String::from_utf8_lossy(&b).contains(&format!("\"id\":{id},")) && (want.is_empty() || String::from_utf8_lossy(&b).contains(want)));
        };
        l.call(2, "vulti_get", &format!("{{\"id\":{first:?}}}"));
        has(&l, 2, &s[0]);
        l.call(3, "vulti_get", &format!("{{\"id\":{always:?}}}"));
        has(&l, 3, &s[2]);
        l.call(4, "vulti_edit", &format!("{{\"id\":{first:?},\"password\":{:?}}}", s[3]));
        has(&l, 4, "");
        l.call(5, "vulti_add", &format!("{{\"site\":\"new.example.com\",\"username\":\"u\",\"password\":{:?}}}", s[4]));
        has(&l, 5, "");
        std::thread::sleep(std::time::Duration::from_millis(100));
        let who = if kotlin { "kotlin" } else { "blood" };
        let what = ["an ask-first password given", "its notes", "a password always available", "a new password of an edit", "a new login's password"];
        for (i, (s, what)) in s.iter().zip(what).enumerate() {
            let n = scan.count(s.as_bytes());
            println!("{who}: {what}: {n} places");
            // The opened package stays, once, as in the Kotlin.
            // (A copy of 60 characters is 53 places.)
            bad += (!kotlin && n != (i == 2) as usize * 53) as usize;
        }
        l.input = None;
        assert!(l.child.wait().unwrap().success());
    }
    println!("{bad} wrong");
    bad == 0
}

/// From the start to the first answer, and the memory then. The Kotlin has
/// stand-ins here for its engine, core library and keys: the app's own takes more.
#[cfg(blood_agent)]
fn bench(dir: &Path) -> bool {
    for kotlin in [false, true] {
        let (mut ms, mut mib) = (vec![], vec![]);
        for i in 0..10 {
            let began = std::sync::Mutex::new(None);
            let mut l = Live::with(kotlin, &dir.join(format!("{kotlin}{i}")), |_| *began.lock().unwrap() = Some(std::time::Instant::now()));
            l.send(b"{\"id\":1,\"method\":\"ping\"}");
            let (at, _) = l.replies.recv_timeout(std::time::Duration::from_secs(20)).unwrap();
            if i > 0 {
                ms.push((at - began.lock().unwrap().unwrap()).as_secs_f64() * 1e3);
                mib.push(vb_helpers::proc::footprint(l.child.id()));
            }
            l.input = None;
            assert!(l.child.wait().unwrap().success());
        }
        ms.sort_by(f64::total_cmp);
        mib.sort_by(f64::total_cmp);
        println!("{}: first answer {:.1} ms ({:.1} to {:.1}), footprint {:.1} MiB", if kotlin { "kotlin" } else { "blood" }, ms[4], ms[0], ms[8], mib[4]);
    }
    true
}

#[cfg(not(blood_agent))]
fn bench(_: &Path) -> bool {
    panic!("built without libvb_agent.a: see build.sh")
}

#[cfg(not(blood_agent))]
fn wipe(_: &Path) -> bool {
    panic!("built without libvb_agent.a: see build.sh")
}

#[cfg(not(blood_agent))]
fn live(_: &Path) -> bool {
    panic!("built without libvb_agent.a: see build.sh")
}

#[cfg(not(blood_agent))]
fn steps(_: &mut agent::Kotlin, _: &Path, _: u64, _: u64) -> bool {
    panic!("built without libvb_agent.a: see build.sh")
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    #[cfg(blood_agent)]
    if a.get(1).is_some_and(|s| s == "serve") {
        std::process::exit(!blood::serve(&a[2], &a[3], NAME) as i32);
    }
    let dir = vb_helpers::scratch("agent");
    let mut kt = agent::Kotlin::start(&dir.join("core"));
    kt.open("");
    let ok = match a.get(1).map(|s| s.as_str()) {
        Some("words") => {
            kt.open(dir.join("k").to_str().unwrap());
            std::fs::write(vb_kit::repo_root().join("blood/helpers/agent/words.blood"), words(&mut kt)).unwrap();
            true
        }
        Some("steps") => steps(&mut kt, &dir, a[2].parse().unwrap(), a[3].parse().unwrap()),
        Some("live") => live(&dir),
        Some("wipe") => wipe(&dir),
        Some("bench") => bench(&dir),
        _ => panic!("agent words | steps SESSIONS SEED | serve CORE DIR | live | wipe | bench"),
    };
    kt.stop();
    std::fs::remove_dir_all(dir).unwrap();
    std::process::exit(!ok as i32);
}
