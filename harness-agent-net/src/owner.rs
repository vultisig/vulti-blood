//! The owner's devices, as a script plays them: real sessions, packages, grants
//! and a real (made-up) vault from vulti-ffi, on a socket of this Mac. Every
//! message an agent sends is opened and written down, with what must differ from
//! run to run (keys, seals, ids, times) said by its kind; no password is.
use crate::keys::{Device, Identity};
use serde_json::{json, Map, Value};
use sha2::Digest;
use std::collections::HashMap;
use std::io::{Read, Write};
use std::net::{Shutdown, TcpListener, TcpStream};
use std::sync::atomic::{AtomicBool, Ordering::SeqCst};
use std::sync::{Arc, Mutex};
use std::time::Duration;
use vulti_ffi::*;

pub fn b64(b: &[u8]) -> String {
    const T: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    b.chunks(3)
        .flat_map(|c| {
            let n = u32::from(c[0]) << 16 | u32::from(*c.get(1).unwrap_or(&0)) << 8 | u32::from(*c.get(2).unwrap_or(&0));
            (0..4).map(move |i| if i > c.len() { '=' } else { T[(n >> (18 - 6 * i) & 63) as usize] as char })
        })
        .collect()
}

pub fn unb64(s: &str) -> Vec<u8> {
    let (mut n, mut bits, mut out) = (0u32, 0, vec![]);
    for c in s.bytes().filter(|c| *c != b'=') {
        let v = match c {
            b'A'..=b'Z' => c - b'A',
            b'a'..=b'z' => c - b'a' + 26,
            b'0'..=b'9' => c - b'0' + 52,
            b'+' => 62,
            _ => 63,
        };
        n = n << 6 | u32::from(v);
        bits += 6;
        if bits >= 8 {
            bits -= 8;
            out.push((n >> bits) as u8);
        }
    }
    out
}

/// A text told by its hash: enough to compare, nothing to read.
pub fn mark(s: &str) -> String {
    if s.is_empty() { "-".into() } else { sha2::Sha256::digest(s)[..4].iter().map(|b| format!("{b:02x}")).collect() }
}

pub struct Owner {
    pub ids: Vec<Arc<Identity>>,
    pub vault: Vec<u8>,
    unlocked: Arc<UnlockedVault>,
    /// The owner devices' own keys: a save's notes are sealed to them.
    pub notes: Vec<Arc<Device>>,
    pub member: String,
    /// What the agent said its key is, and who it is.
    pub key: Mutex<Vec<u8>>,
    pub agent: Mutex<Vec<u8>>,
    pub logins: Vec<Entry>,
    pub ask_first: Vec<AskFirstLogin>,
    pub said: Mutex<Vec<String>>,
    stop: AtomicBool,
}

pub fn login(id: &str, host: &str, user: &str, pw: &str, notes: &str, owner_code: bool) -> Entry {
    Entry { id: id.into(), host: host.into(), username: user.into(), password: pw.into(), notes: notes.into(), quick: true, owner_code, ..Entry::default() }
}

pub fn new_vault() -> (Vec<u8>, Arc<UnlockedVault>) {
    let context = b"vb-agent-net".to_vec();
    let all: Vec<_> = [1, 4, 5].iter().map(|id| (*id, SetupSession::one_device(*id, context.clone()).unwrap())).collect();
    let dealings = all.iter().map(|(_, s)| s.dealing().unwrap()).collect();
    let mine: HashMap<u8, Vec<u8>> = all.iter().map(|(id, s)| (*id, s.share_for(1).unwrap())).collect();
    let share = all[0].1.finalize(dealings, mine).unwrap();
    let v = create_vault_unlocked(&share).unwrap();
    (v.vault.to_bytes().unwrap(), v.unlocked)
}

impl Owner {
    pub fn new(logins: Vec<Entry>, ask_first: Vec<AskFirstLogin>) -> Arc<Owner> {
        let (vault, unlocked) = new_vault();
        Arc::new(Owner {
            ids: (0..3).map(|_| Arc::new(Identity::generate())).collect(),
            vault,
            unlocked,
            notes: (0..2).map(|_| Arc::new(Device::generate())).collect(),
            member: "member-1".into(),
            key: Mutex::default(),
            agent: Mutex::default(),
            logins,
            ask_first,
            said: Mutex::default(),
            stop: AtomicBool::new(false),
        })
    }

