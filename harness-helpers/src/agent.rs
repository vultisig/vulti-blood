//! The remote agent's oracle, Vulti's Kotlin as it is (../kotlin), and seeded
//! tool calls.
use crate::core::World;
use std::io::{Read, Write};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};
use std::sync::{Arc, Mutex};
use vb_kit::Rng;

pub type Shared = Arc<Mutex<World>>;

/// The JVM of `JAVA_HOME`, else Homebrew's 17, the version Vulti builds with.
pub fn java() -> PathBuf {
    std::env::var_os("JAVA_HOME").map_or("/opt/homebrew/opt/openjdk@17".into(), PathBuf::from).join("bin/java")
}

pub fn jar() -> PathBuf {
    let p = PathBuf::from(std::env::var("VB_HELPERS_KT").expect("VB_HELPERS_KT: the folder kotlin/build.sh wrote")).join("agent.jar");
    assert!(p.exists(), "no {}: run kotlin/build.sh", p.display());
    p
}

fn read_frame(s: &mut impl Read) -> std::io::Result<Vec<u8>> {
    let mut n = [0; 4];
    s.read_exact(&mut n)?;
    let mut b = vec![0; u32::from_be_bytes(n) as usize];
    s.read_exact(&mut b)?;
    Ok(b)
}

fn write_frame(s: &mut impl Write, b: &[u8]) {
    s.write_all(&[&(b.len() as u32).to_be_bytes()[..], b].concat()).unwrap();
    s.flush().unwrap();
}

/// Answers a core's calls on a socket, from whichever world is set.
pub fn listen(path: &Path, world: Arc<Mutex<Shared>>) {
    let l = UnixListener::bind(path).unwrap();
    std::thread::spawn(move || {
        for s in l.incoming() {
            let (mut s, world) = (s.unwrap(), world.clone());
            std::thread::spawn(move || {
                while let Ok(call) = read_frame(&mut s) {
                    let w = world.lock().unwrap().clone();
                    let a = w.lock().unwrap().frame(&call);
                    write_frame(&mut s, &a);
                }
            });
        }
    });
}

/// A core at a socket, for an agent that is a process of its own.
/// It leaves no copy of the call: the scan for secrets counts them all.
pub fn call(s: &mut UnixStream, call: &[u8]) -> Vec<u8> {
    s.write_all(&(call.len() as u32).to_be_bytes()).unwrap();
    s.write_all(call).unwrap();
    read_frame(s).expect("the core answers")
}

pub struct Kotlin {
    child: Child,
    input: ChildStdin,
    output: ChildStdout,
    pub world: Arc<Mutex<Shared>>,
}

impl Kotlin {
    pub fn start(sock: &Path) -> Kotlin {
        let world = Arc::new(Mutex::new(Arc::new(Mutex::new(World::new(0, 0)))));
        listen(sock, world.clone());
        let mut child = Command::new(java()).env_clear().args(["-Xmx512m", "-cp"]).arg(jar())
            .args(["com.vulti.desktop.agent.MainKt", "steps"]).arg(sock)
            .stdin(Stdio::piped()).stdout(Stdio::piped()).spawn().unwrap();
        Kotlin { input: child.stdin.take().unwrap(), output: child.stdout.take().unwrap(), child, world }
    }

    fn step(&mut self, kind: u8, b: &[u8]) -> Vec<u8> {
        write_frame(&mut self.input, &[&[kind], b].concat());
        read_frame(&mut self.output).expect("the Kotlin agent answers")
    }

    pub fn open(&mut self, dir: &str) {
        self.step(b'O', dir.as_bytes());
    }

    pub fn line(&mut self, line: &[u8]) -> Option<Vec<u8>> {
        let b = self.step(b'L', line);
        (b[0] == b'R').then(|| b[1..].to_vec())
    }

    pub fn stop(self) {
        let Kotlin { mut child, input, .. } = self;
        drop(input);
        assert!(child.wait().unwrap().success());
    }
}

// -------------------------------------------------------------------- lines

fn q(s: &str) -> String {
    serde_json::to_string(s).unwrap()
}

