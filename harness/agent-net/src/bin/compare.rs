//! Runs the original vulti-agent and the Blood one, each a whole program in a
//! folder of its own, against the same scripted owner, and compares all that
//! came out: every message to the owner, stdout, stderr, the exit code, and the
//! files left behind.
//!
//!   agentnet-compare <original> <blood> [scenario ...]
//!
//! With `-v` first, what each scenario wrote down is shown.
use serde_json::{json, Value};
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::mpsc::{channel, Receiver};
use std::sync::{atomic::{AtomicUsize, Ordering::SeqCst}, Arc, Mutex};
use std::time::{Duration, Instant};
use vb_agent_net::keys::{now_ms, Identity};
use vb_agent_net::owner::{b64, login, new_vault, Owner, Peer};
use vulti_ffi::*;

struct World {
    program: PathBuf,
    /// The original and the Blood one, for files that one leaves to the other.
    both: [PathBuf; 2],
    dir: PathBuf,
    owner: Arc<Owner>,
    log: Vec<String>,
}

/// What differs from run to run, by its kind: ids, keys, times.
fn plain(s: &str) -> String {
    let b: Vec<char> = s.chars().collect();
    let (mut out, mut i) = (String::new(), 0);
    while i < b.len() {
        let hex = b[i..].iter().take_while(|c| c.is_ascii_hexdigit() || **c == '-').count();
        let digits = b[i..].iter().take_while(|c| c.is_ascii_digit()).count();
        let word = b[i..].iter().take_while(|c| c.is_ascii_alphanumeric() || "+/=".contains(**c)).count();
        let time = b.len() - i >= 16 && digits == 4 && b[i + 4] == '-' && b[i + 7] == '-' && "T ".contains(b[i + 10]);
        let (n, what) = if time {
            (b[i..].iter().take_while(|c| c.is_ascii_digit() || "-:.TZ ".contains(**c)).count(), "<time>".to_string())
        } else if [16, 32, 36, 64].contains(&hex) {
            (hex, format!("<id {hex}>"))
        } else if digits >= 9 && digits == word {
            (digits, format!("<{digits} digits>"))
        } else if word >= 44 {
            (word, format!("<{word} characters>"))
        } else {
            (word.max(1), b[i..i + word.max(1)].iter().collect())
        };
        out.push_str(&what);
        i += n;
    }
    out
}

fn files(dir: &Path, at: &str, out: &mut Vec<String>) {
    use std::os::unix::fs::PermissionsExt;
    let Ok(all) = std::fs::read_dir(dir) else { return };
    for f in all.flatten() {
        let name = f.file_name().into_string().unwrap();
        let m = f.metadata().unwrap();
        let path = format!("{at}/{}", plain(&name));
        let mode = m.permissions().mode() & 0o777;
        if m.is_dir() {
            out.push(format!("{path}/ {mode:o}"));
            files(&f.path(), &path, out);
        } else if at.ends_with("/slots") {
            // How many, and how big, is random.
            if !out.contains(&format!("{path} {mode:o}")) {
                out.push(format!("{path} {mode:o}"));
            }
        } else if name.ends_with(".json") || name.ends_with(".txt") || name.ends_with(".meta") || name.ends_with(".notes") {
            let mut text = String::from_utf8_lossy(&std::fs::read(f.path()).unwrap()).into_owned();
            // A hash map's order is not one.
            if let (true, Ok(v)) = (name.ends_with(".notes"), serde_json::from_str::<Value>(&text)) {
                text = format!("{} notes: {}", v.as_object().unwrap().len(), v.as_object().unwrap().values().map(|x| x.as_str().unwrap().len().to_string()).collect::<Vec<_>>().join(","));
            }
            out.push(format!("{path} {mode:o} {}", plain(&text)));
        } else {
            out.push(format!("{path} {mode:o} {} bytes", m.len()));
        }
    }
}

impl World {
    fn new(both: [PathBuf; 2], k: usize, dir: PathBuf, owner: Arc<Owner>) -> World {
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        World { program: both[k].clone(), both, dir, owner, log: vec![] }
    }

    fn agent(&self) -> PathBuf {
        self.dir.join("agent")
    }

    /// Whom the agents find: (name, port, automatic sync).
    fn peers(&self, all: &[(&str, u16, bool)]) {
        let text: String = all.iter().map(|(n, p, a)| format!("{n} 127.0.0.1 {p} {}\n", u8::from(*a))).collect();
        std::fs::write(self.dir.join("new"), text).unwrap();
        std::fs::rename(self.dir.join("new"), self.dir.join("peers")).unwrap();
    }

    fn command(&self, args: &[&str]) -> Command {
        let mut c = Command::new(&self.program);
        c.args(args).env("VB_AGENTNET_PEERS", self.dir.join("peers")).env("HOME", &self.dir);
        c
    }

    /// Runs it to its end with `--dir` and `args`.
    fn run(&mut self, args: &[&str]) {
        let dir = self.agent();
        let mut all = vec!["--dir", dir.to_str().unwrap()];
        all.extend(args);
        self.run_bare(&all);
    }

    fn run_bare(&mut self, args: &[&str]) {
        let began = Instant::now();
        let o = self.command(args).stdin(Stdio::null()).output().unwrap();
        self.ended("out", &o.stdout);
        self.ended("err", &o.stderr);
        self.log.push(format!("exit {:?} after about {} s", o.status.code(), (began.elapsed().as_secs() + 10) / 20 * 20));
        self.heard();
    }

    fn ended(&mut self, what: &str, text: &[u8]) {
        let home = self.dir.to_str().unwrap().to_string();
        // The original's own diagnostics (its engine's log) are not compared.
        for l in String::from_utf8_lossy(text).lines().filter(|l| !l.starts_with("[vulti]") && !l.starts_with("\tat ") && !l.starts_with("\t...")) {
            self.log.push(format!("{what} {}", plain(&l.replace(&home, "<dir>"))));
        }
    }

    fn heard(&mut self) {
        std::thread::sleep(Duration::from_millis(100));
        self.log.append(&mut self.owner.said.lock().unwrap());
    }

    fn state(&mut self) {
        let mut all = vec![];
        files(&self.agent(), "", &mut all);
        all.sort();
        self.log.extend(all.into_iter().map(|f| format!("file {f}")));
    }

    fn write(&self, file: &str, bytes: &[u8]) {
        std::fs::write(self.agent().join(file), bytes).unwrap();
    }

    /// A share code, and its host.
    fn share(&self, script: impl FnMut(usize, &mut Peer, &SessionInitiator) + Send + 'static) -> String {
        let mut script = script;
        let i = SessionInitiator::new(SessionPurpose::Share, self.owner.ids[0].clone()).unwrap();
        let qr = i.qr();
        let port = self.owner.listen(move |n, p| script(n, p, &i));
        self.peers(&[("phone", port, false)]);
        qr
    }

    /// A code shown by someone else's device.
    fn share_by(&self, who: Arc<vb_agent_net::keys::Identity>, script: impl FnMut(usize, &mut Peer, &SessionInitiator) + Send + 'static) -> String {
        let mut script = script;
        let i = SessionInitiator::new(SessionPurpose::Share, who).unwrap();
        let qr = i.qr();
        let port = self.owner.listen(move |n, p| script(n, p, &i));
        self.peers(&[("phone", port, false)]);
        qr
    }

    /// Joins, the owner's device doing as `script` says once it is asked.
    fn join_as(&mut self, mut script: impl FnMut(usize, &mut Peer) + Send + 'static) {
        let code = self.share(move |n, p, i| {
            if p.open(i) && p.until("share_hello").is_some() {
                script(n, p);
            }
            p.rest();
        });
        self.run(&["join", &code]);
    }