    pub fn say(&self, s: String) {
        self.said.lock().unwrap().push(s);
    }

    pub fn package(&self, version: u64, seq: u64) -> SharePackage {
        SharePackage {
            vault: self.vault.clone(),
            roster: self.ids.iter().enumerate().map(|(i, k)| (i as u8 + 1, own_identity(k.clone()).unwrap())).collect(),
            from: "Ann's phone".into(),
            member: self.member.clone(),
            seq,
            logins: self.logins.clone(),
            version,
            note_keys: self.notes.iter().map(|d| d.public.clone()).collect(),
            ask_first: self.ask_first.clone(),
        }
    }

    /// `share_package`, sealed to the agent.
    pub fn sealed(&self, p: SharePackage) -> Value {
        let (version, seq) = (p.version, p.seq);
        let key = self.key.lock().unwrap().clone();
        json!({"t": "share_package", "package": b64(&seal_share_package(key, p).unwrap()), "version": version, "seq": seq})
    }

    pub fn grant(&self, ask: &str, until: u64, purpose: &str, ids: &[&str]) -> Value {
        let logins = self.ask_first.iter().filter(|a| ids.contains(&&*a.id)).map(|a| GrantLogin {
            id: a.id.clone(), host: a.host.clone(), username: a.username.clone(), password: format!("granted-{}", a.id), notes: "a note".into(),
            kind: a.kind.clone(), title: a.title.clone(), key_type: a.key_type.clone(), passphrase: String::new(), public: String::new(),
        });
        let g = LoginGrant { id: ask.into(), member: self.member.clone(), until, purpose: purpose.into(), logins: logins.collect() };
        json!({"t": "login_grant", "id": ask, "grant": b64(&seal_login_grant(self.key.lock().unwrap().clone(), g).unwrap())})
    }

    /// A listener whose every connection is given to `script`, with its number.
    pub fn listen(self: &Arc<Self>, mut script: impl FnMut(usize, &mut Peer) + Send + 'static) -> u16 {
        let l = TcpListener::bind("127.0.0.1:0").unwrap();
        l.set_nonblocking(true).unwrap();
        let port = l.local_addr().unwrap().port();
        let me = self.clone();
        std::thread::spawn(move || {
            let mut n = 0;
            while !me.stop.load(SeqCst) {
                let Ok((s, _)) = l.accept() else {
                    std::thread::sleep(Duration::from_millis(5));
                    continue;
                };
                s.set_nonblocking(false).unwrap();
                s.set_nodelay(true).unwrap();
                s.set_read_timeout(Some(Duration::from_secs(40))).unwrap();
                let mut p = Peer { s, session: None, owner: me.clone(), quiet: false };
                script(n, &mut p);
                n += 1;
            }
        });
        port
    }

    pub fn end(&self) {
        self.stop.store(true, SeqCst);
    }

    /// An inner message as it is written down.
    fn told(&self, m: &Map<String, Value>) -> Option<String> {
        let t = m.get("t").and_then(Value::as_str).unwrap_or("?");
        if t == "ping" {
            return None;
        }
        // Between the first and the last they depend on the clock.
        if t == "share_progress" && m["done"] != json!(0) && m["done"] != m["total"] {
            return None;
        }
        let mut out = String::new();
        for (k, v) in m {
            let s = match (k.as_str(), v) {
                ("key", Value::String(s)) => format!("key of {}", unb64(s).len()),
                ("mark", Value::String(s)) if *s == mark8(&self.vault) => "the vault's".into(),
                ("mark", Value::String(s)) if s.len() == 16 => "another vault's".into(),
                ("saves", Value::Array(a)) => {
                    let mut all: Vec<String> = a.iter().map(|s| self.save(&unb64(s.as_str().unwrap_or("")))).collect();
                    all.sort();
                    format!("[{}]", all.join("; "))
                }
                ("notes", Value::Array(a)) => {
                    let mut all: Vec<String> = a.iter().map(|n| self.note(n)).collect();
                    all.sort();
                    format!("[{}]", all.join("; "))
                }
                ("asks" | "login_asks", Value::Array(a)) => {
                    let all: Vec<String> = a.iter().map(|x| ask(x.as_object().unwrap())).collect();
                    format!("[{}]", all.join("; "))
                }
                ("used", Value::Array(a)) | ("login_used", Value::Array(a)) => {
                    let all: Vec<String> = a.iter().map(|x| format!("{} at {}", x["id"], x["at"].is_u64())).collect();
                    format!("[{}]", all.join("; "))
                }
                ("id", Value::String(s)) if s.len() == 36 => "an id".into(),
                ("seq", v) if t == "share_hello" => format!("{v}"),
                _ => v.to_string(),
            };
            out.push_str(&format!("{k}={s} "));
        }
        Some(out)
    }