/// A login of the world's, or one that is not.
fn which(r: &mut Rng, w: &World) -> (String, String, String) {
    let n = (w.logins.len() + w.ask.len()) as u64;
    let granted = w.granted_logins();
    let (id, mut site, mut user) = if !granted.is_empty() && r.chance(1, 2) {
        let a = r.pick(&granted);
        (a.id.clone(), a.host.clone(), a.username.clone())
    } else if n > 0 && !r.chance(1, 12) {
        let k = r.below(n) as usize;
        match w.logins.get(k) {
            Some(l) => (l.id.clone(), l.host.clone(), l.username.clone()),
            None => {
                let a = &w.ask[k - w.logins.len()];
                (a.id.clone(), a.host.clone(), a.username.clone())
            }
        }
    } else {
        (r.pick(&["none", "0000", " "]).to_string(), r.pick(&["nowhere.com", "", "not a site", "GitHub"]).to_string(), "nobody".to_string())
    };
    match r.below(12) {
        0 => site = format!("https://{site}/login?x=1#y"),
        1 => site = site.to_uppercase(),
        2 => site = format!(" {site}\u{a0}"),
        3 => user = format!("{user} "),
        _ => {}
    }
    (id, site, user)
}

fn login_ref(r: &mut Rng, w: &World) -> Vec<String> {
    let (id, site, user) = which(r, w);
    match r.below(10) {
        0..=4 => vec![format!("\"id\":{}", q(&id))],
        5..=8 => vec![format!("\"site\":{}", q(&site)), format!("\"username\":{}", q(&user))],
        _ => vec![format!("\"site\":{}", q(&site))],
    }
}

fn odd(r: &mut Rng) -> &'static str {
    r.pick(&["null", "1", "true", "[]", "{}", "\"\"", "\"  \"", "-1", "1.5", "1e30", "\"7\"", "\"+3\"", "4294967297", "\"\\u0000\"", "\"\\ud83d\\ude00\"", "[null,\"x\",2]"])
}

fn number(r: &mut Rng) -> String {
    match r.below(12) {
        0 => odd(r).into(),
        1 => format!("\"{}\"", r.below(60)),
        2 => format!("{}.7", r.below(60)),
        3 => format!("-{}", r.below(60)),
        4 => r.next_u64().to_string(),
        5 => format!("{}e1", r.below(9)),
        6 => "200".into(),
        _ => r.below(70).to_string(),
    }
}

fn batch(r: &mut Rng, w: &World, label: bool) -> String {
    let n = if r.chance(1, 25) { *r.pick(&[50, 51, 60, 60, 2000, 2001]) } else { r.below(6) };
    let v: Vec<String> = (0..n).map(|_| {
        if n < 100 && r.chance(1, 40) {
            return odd(r).into();
        }
        let (id, ..) = which(r, w);
        if r.chance(1, 2) {
            return q(&id);
        }
        let mut m = login_ref(r, w);
        if label && r.chance(1, 2) {
            m.push(format!("\"label\":{}", q(&a_label(r))));
        }
        format!("{{{}}}", m.join(","))
    }).collect();
    format!("\"logins\":[{}]", v.join(","))
}

fn a_label(r: &mut Rng) -> String {
    r.pick(&["finance", "Home", " work ", "WORK", "other", "Kids' things", "a label that is far too long to keep", "", "two  words", "Bücher"]).to_string()
}

fn factor(r: &mut Rng, m: &mut Vec<String>) {
    let how = *r.pick(&["app", "sms", " email ", "key", "other", "SMS", "", "pigeon"]);
    m.push(format!("\"second_factor\":{}", q(how)));
    if r.chance(1, 2) {
        m.push(format!("\"second_factor_detail\":{}", q(r.pick(&["+1 555 0100", " ann@example.org ", ""]))));
    }
}