    /// An automatic-sync host of owner device `who`; `script` counts what it is through with.
    fn host(&self, mut script: impl FnMut(usize, &mut Peer) + Send + 'static) -> (u16, Count) {
        let done = Count::default();
        let d = done.clone();
        let port = self.owner.listen(move |n, p| {
            script(n, p);
            d.0.fetch_add(1, SeqCst);
        });
        (port, done)
    }

    /// Joined, by a package of version 1 and seq 100.
    fn joined(&mut self) {
        let code = self.share(|_, p, i| accept(p, i, 1, 100));
        self.run(&["--name", "Bot", "join", &code]);
    }

    fn mcp(&self) -> Mcp {
        let dir = self.agent();
        let mut child = self.command(&["--dir", dir.to_str().unwrap(), "mcp"]).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn().unwrap();
        let (tx, rx) = channel();
        let out = BufReader::new(child.stdout.take().unwrap());
        std::thread::spawn(move || out.lines().map_while(Result::ok).for_each(|l| drop(tx.send(l))));
        let err = Arc::new(Mutex::new(vec![]));
        let (e, from) = (err.clone(), BufReader::new(child.stderr.take().unwrap()));
        std::thread::spawn(move || from.lines().map_while(Result::ok).for_each(|l| e.lock().unwrap().push(l)));
        Mcp { input: child.stdin.take(), child, lines: rx, err, id: 0 }
    }
}

/// A running `mcp`.
struct Mcp {
    child: Child,
    input: Option<ChildStdin>,
    lines: Receiver<String>,
    err: Arc<Mutex<Vec<String>>>,
    id: u64,
}

impl Mcp {
    fn line(&mut self, l: &str) {
        let _ = writeln!(self.input.as_mut().unwrap(), "{l}");
    }

    fn reply(&mut self, w: &mut World, seconds: u64) -> String {
        let l = self.lines.recv_timeout(Duration::from_secs(seconds)).unwrap_or("no reply".into());
        w.log.push(format!("reply {}", plain(&l)));
        l
    }

    fn tool(&mut self, w: &mut World, name: &str, arguments: Value) -> String {
        self.id += 1;
        let id = self.id;
        self.line(&json!({"jsonrpc": "2.0", "id": id, "method": "tools/call", "params": {"name": name, "arguments": arguments}}).to_string());
        self.reply(w, 65)
    }

    /// The input ends, and so does the program.
    fn end(mut self, w: &mut World) {
        self.input = None;
        let until = Instant::now() + Duration::from_secs(20);
        let code = loop {
            if let Some(s) = self.child.try_wait().unwrap() {
                break format!("{:?}", s.code());
            }
            if Instant::now() > until {
                self.child.kill().unwrap();
                break "none: it did not end".into();
            }
            std::thread::sleep(Duration::from_millis(20));
        };
        while let Ok(l) = self.lines.recv_timeout(Duration::from_millis(50)) {
            w.log.push(format!("late reply {}", plain(&l)));
        }
        let err = self.err.lock().unwrap().join("\n");
        w.ended("err", err.as_bytes());
        w.log.push(format!("exit {code}"));
        w.heard();
    }
}

/// How far a script is.
#[derive(Clone, Default)]
struct Count(Arc<AtomicUsize>);

impl Count {
    fn add(&self) {
        self.0.fetch_add(1, SeqCst);
    }
    /// Until it is at least `n`, `seconds` at most.
    fn wait(&self, w: &mut World, n: usize, seconds: u64) {
        let until = Instant::now() + Duration::from_secs(seconds);
        while self.0.load(SeqCst) < n {
            if Instant::now() > until {
                w.log.push(format!("not {n} times within {seconds} s"));
                return;
            }
            std::thread::sleep(Duration::from_millis(5));
        }
    }
}

/// The owner says Share.
fn accept(p: &mut Peer, i: &SessionInitiator, version: u64, seq: u64) {
    if p.open(i) && p.until("share_hello").is_some() {
        let o = p.owner.clone();
        let m = o.sealed(o.package(version, seq));
        p.send(m);
    }
    p.rest();
}

/// An unlocked owner device: each hello gets the package, then what `more` does.
fn unlocked(p: &mut Peer, version: u64, seq: u64) -> bool {
    if p.sync(0) && p.until("share_hello").is_some() {
        let o = p.owner.clone();
        let m = o.sealed(o.package(version, seq));
        p.send(m);
        return p.until("share_done").is_some();
    }
    false
}

fn logins() -> Vec<Entry> {
    vec![
        login("id-a", "github.com", "ann@example.org", "made-up-1", "first line\nsecond", false),
        login("id-b", "bank.example.co.uk", "ann", "made-up-2", "", true),
        login("id-c", "shop.example.net", "Zoë \"Z\"", "made-up-3 \u{1F511}", "", false),
    ]
}

fn ask_first() -> Vec<AskFirstLogin> {
    let a = |id: &str, host: &str, user: &str| AskFirstLogin {
        id: id.into(), host: host.into(), username: user.into(), owner_code: false, health: None, kind: String::new(), title: String::new(), key_type: String::new(),
    };
    vec![a("ask-1", "mail.example.org", "ann"), a("ask-2", "gitlab.com", "bot")]
}