    fn save(&self, sealed: &[u8]) -> String {
        match self.unlocked.open_entry(sealed.to_vec()) {
            Err(_) => "does not open".into(),
            Ok(e) => format!(
                "id {} host {} user {} pw {} notes {} edit_of {:?} factor {:?} keeps {} retired {} label {:?} changes {:?} line {} quick {} dated {}",
                e.id.len(), e.host, e.username, mark(&e.password), mark(&e.notes), e.edit_of,
                e.second_factor.map(|f| (f.method, f.detail)), e.keeps_password, e.retired_at != 0, e.label, e.changes, mark(&e.note_line),
                e.quick, e.created_at != 0 && e.created_at == e.updated_at
            ),
        }
    }

    fn note(&self, n: &Value) -> String {
        let mut all: Vec<String> = n.as_object().into_iter().flatten().map(|(k, v)| {
            let whose = self.notes.iter().position(|d| sha2::Sha256::digest(&d.public)[..8].iter().map(|b| format!("{b:02x}")).collect::<String>() == *k);
            format!("{whose:?} {}", unb64(v.as_str().unwrap_or("")).len())
        }).collect();
        all.sort();
        all.join(",")
    }
}

fn mark8(vault: &[u8]) -> String {
    sha2::Sha256::digest(vault)[..8].iter().map(|b| format!("{b:02x}")).collect()
}

fn ask(m: &Map<String, Value>) -> String {
    m.iter().map(|(k, v)| if k == "id" { "id ".into() } else { format!("{k}={v} ") }).collect()
}

/// One connection from an agent.
pub struct Peer {
    pub s: TcpStream,
    session: Option<Arc<SecureSession>>,
    pub owner: Arc<Owner>,
    /// What it sends now is not written down.
    pub quiet: bool,
}

impl Peer {
    pub fn raw(&mut self, bytes: &[u8]) {
        let _ = self.s.write_all(bytes);
    }

    fn frame(&mut self, m: &Value) {
        let j = m.to_string();
        let mut b = (j.len() as u32).to_be_bytes().to_vec();
        b.extend(j.as_bytes());
        self.raw(&b);
    }

    /// In the clear before the session opens, sealed (a raw frame) after.
    pub fn send(&mut self, m: Value) {
        match &self.session {
            None => self.frame(&m),
            Some(s) => {
                let j = m.to_string();
                let mut plain = (j.len() as u32).to_be_bytes().to_vec();
                plain.extend(j.as_bytes());
                self.sealed(&s.seal(plain).unwrap());
            }
        }
    }

    /// `sealed` as a raw frame.
    pub fn sealed(&mut self, sealed: &[u8]) {
        let mut b = (1 << 24 | sealed.len() as u32).to_be_bytes().to_vec();
        b.extend(sealed);
        self.raw(&b);
    }

    /// The bytes `send` would write.
    pub fn packed(&self, m: &Value) -> Vec<u8> {
        let j = m.to_string();
        let mut plain = (j.len() as u32).to_be_bytes().to_vec();
        plain.extend(j.as_bytes());
        let sealed = self.session.as_ref().unwrap().seal(plain).unwrap();
        let mut b = (1 << 24 | sealed.len() as u32).to_be_bytes().to_vec();
        b.extend(sealed);
        b
    }

    /// Sealed, whatever `plain` is.
    pub fn seal(&mut self, plain: &[u8]) {
        let s = self.session.as_ref().unwrap().seal(plain.to_vec()).unwrap();
        self.sealed(&s);
    }