/// A tool call, most of them good ones. New passwords are marked as the world's.
pub fn call_line(r: &mut Rng, w: &mut World) -> (String, Vec<String>) {
    let mut m: Vec<String> = vec![];
    let name = *r.pick(&[
        "vulti_list", "vulti_list", "vulti_get", "vulti_get", "vulti_get", "vulti_need_logins", "vulti_need_logins", "vulti_need_logins", "vulti_add",
        "vulti_edit", "vulti_edit", "vulti_edit", "vulti_set_second_factor", "vulti_retire", "vulti_label", "vulti_label", "vulti_note", "vulti_note",
        "vulti_generate_password", "vulti_need_code", "vulti_need_code", "vulti_status", "vulti_status", "vulti_cancel", "vulti_cancel", "vulti_unknown",
    ]);
    match name {
        "vulti_list" => {
            if r.chance(1, 2) {
                m.push(format!("\"filter\":{}", q(r.pick(&["needs_change", "breached", "reused", "Weak", "old", "ask_first", "always", "keys", "bad", " keys "]))));
            }
            if r.chance(1, 3) {
                let (id, site, user) = which(r, w);
                let of = [id, site, user, "e".into(), "Key".into()];
                m.push(format!("\"{}\":{}", r.pick(&["query", "site"]), q(r.pick(&of))));
            }
            for k in ["limit", "offset"] {
                if r.chance(1, 3) {
                    m.push(format!("\"{k}\":{}", if k == "limit" && w.ask.len() > 100 { "200".into() } else { number(r) }));
                }
            }
        }
        "vulti_get" => {
            let (id, site, _) = which(r, w);
            if r.chance(1, 2) {
                m.push(format!("\"id\":{}", q(&id)));
            }
            if r.chance(2, 3) {
                m.push(format!("\"site\":{}", q(site.split('.').next().filter(|_| r.chance(1, 3)).unwrap_or(&site))));
            }
        }
        "vulti_need_logins" => {
            // The same ask again, now and then.
            let few: Vec<_> = w.ask.iter().take(r.range(1, 4) as usize).map(|a| q(&a.id)).collect();
            m.push(if r.chance(2, 3) { format!("\"logins\":[{}]", few.join(",")) } else { batch(r, w, false) });
            m.push(format!("\"purpose\":{}", q(r.pick(&["use", "use", "change", "change", "look"]))));
            m.push(format!("\"reason\":{}", q(r.pick(&["to sign in", "to sign in", "to  change\nthem", " ", "\u{2003}", &"x".repeat(300)]))));
            if r.chance(1, 2) {
                m.push(format!("\"wait_seconds\":{}", number(r)));
            }
        }
        "vulti_add" => {
            let (_, site, user) = which(r, w);
            let site = if r.chance(1, 2) { r.pick(&["new.example.com", "https://a@other.org:8443/x", "[::1]:80"]).to_string() } else { site };
            m.extend([format!("\"site\":{}", q(&site)), format!("\"username\":{}", q(&user)), format!("\"password\":{}", q(&w.secret("pw")))]);
            if r.chance(1, 4) {
                factor(r, &mut m);
            }
        }
        "vulti_edit" => {
            m = login_ref(r, w);
            let same = w.may_show();
            let p = if r.chance(1, 5) && !same.is_empty() { r.pick(&same).clone() } else { w.secret("pw") };
            m.push(format!("\"password\":{}", q(&p)));
            if r.chance(1, 4) {
                m.push(format!("\"new_username\":{}", q(r.pick(&["new-name", " ", "", "bob", " spaced "]))));
            }
            if r.chance(1, 5) {
                factor(r, &mut m);
            }
        }
        "vulti_set_second_factor" => {
            m = login_ref(r, w);
            factor(r, &mut m);
        }
        "vulti_retire" => m = if r.chance(1, 3) { vec![batch(r, w, false)] } else { login_ref(r, w) },
        "vulti_label" => {
            m = if r.chance(1, 2) { vec![batch(r, w, true)] } else { login_ref(r, w) };
            if r.chance(5, 6) {
                m.push(format!("\"label\":{}", q(&a_label(r))));
            }
        }
        "vulti_note" => {
            m = login_ref(r, w);
            let notes: Vec<String> = w.logins.iter().map(|l| l.notes.clone()).chain(w.ask.iter().map(|a| a.notes.clone())).collect();
            if r.chance(2, 3) {
                m.push(format!("\"add\":{}", q(r.pick(&["changed after a breach", " two\n lines ", "", "line two", &"n".repeat(500), &"\u{1F600}".repeat(251), "\u{a0}x\u{a0}"]))));
            }
            if r.chance(2, 5) {
                m.push(format!("\"replace\":{}", q(r.pick(&["all new", "", "recovery: ask Ann"]))));
                if !notes.is_empty() {
                    m.push(format!("\"was\":{}", q(r.pick(&notes))));
                }
            }
        }
        "vulti_generate_password" => {
            for k in ["words", "length"] {
                if r.chance(1, 2) {
                    m.push(format!("\"{k}\":{}", if k == "limit" && w.ask.len() > 100 { "200".into() } else { number(r) }));
                }
            }
            if r.chance(1, 2) {
                m.push(format!("\"kind\":{}", q(r.pick(&["words", "characters", "other"]))));
            }
            if r.chance(1, 2) {
                m.push(format!("\"symbols\":{}", r.pick(&["true", "false", "0"])));
            }
        }
        "vulti_need_code" => {
            let coded: Vec<_> = w.logins.iter().filter(|l| l.owner_code).map(|l| (l.host.clone(), l.username.clone())).collect();
            let (_, site, user) = which(r, w);
            let (site, user) = if !coded.is_empty() && r.chance(2, 3) { r.pick(&coded).clone() } else { (site, user) };
            m.push(format!("\"site\":{}", q(&site)));
            if r.chance(1, 2) {
                m.push(format!("\"username\":{}", q(&user)));
            }
            if r.chance(1, 2) {
                m.push(format!("\"wait_seconds\":{}", number(r)));
            }
        }
        "vulti_cancel" => {
            let from = if r.chance(3, 4) { &w.inbox } else { &w.made };
            let id = if from.is_empty() || r.chance(1, 6) { "none".to_string() } else { r.pick(from).clone() };
            m.push(format!("\"save\":{}", q(&id)));
        }
        _ => {}
    }
    // Something of the wrong kind, or missing, or twice.
    if !m.is_empty() && r.chance(1, 12) {
        let k = r.below(m.len() as u64) as usize;
        match r.below(3) {
            0 => {
                m.remove(k);
            }
            1 => m[k] = format!("{}:{}", m[k].split(':').next().unwrap(), odd(r)),
            _ => m.push(format!("{}:{}", m[k].split(':').next().unwrap(), odd(r))),
        }
    }
    (name.into(), m)
}