/// A name, whether it is a whole owner's, and what is played.
type Play = fn(&mut World);
const SCENARIOS: &[(&str, Play)] = &[
    ("command line", |w| {
        w.run_bare(&["--version"]);
        w.run_bare(&["-V"]);
        w.run_bare(&["--help"]);
        w.run_bare(&[]);
        w.run_bare(&["nonsense"]);
        w.run_bare(&["--dir"]);
        w.run_bare(&["--name"]);
        w.run(&["join"]);
        w.state();
    }),
    ("first start", |w| {
        w.run(&["status"]);
        w.state();
        w.run(&["status"]);
        w.state();
        w.run_bare(&["status"]);
    }),
    ("join, accepted", |w| {
        w.joined();
        w.state();
        w.run(&["status"]);
        w.run(&["--name", "Other", "status"]);
    }),
    ("join, refused", |w| {
        let code = w.share(|_, p, i| {
            if p.open(i) && p.until("share_hello").is_some() {
                p.send(json!({"t": "share_denied"}));
            }
            p.rest();
        });
        w.run(&["join", &code]);
        w.state();
    }),
    ("join, wrong code", |w| {
        w.peers(&[]);
        w.run(&["join", "not a code"]);
        w.run(&["join", ""]);
        let i = SessionInitiator::new(SessionPurpose::Sync, w.owner.ids[0].clone()).unwrap();
        w.run(&["join", &i.qr()]);
        w.state();
    }),
    ("join, hosts that refuse or go", |w| {
        // Not this code's host, at first.
        let code = w.share(|n, p, i| {
            p.quiet = n > 0;
            if n < 2 {
                p.until("hello");
                p.send(json!({"t": "error", "reason": "unknown session"}));
                p.close();
            } else {
                p.quiet = false;
                accept(p, i, 1, 100);
            }
        });
        w.run(&["join", &code]);
        // One that says no to the hello.
        let code = w.share(|_, p, _| {
            p.until("hello");
            p.send(json!({"t": "error", "reason": "too busy"}));
            p.rest();
        });
        w.run(&["join", &code]);
        // One that says so later, or goes.
        w.join_as(|n, p| match n {
            0 => p.send(json!({"t": "error", "reason": "it broke"})),
            1 => p.close(),
            _ => {
                p.raw(&[1, 0]);
                p.close();
            }
        });
        w.join_as(|n, p| if n == 0 { p.send(json!({"t": "share_removed"})) });
        w.state();
    }),
    ("join, nobody there", |w| {
        w.peers(&[]);
        let i = SessionInitiator::new(SessionPurpose::Share, w.owner.ids[0].clone()).unwrap();
        w.run(&["join", &i.qr()]);
        w.state();
    }),
    ("join, nothing listens", |w| {
        w.peers(&[("phone", 1, false)]);
        let i = SessionInitiator::new(SessionPurpose::Share, w.owner.ids[0].clone()).unwrap();
        w.run(&["join", &i.qr()]);
    }),
    ("join, a silent host", |w| {
        let code = w.share(|n, p, _| {
            p.quiet = n > 0;
            p.rest();
        });
        w.run(&["join", &code]);
    }),
    ("join, one of several hosts", |w| {
        let code = w.share(|_, p, i| accept(p, i, 1, 100));
        let port: u16 = std::fs::read_to_string(w.dir.join("peers")).unwrap().split(' ').nth(2).unwrap().parse().unwrap();
        let wrong = w.owner.listen(|_, p| {
            p.quiet = true;
            p.until("hello");
            p.send(json!({"t": "error", "reason": "unknown session"}));
            p.rest();
        });
        w.peers(&[("a", 1, false), ("b", wrong, false), ("c", port, false), ("d", port, false), ("e", port, true)]);
        w.run(&["join", &code]);
        w.state();
    }),
    ("join, an owner that thinks", |w| {
        w.join_as(|_, p| {
            std::thread::sleep(Duration::from_millis(33_000));
            p.send(json!({"t": "ping"}));
            p.send(json!({"t": "from the future", "x": [1, {"y": null}]}));
            let o = p.owner.clone();
            p.send(o.sealed(o.package(1, 100)));
        });
    }),
    ("join, an older host", |w| {
        // No raw frames, no version, no blobs.
        let code = w.share(|_, p, i| {
            let Some(h) = p.until("hello") else { return };
            if p.finish(i, &h, json!({}), None) && p.until("share_hello").is_some() {
                let o = p.owner.clone();
                let mut m = o.sealed(o.package(0, 7));
                m.as_object_mut().unwrap().remove("version");
                p.send_json(m);
            }
            p.rest();
        });
        w.run(&["join", &code]);
        w.state();
    }),
    ("join, bad packages", |w| {
        for k in 0..4 {
            w.log.push(format!("bad packages {k}"));
            w.join_as(move |n, p| {
                let o = p.owner.clone();
                let mut q = o.package(1, 100);
                let m = match k * 3 + n {
                    0 => json!({"t": "share_package"}),
                    1 => json!({"t": "share_package", "package": "%%"}),
                    2 => json!({"t": "share_package", "package": b64(&[7; 300])}),
                    3 => {
                        q.roster.retain(|id, _| *id == 1);
                        o.sealed(q)
                    }
                    4 => {
                        // Not from the host's own vault.
                        q.roster.remove(&1);
                        o.sealed(q)
                    }
                    5 => {
                        let x = q.roster.remove(&3).unwrap();
                        q.roster.insert(4, x);
                        o.sealed(q)
                    }
                    6 => {
                        q.roster.get_mut(&2).unwrap().truncate(65);
                        o.sealed(q)
                    }
                    7 => {
                        q.vault = vec![1, 2, 3];
                        o.sealed(q)
                    }
                    8 => {
                        // Sealed to someone else.
                        let to = o.notes[0].public.clone();
                        json!({"t": "share_package", "package": b64(&seal_share_package(to, q).unwrap()), "version": 1, "seq": 100})
                    }
                    9 => {
                        let mut m = o.sealed(q);
                        m["package"] = json!(7);
                        m
                    }
                    10 => json!({"t": "share_package", "package": ""}),
                    _ => {
                        q.vault = vec![];
                        o.sealed(q)
                    }
                };
                p.send(m);
            });
        }
        w.state();
    }),
    ("join, malformed frames", |w| {
        for k in 0..6 {
            w.log.push(format!("malformed frames {k}"));
            w.join_as(move |n, p| match k * 3 + n {
                0 => p.raw(&(2u32 << 20).to_be_bytes()),
                1 => p.raw(b"\0\0\0\x03{x}"),
                2 => p.raw(b"\0\0\0\x02[]"),
                3 => p.sealed(&[9; 40]),
                4 => p.seal(&[0, 1]),
                5 => p.seal(&[0, 0, 1, 0, b'{', b'}']),
                6 => p.seal(b"\0\0\0\x03{x}"),
                7 => p.seal(b"\0\0\0\x0c{\"_att\":\"t\"}abc"),
                8 => p.raw(b"\0\0\0\x09{\"t\":\"s\"}"),
                9 => p.raw(b"\0\0\0\x11{\"t\":\"s\",\"c\":\"%\"}"),
                10 => p.raw(&[0xff; 4]),
                11 => p.raw(&[0; 4]),
                12 => p.sealed(&[]),
                13 => p.seal(b"\0\0\0\x0f{\"_att\":\"\",\"t\"1}"),
                14 => p.raw(&(0x0110_0001u32).to_be_bytes()),
                // Unknown messages in the clear are left alone, and then it goes.
                15 => {
                    p.raw(b"\0\0\0\x09{\"t\":\"x\"}\0\0\0\x02{}");
                    p.close();
                }
                16 => p.raw(b"\0\0\0\x1e{\"t\":\"error\",\"reason\":\"clear\"}"),
                _ => {
                    // An attachment as it should be, in three pieces.
                    let o = p.owner.clone();
                    let sealed = seal_share_package(o.key.lock().unwrap().clone(), o.package(3, 1)).unwrap();
                    let j = json!({"t": "share_package", "version": 3, "seq": 1, "_att": "package"}).to_string();
                    let mut b = (j.len() as u32).to_be_bytes().to_vec();
                    b.extend(j.as_bytes());
                    b.extend(sealed);
                    p.seal(&b);
                }
            });
        }
        w.state();
    }),
    ("join, a host that greets badly", |w| {
        let code = w.share(|n, p, i| {
            let Some(h) = p.until("hello") else { return };
            match n {
                0 => p.raw(b"\0\0\0\x0e{\"t\":\"finish\"}"),
                1 => p.send(json!({"t": "finish", "finish": b64(&[1; 200])})),
                2 => p.raw(&(3u32 << 20).to_be_bytes()),
                _ => {
                    p.send(json!({"t": "what"}));
                    p.finish(i, &h, json!({"raw": 1}), None);
                }
            }
            p.rest();
        });
        w.run(&["join", &code]);
        // Another device answers for the code.
        let other = Arc::new(Identity::generate());
        let j = SessionInitiator::new(SessionPurpose::Share, other).unwrap();
        let code = w.share(move |_, p, _| {
            p.open(&j);
            p.rest();
        });
        w.run(&["join", &code]);
        w.state();
    }),
    ("join, files", |w| {
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let mut m = o.sealed(o.package(1, 100));
            let blobs: Vec<Vec<u8>> = (0..5u8).map(|k| vec![k; 70_000]).collect();
            let ids: Vec<String> = blobs.iter().map(|b| file_blob_id(b.clone())).collect();
            m["blobs"] = json!([ids[0], ids[1], ids[2], ids[3], ids[4], ids[0], "../../x", 7]);
            p.send(m);
            p.until("blob_want");
            let piece = |k: usize, id: usize, seq: u64, last: bool| {
                let half = &blobs[k][if seq == 0 { 0..40_000 } else { 40_000..70_000 }];
                json!({"t": "blob", "id": ids[id], "seq": seq, "data": b64(half), "last": last})
            };
            // Whole; not what it says; a gap; none; whole after one not asked for.
            p.send(piece(0, 0, 0, false));
            p.send(piece(0, 0, 1, true));
            p.send(piece(0, 1, 0, false));
            p.send(piece(0, 1, 1, true));
            p.send(piece(2, 2, 1, true));
            p.send(json!({"t": "blob_none", "id": ids[3]}));
            p.send(json!({"t": "blob", "id": "f".repeat(64), "seq": 0, "data": "AA==", "last": true}));
            p.send(json!({"t": "blob_want", "ids": [ids[0]]}));
            p.send(piece(4, 4, 0, false));
            p.send(piece(4, 4, 1, true));
        });
        w.state();
    }),
    ("join, a slow wire", |w| {
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let m = json!({"t": "ping"});
            p.send(m);
            let whole = p.packed(&o.sealed(o.package(1, 100)));
            for part in whole.chunks(997) {
                p.raw(part);
                std::thread::sleep(Duration::from_millis(3));
            }
        });
        w.state();
    }),
    ("join, a big package", |w| {
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let mut q = o.package(1, 100);
            q.logins = (0..700).map(|k| login(&format!("n{k}"), &format!("s{}.example{}.org", k % 3, k), "ann", &format!("made-up {k}"), &"x".repeat(400), false)).collect();
            p.send(o.sealed(q));
        });
        w.state();
        let mut m = w.mcp();
        m.tool(w, "vulti_get", json!({"site": "example699.org"}));
        m.tool(w, "vulti_list", json!({"query": "example69", "limit": 5}));
        m.end(w);
    }),
    ("join, addresses", |w| {
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let mut m = o.sealed(o.package(1, 100));
            for (k, v) in json!({"tc": "tc-host", "tc_at": 1_700_000_000, "tcs": {"1": "tc-one", "2": "tc-two", "3": "no", "9": "tc-x"}, "tcs_at": {"2": 1_700_000_100, "3": -1}}).as_object().unwrap() {
                m[k] = v.clone();
            }
            p.send(m);
        });
        w.state();
        // An older and a newer one for the same device, and a new code.
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let mut m = o.sealed(o.package(2, 1));
            for (k, v) in json!({"tc": "tc-host", "tcs": {"1": "tc-late", "2": "tc-old", "3": "tc-three"}, "tcs_at": {"1": 1_700_000_001, "2": 5}}).as_object().unwrap() {
                m[k] = v.clone();
            }
            p.send(m);
        });
        w.state();
    }),
    ("join, again", |w| {
        w.joined();
        // The same package, a newer one, an older one.
        for (version, seq) in [(1, 100), (2, 1), (1, 900)] {
            w.join_as(move |_, p| {
                let o = p.owner.clone();
                p.send(o.sealed(o.package(version, seq)));
            });
            w.state();
        }
        // Another member's.
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let mut q = o.package(9, 1);
            q.member = "member-2".into();
            q.from = "Someone".into();
            p.send(o.sealed(q));
        });
        w.state();
        // A device it does not know: says removed, moves it, or has a new package.
        let other = Arc::new(Identity::generate());
        for k in 0..3 {
            let who = other.clone();
            let code = w.share_by(other.clone(), move |_, p, i| {
                if p.open(i) && p.until("share_hello").is_some() {
                    let o = p.owner.clone();
                    let mut q = o.package(20, 1);
                    q.roster.insert(3, own_identity(who.clone()).unwrap());
                    if k == 1 {
                        q.vault = new_vault().0;
                    }
                    p.send(if k == 0 { json!({"t": "share_removed"}) } else { o.sealed(q) });
                }
                p.rest();
            });
            w.run(&["join", &code]);
            w.state();
        }
        // One it knows moves it to another vault, then ends it.
        w.join_as(|_, p| {
            let o = p.owner.clone();
            let mut q = o.package(1, 1);
            q.vault = new_vault().0;
            q.member = "member-9".into();
            q.from = "The other vault".into();
            p.send(o.sealed(q));
        });
        w.state();
        w.join_as(|_, p| p.send(json!({"t": "share_removed"})));
        w.state();
        w.run(&["status"]);
    }),
    ("mcp, the protocol", |w| {
        let mut m = w.mcp();
        for l in [
            json!({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18"}}),
            json!({"jsonrpc": "2.0", "id": "two", "method": "ping"}),
            json!({"jsonrpc": "2.0", "id": 3, "method": "tools/list"}),
            json!({"jsonrpc": "2.0", "id": 4, "method": "no/such"}),
            json!({"jsonrpc": "2.0", "id": 5.5, "method": "tools/call", "params": {"name": "vulti_nothing"}}),
            json!([1]),
        ] {
            m.line(&l.to_string());
            m.reply(w, 10);
        }
        m.line("");
        m.line("  \t ");
        m.line(&json!({"jsonrpc": "2.0", "method": "notifications/initialized"}).to_string());
        m.line("{broken");
        m.reply(w, 10);
        for t in ["vulti_status", "vulti_list"] {
            m.tool(w, t, json!({}));
        }
        m.tool(w, "vulti_get", json!({"site": "github"}));
        m.tool(w, "vulti_add", json!({"site": "x.org", "username": "u", "password": "p"}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["a"], "purpose": "use", "reason": "r"}));
        m.tool(w, "vulti_need_code", json!({"site": "github.com"}));
        m.end(w);
        w.state();
    }),
    ("mcp, a request with no newline at the end", |w| {
        let mut m = w.mcp();
        let _ = m.input.as_mut().unwrap().write_all(br#"{"jsonrpc":"2.0","id":1,"method":"ping"}"#);
        m.end(w);
    }),
    ("mcp, saves", |w| {
        w.joined();
        // The owner's phone, unlocked: takes the saves in and has a newer package each time.
        let (port, done) = w.host(|_, _| {});
        let _ = port;
        let taken = Count::default();
        let t = taken.clone();
        let port = w.owner.listen(move |n, p| {
            if unlocked(p, 2 + n as u64, 1) {
                t.add();
            }
            p.rest();
        });
        drop(done);
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        taken.wait(w, 1, 20);
        m.tool(w, "vulti_list", json!({}));
        for s in ["github", "bank.example.co.uk", "shop.example.net", "gitlab.com", "nowhere.org", "https://github.com/login"] {
            m.tool(w, "vulti_get", json!({"site": s}));
        }
        let saves = [
            ("vulti_add", json!({"site": "new.example.org", "username": "bot", "password": "made-up-9", "second_factor": "sms", "second_factor_detail": "+1 555"})),
            ("vulti_edit", json!({"site": "github.com", "username": "ann@example.org", "password": "made-up-10"})),
            ("vulti_edit", json!({"id": "id-c", "password": "made-up-11", "new_username": "zoe"})),
            ("vulti_note", json!({"id": "id-a", "add": "a new line"})),
            ("vulti_note", json!({"id": "id-b", "replace": "all new", "was": ""})),
            ("vulti_label", json!({"logins": ["id-a", {"site": "bank.example.co.uk", "username": "ann", "label": "finance"}], "label": "My own"})),
            ("vulti_set_second_factor", json!({"id": "id-b", "second_factor": "email", "second_factor_detail": "a@b.c"})),
            ("vulti_retire", json!({"id": "id-c"})),
        ];
        for (k, (tool, args)) in saves.into_iter().enumerate() {
            m.tool(w, tool, args);
            taken.wait(w, 2 + k, 20);
        }
        m.tool(w, "vulti_get", json!({"site": "github"}));
        m.end(w);
        w.state();
    }),
    ("mcp, saves with the owner away", |w| {
        w.joined();
        w.peers(&[]);
        let mut m = w.mcp();
        m.tool(w, "vulti_add", json!({"site": "https://New.Example.org/x", "username": "bot", "password": "made-up-9"}));
        m.tool(w, "vulti_get", json!({"site": "new"}));
        m.tool(w, "vulti_edit", json!({"site": "github.com", "username": "ann@example.org", "password": "made-up-10"}));
        m.tool(w, "vulti_get", json!({"id": "id-a"}));
        m.tool(w, "vulti_add", json!({"site": "not a site", "username": "bot", "password": "x"}));
        m.tool(w, "vulti_add", json!({"site": "x.org", "username": "bot", "password": ""}));
        m.tool(w, "vulti_label", json!({"id": "id-a", "label": "far too long to be a label at all"}));
        m.tool(w, "vulti_label", json!({"id": "id-a", "label": "finance"}));
        let s = m.tool(w, "vulti_status", json!({}));
        let text: Value = serde_json::from_str(&s).unwrap();
        w.log.push(format!("status of {} lines", text["result"]["content"][0]["text"].as_str().unwrap().lines().count()));
        m.end(w);
        w.state();
        // Withdrawn after a restart, then the rest is taken by a code.
        let saves: Value = serde_json::from_slice(&std::fs::read(w.agent().join("saves.json")).unwrap()).unwrap();
        w.log.push(format!("saves.json: {}", plain(&saves.to_string())));
        let mut ids = vec![];
        find_ids(&saves, &mut ids);
        let mut m = w.mcp();
        if let Some(id) = ids.get(1) {
            m.tool(w, "vulti_cancel", json!({"save": id}));
        }
        m.tool(w, "vulti_cancel", json!({"save": "nothing"}));
        m.tool(w, "vulti_get", json!({"site": "github.com"}));
        m.end(w);
        w.run(&["status"]);
        w.join_as(|_, p| {
            let o = p.owner.clone();
            p.send(o.sealed(o.package(2, 1)));
        });
        w.run(&["status"]);
        w.state();
    }),
    ("mcp, logins on ask first", |w| {
        w.joined();
        let (got, t) = (Count::default(), Count::default());
        let (g, u) = (got.clone(), t.clone());
        let port = w.owner.listen(move |n, p| {
            if !unlocked(p, 2 + n as u64, 1) {
                return p.rest();
            }
            u.add();
            while let Some(m) = p.next() {
                if m["t"] != "login_ask" {
                    continue;
                }
                let (id, o) = (m["id"].as_str().unwrap().to_string(), p.owner.clone());
                let now = now_ms() / 1000;
                match m["reason"].as_str().unwrap() {
                    "one of two" => {
                        // Wrong ones first: another id, one not asked for, one too long, one past.
                        let mut x = o.grant(&id, now + 600, "use", &["ask-1"]);
                        x["id"] = json!("other");
                        p.send(x);
                        p.send(o.grant(&id, now + 40_000_000, "use", &["ask-1"]));
                        p.send(o.grant(&id, now - 5, "use", &["ask-1"]));
                        p.send(json!({"t": "login_grant", "id": id, "grant": "AAAA"}));
                        p.send(o.grant(&id, now + 3600, "use", &["ask-1"]));
                    }
                    "no" => p.send(json!({"t": "login_declined", "id": id})),
                    "to change" => {
                        p.send(o.grant(&id, now + 3600, "change", &["ask-1", "ask-2"]));
                        g.add();
                    }
                    _ => {}
                }
            }
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        t.wait(w, 1, 20);
        m.tool(w, "vulti_list", json!({"filter": "ask_first"}));
        m.tool(w, "vulti_get", json!({"site": "mail.example.org"}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1", {"site": "gitlab.com", "username": "bot"}], "purpose": "use", "reason": " one  of\ttwo "}));
        m.tool(w, "vulti_get", json!({"site": "mail.example.org"}));
        m.tool(w, "vulti_get", json!({"id": "ask-2"}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-2"], "purpose": "use", "reason": "no"}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-2"], "purpose": "use", "reason": "left open", "wait_seconds": 0}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-2"], "purpose": "use", "reason": "left open", "wait_seconds": 1}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1", "ask-2"], "purpose": "change", "reason": "to change"}));
        m.tool(w, "vulti_edit", json!({"id": "ask-2", "password": "made-up-20"}));
        t.wait(w, 2, 20);
        m.tool(w, "vulti_get", json!({"id": "ask-2"}));
        m.end(w);
        w.state();
        // Again, with the grants it kept.
        w.peers(&[]);
        let mut m = w.mcp();
        m.tool(w, "vulti_get", json!({"id": "ask-1"}));
        m.tool(w, "vulti_get", json!({"id": "ask-2"}));
        m.tool(w, "vulti_status", json!({}));
        m.end(w);
        // A package that has one of them always available, and an end to the other.
        let ended = Count::default();
        let e = ended.clone();
        let port = w.owner.listen(move |n, p| {
            if p.sync(0) && p.until("share_hello").is_some() {
                let o = p.owner.clone();
                let mut q = o.package(50 + n as u64, 1);
                q.ask_first.remove(1);
                p.send(o.sealed(q));
                if p.until("share_done").is_some() {
                    e.add();
                }
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        ended.wait(w, 1, 20);
        m.tool(w, "vulti_get", json!({"id": "ask-1"}));
        m.tool(w, "vulti_get", json!({"id": "ask-2"}));
        m.end(w);
        w.state();
    }),
    ("mcp, codes", |w| {
        w.joined();
        let up = Count::default();
        let u = up.clone();
        let port = w.owner.listen(move |n, p| {
            if !unlocked(p, 2 + n as u64, 1) {
                return p.rest();
            }
            u.add();
            let mut k = 0;
            while let Some(m) = p.next() {
                if m["t"] != "code_ask" {
                    continue;
                }
                let id = m["id"].clone();
                // Just after a second began, so that both count the same.
                std::thread::sleep(Duration::from_millis(1050 - now_ms() % 1000));
                let until = now_ms() / 1000 + 25;
                k += 1;
                match k {
                    1 => {
                        p.send(json!({"t": "code_give", "id": "other", "code": "111111"}));
                        p.send(json!({"t": "code_give", "id": id, "code": "12x456"}));
                        p.send(json!({"t": "code_give", "id": id, "code": "123456", "until": until, "next": "654321", "period": 30}));
                    }
                    2 => p.send(json!({"t": "code_declined", "id": id})),
                    // It goes in the middle of the third.
                    _ => return p.close(),
                }
            }
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        up.wait(w, 1, 20);
        m.tool(w, "vulti_need_code", json!({"site": "bank.example.co.uk"}));
        m.tool(w, "vulti_need_code", json!({"site": "bank.example.co.uk", "username": "ann"}));
        m.tool(w, "vulti_need_code", json!({"site": "github.com"}));
        m.tool(w, "vulti_need_code", json!({"site": "bank.example.co.uk", "wait_seconds": 7}));
        up.wait(w, 2, 20);
        m.tool(w, "vulti_need_code", json!({"site": "bank.example.co.uk", "wait_seconds": 0}));
        m.end(w);
        w.state();
    }),
    ("mcp, a call taken back", |w| {
        w.joined();
        w.peers(&[]);
        let mut m = w.mcp();
        m.line(&json!({"jsonrpc": "2.0", "id": "x", "method": "tools/call", "params": {"name": "vulti_need_code", "arguments": {"site": "bank.example.co.uk", "wait_seconds": 6}}}).to_string());
        m.line(&json!({"jsonrpc": "2.0", "id": "y", "method": "tools/call", "params": {"name": "vulti_need_code", "arguments": {"site": "bank.example.co.uk", "wait_seconds": 3}}}).to_string());
        std::thread::sleep(Duration::from_millis(1000));
        m.line(&json!({"jsonrpc": "2.0", "method": "notifications/cancelled", "params": {"requestId": "x"}}).to_string());
        m.line(&json!({"jsonrpc": "2.0", "id": "z", "method": "ping"}).to_string());
        m.reply(w, 10);
        m.reply(w, 10);
        std::thread::sleep(Duration::from_millis(4000));
        m.end(w);
    }),
    ("mcp, the input ends while a call waits", |w| {
        w.joined();
        w.peers(&[]);
        let mut m = w.mcp();
        m.line(&json!({"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "vulti_need_logins", "arguments": {"logins": ["ask-1"], "purpose": "use", "reason": "r", "wait_seconds": 3}}}).to_string());
        std::thread::sleep(Duration::from_millis(500));
        m.end(w);
    }),
    ("sync, other hosts", |w| {
        w.joined();
        // A locked owner device: nothing to give, or it keeps the saves for later.
        let (none, a) = w.host(|_, p| {
            if p.sync(0) && p.until("share_hello").is_some() {
                p.send(json!({"t": "sync_none"}));
            }
            p.rest();
        });
        let (held, b) = w.host(|_, p| {
            if p.sync(1) && p.until("share_hello").is_some() {
                p.send(json!({"t": "share_held", "asks": ["nothing"]}));
            }
            p.rest();
        });
        // Hosts that are not the owner's: another identity, another purpose, no offer, an error.
        let who = Arc::new(Identity::generate());
        let j = SessionInitiator::new(SessionPurpose::Sync, who).unwrap();
        let (other, c) = w.host(move |_, p| {
            p.send(json!({"t": "offer", "qr": j.qr()}));
            p.rest();
        });
        let k = SessionInitiator::new(SessionPurpose::Share, w.owner.ids[0].clone()).unwrap();
        let (share, d) = w.host(move |_, p| {
            p.send(json!({"t": "offer", "qr": k.qr()}));
            p.rest();
        });
        let (bad, e) = w.host(|_, p| {
            p.send(json!({"t": "what"}));
            p.send(json!({"t": "offer"}));
            p.rest();
        });
        let (error, f) = w.host(|_, p| {
            p.send(json!({"t": "error", "reason": "busy"}));
            p.rest();
        });
        let mut m = w.mcp();
        for (name, port, done) in [("none", none, a), ("held", held, b), ("other", other, c), ("share", share, d), ("bad", bad, e), ("error", error, f)] {
            w.log.push(format!("host {name}"));
            w.peers(&[(name, port, true)]);
            done.wait(w, 1, 20);
            w.heard();
        }
        w.peers(&[]);
        m.tool(w, "vulti_status", json!({}));
        m.end(w);
        w.state();
    }),
    ("sync, retries", |w| {
        w.joined();
        // Closed before the offer: again after 5 s; refused: after 30 s.
        let times = Arc::new(Mutex::new(vec![]));
        let t = times.clone();
        let (port, done) = w.host(move |n, p| {
            p.quiet = true;
            t.lock().unwrap().push(Instant::now());
            match n {
                0 => p.close(),
                1 => {
                    let i = SessionInitiator::new(SessionPurpose::Sync, p.owner.ids[0].clone()).unwrap();
                    p.send(json!({"t": "offer", "qr": i.qr()}));
                    p.until("hello");
                    p.close();
                }
                2 => {
                    let i = SessionInitiator::new(SessionPurpose::Sync, p.owner.ids[0].clone()).unwrap();
                    p.send(json!({"t": "offer", "qr": i.qr()}));
                    p.until("hello");
                    p.send(json!({"t": "error", "reason": "unknown device"}));
                    p.rest();
                }
                _ => {}
            }
        });
        w.peers(&[("phone", port, true)]);
        let m = w.mcp();
        done.wait(w, 4, 70);
        let all = times.lock().unwrap().clone();
        for x in all.windows(2) {
            w.log.push(format!("again after about {} s", ((x[1] - x[0]).as_secs_f64() + 0.6) as u64));
        }
        m.end(w);
    }),
    ("sync, an address that comes and goes", |w| {
        w.joined();
        let (port, done) = w.host(|_, p| p.rest());
        w.peers(&[("phone", port, true)]);
        let m = w.mcp();
        std::thread::sleep(Duration::from_millis(1500));
        w.peers(&[]);
        std::thread::sleep(Duration::from_millis(500));
        w.log.push(format!("{} done", done.0.load(SeqCst)));
        m.end(w);
    }),
    ("sync, removed", |w| {
        w.joined();
        let (port, done) = w.host(|_, p| {
            if p.sync(0) && p.until("share_hello").is_some() {
                p.send(json!({"t": "share_removed"}));
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        done.wait(w, 1, 20);
        m.tool(w, "vulti_status", json!({}));
        m.tool(w, "vulti_get", json!({"site": "github"}));
        m.end(w);
        w.state();
        w.run(&["status"]);
    }),
    ("sync, bad messages", |w| {
        w.joined();
        // Each ends the session, or is nothing; none changes a file.
        for k in 0..7 {
            let (port, done) = w.host(move |_, p| {
                if p.sync(0) && p.until("share_hello").is_some() {
                    match k {
                        0 => p.send(json!({"t": "share_package", "version": 9, "seq": 1})),
                        1 => p.send(json!({"t": "share_package", "package": "%", "version": 9, "seq": 1})),
                        2 => p.sealed(&[5; 99]),
                        3 => p.raw(&(2u32 << 20).to_be_bytes()),
                        4 => p.send(json!({"t": "error", "reason": "gone"})),
                        5 => p.send(json!({"t": "bye"})),
                        // Not a package at all, but one that says it is newer: kept to be opened.
                        _ => {
                            p.send(json!({"t": "share_package", "package": b64(&[7; 200]), "version": 9, "seq": 1}));
                            p.until("share_done");
                            p.send(json!({"t": "bye"}));
                        }
                    }
                }
                p.rest();
            });
            w.peers(&[("phone", port, true)]);
            let mut m = w.mcp();
            done.wait(w, 1, 20);
            w.state();
            m.tool(w, "vulti_get", json!({"site": "github"}));
            m.end(w);
            w.state();
        }
    }),
    ("sync, two owner devices", |w| {
        w.joined();
        // Both are asked; the first answers, and the other hears that it ended.
        let up = Count::default();
        let (u, v) = (up.clone(), up.clone());
        let answers = w.owner.listen(move |_, p| {
            p.quiet = true;
            if unlocked(p, 2, 1) {
                u.add();
                while let Some(m) = p.next() {
                    let o = p.owner.clone();
                    let until = now_ms() / 1000 + 3600;
                    match m["t"].as_str().unwrap() {
                        "login_ask" if m["reason"] == "yes" => p.send(o.grant(m["id"].as_str().unwrap(), until, "use", &["ask-1"])),
                        "login_ask" if m["reason"] == "no" => p.send(json!({"t": "login_declined", "id": m["id"]})),
                        "code_ask" => p.send(json!({"t": "code_declined", "id": m["id"]})),
                        _ => {}
                    }
                }
            }
        });
        let listens = w.owner.listen(move |_, p| {
            if p.sync(1) && p.until("share_hello").is_some() {
                let o = p.owner.clone();
                p.send(o.sealed(o.package(2, 1)));
                p.until("share_done");
                v.add();
            }
            p.rest();
        });
        w.peers(&[("one", answers, true), ("two", listens, true)]);
        let mut m = w.mcp();
        up.wait(w, 2, 20);
        for reason in ["yes", "no"] {
            m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1"], "purpose": "use", "reason": reason}));
        }
        m.tool(w, "vulti_need_code", json!({"site": "bank.example.co.uk"}));
        m.end(w);
        w.state();
    }),
    ("sync, access that the owner ends", |w| {
        w.joined();
        let (up, ended) = (Count::default(), Count::default());
        let (u, e) = (up.clone(), ended.clone());
        let port = w.owner.listen(move |_, p| {
            if unlocked(p, 2, 1) {
                u.add();
                let mut id = json!("");
                while let Some(m) = p.next() {
                    if m["t"] == "login_ask" {
                        id = m["id"].clone();
                        let g = p.owner.grant(id.as_str().unwrap(), now_ms() / 1000 + 3600, "use", &["ask-1", "ask-2"]);
                        p.send(g);
                    } else if m["t"] == "login_used" {
                        p.send(json!({"t": "login_end", "id": "other"}));
                        p.send(json!({"t": "login_end", "id": id}));
                        e.add();
                    }
                }
            }
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        up.wait(w, 1, 20);
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1", "ask-2"], "purpose": "use", "reason": "r"}));
        m.tool(w, "vulti_get", json!({"id": "ask-1"}));
        ended.wait(w, 1, 20);
        std::thread::sleep(Duration::from_millis(500));
        m.tool(w, "vulti_get", json!({"id": "ask-1"}));
        m.tool(w, "vulti_get", json!({"id": "ask-2"}));
        m.end(w);
        w.state();
    }),
    ("sync, asks that were there first", |w| {
        w.joined();
        w.peers(&[]);
        let mut m = w.mcp();
        m.tool(w, "vulti_need_code", json!({"site": "bank.example.co.uk", "wait_seconds": 0}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1"], "purpose": "use", "reason": "early", "wait_seconds": 0}));
        // A locked owner device holds the ask for a code, and stays until it is answered.
        let answered = Count::default();
        let a = answered.clone();
        let (port, done) = w.host(move |_, p| {
            if !p.sync(0) {
                return;
            }
            if let Some(h) = p.until("share_hello") {
                p.send(json!({"t": "share_held", "asks": [h["asks"][0]["id"], "not mine"]}));
                std::thread::sleep(Duration::from_millis(1200));
                p.send(json!({"t": "code_give", "id": h["asks"][0]["id"], "code": "00112233", "until": now_ms() / 1000 + 20}));
                a.add();
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        done.wait(w, 1, 20);
        answered.wait(w, 1, 1);
        m.tool(w, "vulti_status", json!({}));
        m.end(w);
        w.state();
    }),
    ("mcp, too many asks", |w| {
        w.joined();
        w.peers(&[]);
        let mut m = w.mcp();
        for k in 0..12 {
            m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1"], "purpose": "use", "reason": format!("{k} {}", "é\u{1F600}".repeat(120)), "wait_seconds": 0}));
        }
        m.tool(w, "vulti_need_logins", json!({"logins": [], "purpose": "use", "reason": "r", "wait_seconds": 0}));
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1"], "purpose": "play", "reason": "r", "wait_seconds": 0}));
        // What an owner that comes now is asked: the last one only.
        let (port, done) = w.host(|_, p| {
            if p.sync(0) && p.until("share_hello").is_some() {
                p.send(json!({"t": "sync_none"}));
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        done.wait(w, 1, 20);
        m.end(w);
    }),
    ("sync, killed after a late grant", |w| {
        w.joined();
        let (up, given) = (Count::default(), Count::default());
        let (u, g) = (up.clone(), given.clone());
        let port = w.owner.listen(move |_, p| {
            if unlocked(p, 2, 1) {
                u.add();
                if let Some(m) = p.until("login_ask") {
                    // The call has its answer long before the owner has read it.
                    std::thread::sleep(Duration::from_millis(1500));
                    let o = p.owner.clone();
                    p.send(o.grant(m["id"].as_str().unwrap(), now_ms() / 1000 + 3600, "use", &["ask-1"]));
                    g.add();
                }
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        up.wait(w, 1, 20);
        m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1"], "purpose": "use", "reason": "r", "wait_seconds": 0}));
        given.wait(w, 1, 20);
        std::thread::sleep(Duration::from_millis(1000));
        // run.sh is only a shell around the original that it starts with exec.
        m.child.kill().unwrap();
        m.end(w);
        w.state();
        w.peers(&[]);
        let mut m = w.mcp();
        m.tool(w, "vulti_get", json!({"id": "ask-1"}));
        m.end(w);
    }),
    ("sync, files", |w| {
        w.joined();
        let (port, done) = w.host(|_, p| {
            let o = p.owner.clone();
            if p.sync(0) && p.until("share_hello").is_some() {
                let blob = vec![9u8; 50_000];
                let id = file_blob_id(blob.clone());
                let mut m = o.sealed(o.package(2, 1));
                m["blobs"] = json!([id, "e".repeat(64)]);
                p.send(m);
                p.until("blob_want");
                p.send(json!({"t": "blob_want", "ids": [id, "x"]}));
                p.until("blob_none");
                p.until("blob_none");
                p.send(json!({"t": "blob", "id": id, "seq": 0, "data": b64(&blob[..30_000]), "last": false}));
                p.send(json!({"t": "ping"}));
                p.send(json!({"t": "blob", "id": id, "seq": 1, "data": b64(&blob[30_000..]), "last": true}));
                p.send(json!({"t": "blob_none", "id": "e".repeat(64)}));
                p.until("share_done");
                // The same again: nothing is asked for.
                let mut m = o.sealed(o.package(3, 1));
                m["blobs"] = json!([id]);
                p.send(m);
                p.until("share_done");
                p.send(json!({"t": "bye"}));
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        let mut m = w.mcp();
        done.wait(w, 1, 20);
        m.tool(w, "vulti_get", json!({"site": "github"}));
        m.end(w);
        w.state();
    }),
    ("sync, a package that waits over a restart", |w| {
        w.joined();
        let (port, done) = w.host(|_, p| {
            let o = p.owner.clone();
            if p.sync(2) && p.until("share_hello").is_some() {
                let mut q = o.package(4, 4);
                q.logins.push(login("id-n", "news-site.org", "ann", "made-up-n", "", false));
                p.send(o.sealed(q));
                p.until("share_done");
                // One that is older comes too late.
                p.send(o.sealed(o.package(3, 9)));
                p.until("share_done");
                p.send(json!({"t": "bye"}));
            }
            p.rest();
        });
        w.peers(&[("phone", port, true)]);
        let m = w.mcp();
        done.wait(w, 1, 20);
        m.end(w);
        w.state();
        w.peers(&[]);
        let mut m = w.mcp();
        m.tool(w, "vulti_get", json!({"site": "news-site"}));
        m.end(w);
        w.state();
    }),
    ("damaged files", |w| {
        w.joined();
        w.peers(&[]);
        let keep = w.dir.join("whole");
        copy(&w.agent(), &keep);
        let files = [
            "name.txt", "store/member.json", "store/member/main.vault", "store/member/package.bin", "store/member/quick.bin", "store/member/waiting.bin",
            "store/owner-keys.json", "grants.json", "saves.json",
        ];
        for f in files {
            for (what, bytes) in [("empty", &b""[..]), ("cut", b"{\"v\":1,"), ("noise", &[0xf0, 0x9f, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21])] {
                let _ = std::fs::remove_dir_all(w.agent());
                copy(&keep, &w.agent());
                w.write(f, bytes);
                w.log.push(format!("{f} {what}"));
                w.run(&["status"]);
                let mut m = w.mcp();
                m.tool(w, "vulti_list", json!({}));
                m.tool(w, "vulti_get", json!({"site": "github"}));
                m.tool(w, "vulti_add", json!({"site": "x.example.org", "username": "u", "password": "made-up-x"}));
                m.end(w);
                w.state();
            }
        }
    }),
    ("damaged keys", |w| {
        w.joined();
        w.peers(&[]);
        let keep = w.dir.join("whole");
        copy(&w.agent(), &keep);
        for f in ["secrets/identity.key", "secrets/device.key", "secrets/identity-pq.key"] {
            for bytes in [&b""[..], &[0, 67, 1, 2, 3], &[9; 134]] {
                let _ = std::fs::remove_dir_all(w.agent());
                copy(&keep, &w.agent());
                w.write(f, bytes);
                w.log.push(format!("{f} of {} bytes", bytes.len()));
                w.run(&["status"]);
                w.state();
            }
        }
    }),
    ("half-written files", |w| {
        w.joined();
        for f in ["store/.0123456789abcdef0123456789abcdef.tmp", "store/member/.0123456789abcdef0123456789abcdef.tmp", "store/inbox/x.tmp"] {
            let _ = std::fs::create_dir_all(w.agent().join("store/inbox"));
            w.write(f, b"half");
        }
        std::fs::create_dir_all(w.agent().join("store/0123.tmp")).unwrap();
        w.write("store/0123.tmp/x", b"half");
        w.run(&["status"]);
        w.state();
    }),
    ("the original's files", |w| cross(w, 0)),
    ("Blood's files", |w| cross(w, 1)),
];

/// Files made by program `first`, then used by this one: joined, a package
/// that waits, saves not delivered, a grant.
fn cross(w: &mut World, first: usize) {
    let me = std::mem::replace(&mut w.program, w.both[first].clone());
    let quiet = w.log.len();
    w.joined();
    let up = Count::default();
    let u = up.clone();
    let (port, done) = w.host(move |_, p| {
        if unlocked(p, 2, 1) {
            u.add();
            while let Some(m) = p.next() {
                if m["t"] == "login_ask" {
                    let o = p.owner.clone();
                    let g = o.grant(m["id"].as_str().unwrap(), now_ms() / 1000 + 3600, "use", &["ask-1"]);
                    p.send(g);
                    let mut q = o.package(3, 1);
                    q.logins.push(login("id-n", "news-site.org", "ann", "made-up-n", "", false));
                    p.send(o.sealed(q));
                    p.until("share_done");
                }
            }
        }
    });
    w.peers(&[("phone", port, true)]);
    let mut m = w.mcp();
    up.wait(w, 1, 20);
    let allowed = m.tool(w, "vulti_need_logins", json!({"logins": ["ask-1"], "purpose": "use", "reason": "r"}));
    std::thread::sleep(Duration::from_millis(1500));
    w.peers(&[]);
    m.tool(w, "vulti_generate_password", json!({}));
    m.end(w);
    done.wait(w, 1, 20);
    // What the first did is compared elsewhere.
    w.log.truncate(quiet);
    w.program = me;
    assert!(allowed.contains("Allowed until"), "the first program has its grant");
    assert!(w.agent().join("store/member/waiting.bin").exists(), "a package waits");
    assert!(w.agent().join("grants.json").exists(), "the grant is kept");
    w.state();
    let mut m = w.mcp();
    m.tool(w, "vulti_get", json!({"id": "ask-1"}));
    m.tool(w, "vulti_get", json!({"site": "news-site"}));
    m.tool(w, "vulti_edit", json!({"id": "id-a", "password": "made-up-30"}));
    m.tool(w, "vulti_get", json!({"site": "github"}));
    m.end(w);
    w.state();
    // Known by its keys: the owner's device names it, and it the owner.
    let (port, done) = w.host(|_, p| {
        unlocked(p, 9, 1);
        p.send(json!({"t": "bye"}));
        p.rest();
    });
    w.peers(&[("phone", port, true)]);
    let m = w.mcp();
    done.wait(w, 1, 20);
    m.end(w);
    w.run(&["status"]);
    w.state();
}

fn copy(from: &Path, to: &Path) {
    let _ = std::fs::create_dir_all(to);
    std::fs::set_permissions(to, std::fs::metadata(from).unwrap().permissions()).unwrap();
    for f in std::fs::read_dir(from).unwrap().flatten() {
        let t = to.join(f.file_name());
        if f.metadata().unwrap().is_dir() { copy(&f.path(), &t) } else { std::fs::copy(f.path(), t).map(|_| ()).unwrap() }
    }
}

/// The ids of the saves in saves.json, wherever they are.
fn find_ids(v: &Value, out: &mut Vec<String>) {
    match v {
        Value::Array(a) => a.iter().for_each(|x| find_ids(x, out)),
        Value::Object(o) => {
            if let Some(Value::String(s)) = o.get("id") {
                out.push(s.clone());
            }
            o.values().for_each(|x| find_ids(x, out));
        }
        _ => {}
    }
}

/// The lines of only one of them, each with the heading (a line with no kind) it is under.
fn diff(a: &[String], b: &[String]) -> Vec<String> {
    let mut t = vec![vec![0u32; b.len() + 1]; a.len() + 1];
    for i in (0..a.len()).rev() {
        for j in (0..b.len()).rev() {
            t[i][j] = if a[i] == b[j] { t[i + 1][j + 1] + 1 } else { t[i + 1][j].max(t[i][j + 1]) };
        }
    }
    let (mut i, mut j, mut out) = (0, 0, vec![]);
    while i < a.len() || j < b.len() {
        if i < a.len() && j < b.len() && a[i] == b[j] {
            (i, j) = (i + 1, j + 1);
        } else if i < a.len() && (j == b.len() || t[i + 1][j] >= t[i][j + 1]) {
            out.push(format!("{i} original {}", a[i]));
            i += 1;
        } else {
            out.push(format!("{i} blood    {}", b[j]));
            j += 1;
        }
    }
    out
}

/// A reply whose words the tools (blood/helpers/agent, of Vulti 336499a) have
/// from before the original here (3f6bfc16): what it says without them.
fn older(l: &str) -> Option<String> {
    let from = ["Saved the new password", "Cancelled: "].iter().find_map(|t| l.find(t))?;
    let end = l.find(" not yet delivered").map_or("", |i| &l[l[..i].rfind('(').unwrap_or(i)..]);
    Some(format!("{}{end}", &l[..from + 9]))
}

fn main() {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    let verbose = args.first().is_some_and(|a| a == "-v");
    if verbose {
        args.remove(0);
    }
    let base = std::env::temp_dir().join(format!("agentnet-{}-{}", now_ms(), std::process::id()));
    let programs = [PathBuf::from(&args[0]), PathBuf::from(&args[1])];
    let (mut bad, mut ran, mut lines, mut words, mut differ, mut byes) = (0, 0, 0, 0, 0, 0);
    for (name, play) in SCENARIOS {
        if args.len() > 2 && !args[2..].iter().any(|a| name.contains(&**a)) {
            continue;
        }
        let logs: Vec<Vec<String>> = std::thread::scope(|s| {
            let runs: Vec<_> = (0..2).map(|k| {
                let both = programs.clone();
                let dir = base.join(format!("{}-{k}", name.replace([' ', ','], "-")));
                s.spawn(move || {
                    let mut w = World::new(both, k, dir, Owner::new(logins(), ask_first()));
                    play(&mut w);
                    w.owner.end();
                    w.log
                })
            }).collect();
            runs.into_iter().map(|r| r.join().unwrap_or(vec!["the scenario failed".into()])).collect()
        });
        ran += 1;
        lines += logs[0].len();
        let mut logs = logs;
        for i in 0..logs[0].len().min(logs[1].len()) {
            if logs[0][i] != logs[1][i] && older(&logs[0][i]).is_some() && older(&logs[0][i]) == older(&logs[1][i]) {
                words += 1;
                logs[1][i] = logs[0][i].clone();
            }
        }
        // Leaving, the original at times closes before its goodbye is out, also
        // when it is compared with itself; the Blood one always says it.
        let bye = "sealed t=\"bye\" ";
        let all = diff(&logs[0], &logs[1]);
        if !all.is_empty() && all.iter().all(|l| l.ends_with(&format!("blood    {bye}"))) {
            byes += all.len();
            logs[1] = logs[0].clone();
        }
        // One that could not be played proves nothing.
        let same = logs[0] == logs[1] && !logs[0].iter().any(|l| l == "the scenario failed");
        println!("{} {name} ({} lines)", if same { "same" } else { "DIFFERS" }, logs[0].len());
        if verbose {
            logs[0].iter().for_each(|l| println!("    {l}"));
        }
        if !same {
            bad += 1;
            for l in diff(&logs[0], &logs[1]) {
                differ += 1;
                println!("    {l}");
            }
        }
    }
    println!("{ran} scenarios, {lines} lines compared, {bad} scenarios and {differ} lines differ; {words} replies of the tools in their older words, {byes} goodbyes the original left out");
    let _ = std::fs::remove_dir_all(&base);
    std::process::exit(i32::from(bad > 0));
}