    /// Sealed in the JSON form, as an older app.
    pub fn send_json(&mut self, m: Value) {
        let s = self.session.as_ref().unwrap().seal(m.to_string().into_bytes()).unwrap();
        self.frame(&json!({"t": "s", "c": b64(&s)}));
    }

    /// The next message, written down; none when the agent closed or is silent.
    pub fn next(&mut self) -> Option<Map<String, Value>> {
        let mut h = [0; 4];
        if self.s.read_exact(&mut h).is_err() {
            if !self.quiet {
                self.owner.say("closed".into());
            }
            return None;
        }
        let n = u32::from_be_bytes(h);
        let raw = n >> 24 == 1;
        let mut b = vec![0; (n & 0xff_ffff) as usize];
        self.s.read_exact(&mut b).ok()?;
        let outer = |v: &Map<String, Value>| {
            let all: Vec<String> = v.iter().map(|(k, v)| match v {
                // A signature in it is of one of a few lengths.
                Value::String(s) if k == "response" => format!("{k}:{}00", s.len() / 100),
                Value::String(s) if k != "t" && k != "reason" => format!("{k}:{}", s.len()),
                _ => format!("{k}={v}"),
            }).collect();
            all.join(" ")
        };
        let m: Map<String, Value> = if raw {
            let plain = self.session.as_ref()?.open(b).ok()?;
            let n = u32::from_be_bytes(plain[..4].try_into().ok()?) as usize;
            serde_json::from_slice(&plain[4..4 + n]).ok()?
        } else {
            let v: Map<String, Value> = serde_json::from_slice(&b).ok()?;
            if v["t"] != "s" {
                if !self.quiet {
                    self.owner.say(format!("clear {}", outer(&v)));
                }
                return Some(v);
            }
            serde_json::from_slice(&self.session.as_ref()?.open(unb64(v["c"].as_str()?)).ok()?).ok()?
        };
        if !self.quiet {
            if let Some(s) = self.owner.told(&m) {
                self.owner.say(format!("{} {s}", if raw { "sealed" } else { "sealed json" }));
            }
        }
        if m["t"] == "share_hello" {
            *self.owner.key.lock().unwrap() = unb64(m["key"].as_str().unwrap_or(""));
        }
        Some(m)
    }

    /// The next message with this `t`; the others are written down.
    pub fn until(&mut self, t: &str) -> Option<Map<String, Value>> {
        loop {
            let m = self.next()?;
            if m["t"] == t {
                return Some(m);
            }
        }
    }

    pub fn finish(&mut self, i: &SessionInitiator, hello: &Map<String, Value>, flags: Value, allowed: Option<Vec<Vec<u8>>>) -> bool {
        let Ok(r) = i.finish(unb64(hello["response"].as_str().unwrap_or("")), allowed) else { return false };
        let mut m = json!({"t": "finish", "finish": b64(&r.finish_message)});
        for (k, v) in flags.as_object().unwrap() {
            m[k] = v.clone();
        }
        self.frame(&m);
        *self.owner.agent.lock().unwrap() = r.session.peer_identity();
        self.session = Some(r.session);
        true
    }

    /// A share host's answer to `hello`.
    pub fn open(&mut self, i: &SessionInitiator) -> bool {
        self.until("hello").is_some_and(|h| self.finish(i, &h, json!({"raw": 1, "pack": 1, "sketch": 1}), None))
    }

    /// An automatic-sync host: its offer, and the session.
    pub fn sync(&mut self, who: usize) -> bool {
        let i = SessionInitiator::new(SessionPurpose::Sync, self.owner.ids[who].clone()).unwrap();
        self.frame(&json!({"t": "offer", "qr": i.qr()}));
        let agent = self.owner.agent.lock().unwrap().clone();
        self.until("hello").is_some_and(|h| self.finish(&i, &h, json!({"raw": 1, "pack": 1, "sketch": 1}), Some(vec![agent])))
    }

    /// Until the agent has closed.
    pub fn rest(&mut self) {
        while self.next().is_some() {}
    }

    pub fn close(&mut self) {
        let _ = self.s.shutdown(Shutdown::Both);
    }
}