/// A line for the agent. It may be no good at all.
pub fn line(r: &mut Rng, w: &mut World) -> String {
    let id = match r.below(20) {
        0 => q(r.pick(&["a", "é\"\n", "", "\u{7f}"])),
        1 => r.pick(&["null", "1.5", "[1,{\"a\":\"\\/\"}]", "{\"b\":null}", "true", "-0", "9223372036854775807"]).to_string(),
        _ => r.below(10_000).to_string(),
    };
    let method = if r.chance(9, 10) { "tools/call" } else { *r.pick(&["initialize", "ping", "tools/list", "notifications/initialized", "resources/list", "é\"", ""]) };
    let params = if method == "initialize" {
        format!("{{\"protocolVersion\":{}}}", r.pick(&["\"2025-03-26\"", "\"2024-11-05\"", "\"1999-01-01\"", "7"]))
    } else if r.chance(1, 40) {
        odd(r).to_string()
    } else {
        let (name, m) = call_line(r, w);
        format!("{{\"name\":{},\"arguments\":{{{}}}}}", q(&name), m.join(","))
    };
    let mut m = vec!["\"jsonrpc\":\"2.0\"".to_string(), format!("\"method\":{}", q(method)), format!("\"params\":{params}")];
    if !r.chance(1, 40) {
        m.insert(1, format!("\"id\":{id}"));
    }
    let l = format!("{{{}}}", m.join(","));
    if !r.chance(1, 40) {
        return l;
    }
    // Cut, or a byte changed.
    let mut c: Vec<char> = l.chars().collect();
    let k = r.below(c.len() as u64) as usize;
    match r.below(3) {
        0 => c.truncate(k),
        1 => c[k] = *r.pick(&['"', '\\', '{', '}', ']', ',', '0', '\t', ' ']),
        _ => c.insert(k, *r.pick(&['"', '[', ',', '1', ' '])),
    }
    c.into_iter().collect()
}
