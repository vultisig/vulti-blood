//! SSH keys that two devices sign with together (lib.rs, frost.rs, ssh.rs), and
//! what the agent speaks. Every answer of a session goes through both sides: the
//! commitments are the same bytes, so that Blood's session has the Rust's answer
//! and the Rust's has Blood's; a signature is given only after the Rust's own
//! verification of it (`frost::aggregate`).

use crate::common::*;
use crate::key::{opened, vault};
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_core::rng::OsRng;
use vulti_core::PublicKey;
use vulti_ffi::*;

type Said<T> = std::result::Result<T, VultiError>;

// Made-up roots in which a member's point is the key's tweak taken from the
// identity: moved by the key `NAMED` it is no point. First the holder's own, then the other's.
const NAMED: &[u8] = b"made-up key id!!";
const OWN_GONE: &str = r#"{"id":1,"secret":[217,64,44,123,63,167,77,43,130,33,78,142,249,34,57,47,229,10,6,36,247,106,186,52,182,232,184,45,218,56,144,9],"public":{"epoch":3,"threshold":2,"group_public":"32eb8ac3104e7dadf83b971f8dd4a1bc28a108194e18bed48f8147f197d20494","verification_shares":{"1":"0fe3f0090f6fb9f18b676dbbe5ce5765ce05912f5e906beab1014c1f15197a96","2":"a6b4cc9c72453479131a8a776b8b9af4363fba93a1b76eae5ff732138563eebd"}}}"#;
const OTHER_GONE: &str = r#"{"id":1,"secret":[217,113,80,31,64,126,145,87,188,119,235,233,134,241,78,200,208,197,51,72,140,188,62,50,199,197,151,234,63,45,175,0],"public":{"epoch":3,"threshold":2,"group_public":"32eb8ac3104e7dadf83b971f8dd4a1bc28a108194e18bed48f8147f197d20494","verification_shares":{"1":"4eb4980d2f3955d4a2a9397ec5ff2dd0c84e919322e5e233bfbf65dca3ed63b9","2":"0fe3f0090f6fb9f18b676dbbe5ce5765ce05912f5e906beab1014c1f15197a96"}}}"#;

fn blob(r: Said<Vec<u8>>) -> Answer { or_error(r, |f, b| f.b(b)) }
fn line(r: Said<String>) -> Answer { or_error(r, |f, s| f.s(s)) }
fn bytes(b: Vec<u8>) -> Answer { Some(F::default().b(&b).0) }
fn forget() { GIVEN.lock().unwrap().1.clear(); }
fn some(r: &mut Rng, n: u64) -> Vec<u8> { (0..n).map(|_| r.next() as u8).collect() }

fn put(out: &mut Vec<u8>, s: &[u8]) { out.extend((s.len() as u32).to_be_bytes()); out.extend(s); }

// ------------------------------------------------------------ what is signed

const ALIKE: [&str; 12] = ["git", "root", "a", "u\u{ad}ser", "\u{200b}x", "ünal", "用户", "a b", "\u{202e}abc", "tab\t", "\u{e0001}", "\u{feff}k"];

/// The data of a sign-in with the key `key`; `odd` picks what is not as it should be.
fn login(r: &mut Rng, key: &[u8], odd: u64) -> Vec<u8> {
    let mut d = vec![];
    let n = match odd { 1 => 15, 2 => 65, 3 => 0, _ => *r.pick_of(&[16, 20, 32, 64]) };
    put(&mut d, &some(r, n));
    d.push(if odd == 4 { 51 } else { 50 });
    let user = match odd { 5 => String::new(), 6 => "x".repeat(256), 7 => r.pick(&ALIKE).into(), 8 => "é".repeat(255), _ => r.pick(&["git", "root", "deploy", "ünal", "用户"]).to_string() };
    put(&mut d, if odd == 9 { b"\xff\xfe" } else { user.as_bytes() });
    put(&mut d, if odd == 10 { b"ssh-connections" } else { b"ssh-connection" });
    let bound = r.chance(2);
    put(&mut d, if odd == 11 { b"password" } else if bound { b"publickey-hostbound-v00@openssh.com" } else { b"publickey" });
    d.push((odd != 12) as u8);
    put(&mut d, if odd == 13 { b"ssh-rsa" } else if key.get(4) == Some(&b'e') { b"ecdsa-sha2-nistp256" } else { b"ssh-ed25519" });
    put(&mut d, if odd == 14 { &key[..key.len() / 2] } else { key });
    if bound && odd != 15 { let n = r.below(120); put(&mut d, &some(r, n)); }
    if odd == 16 { d.push(0); }
    if odd == 17 { d.pop(); }
    d
}

fn signature(r: &mut Rng, odd: u64) -> Vec<u8> {
    let mut d = b"SSHSIG".to_vec();
    let name = match odd { 1 => String::new(), 2 => "n".repeat(65), 3 => r.pick(&ALIKE).into(), 4 => "é".repeat(64), _ => r.pick(&["git", "file", "用"]).to_string() };
    put(&mut d, name.as_bytes());
    put(&mut d, if odd == 5 { b"r" } else { b"" });
    let long = r.chance(2);
    put(&mut d, if odd == 6 { b"sha1" } else if long { b"sha512" } else { b"sha256" });
    let n = if odd == 7 { 20 } else if long { 64 } else { 32 };
    put(&mut d, &some(r, n));
    if odd == 8 { d.push(1); }
    if odd == 9 { d.pop(); }
    d
}

fn good(r: &mut Rng, key: &[u8]) -> Vec<u8> { if r.chance(3) { signature(r, 0) } else { login(r, key, 0) } }
fn request(r: &mut Rng, key: &[u8]) -> Vec<u8> {
    let odd = r.below(19);
    match r.below(12) { 0 => vec![], 1 => some(r, 40), 2..=4 => signature(r, odd % 10), _ => login(r, key, odd) }
}

// ----------------------------------------------- the two that have the root

#[derive(Clone)]
enum Who { Key(Arc<KeyShare>), Share(Arc<SshShare>) }
use Who::*;

impl Who {
    fn name(&self, what: &str) -> String { format!("{}_{what}", match self { Key(_) => "key_share_ssh", Share(_) => "ssh_share" }) }
    fn id(&self) -> u8 { match self { Key(k) => k.device_id(), Share(s) => s.device_id() } }
    fn public_key(&self, id: &[u8]) -> Said<Vec<u8>> { match self { Key(k) => k.ssh_public_key(id.to_vec()), Share(s) => s.public_key(id.to_vec()) } }
    fn sign(&self, id: &[u8]) -> Said<Arc<SshSignSession>> { match self { Key(k) => k.ssh_sign(id.to_vec()), Share(s) => s.sign(id.to_vec()) } }
    fn cosign(&self, id: &[u8], data: &[u8], asker: u8, c: &[u8]) -> Said<Vec<u8>> {
        let (id, data, c) = (id.to_vec(), data.to_vec(), c.to_vec());
        match self { Key(k) => k.ssh_cosign(id, data, asker, c), Share(s) => s.cosign(id, data, asker, c) }
    }
}

/// One of them, and its place.
#[derive(Clone)]
struct Holder { who: Who, at: u8 }

impl Holder {
    fn public_key(&self, id: &[u8]) -> Vec<u8> {
        let k = self.who.public_key(id);
        case(&self.who.name("public_key"), &[id], &[object(self.at)], blob(self.who.public_key(id)));
        k.unwrap_or_default()
    }
    fn sign(&self, id: &[u8], at: u8) -> Option<Session> {
        let s = self.who.sign(id);
        let (answer, s) = match s { Ok(s) => (makes(at), Some(s)), Err(e) => (or_error(Err::<(), _>(e), |f, _| f), None) };
        case(&self.who.name("sign"), &[id], &[object(self.at)], answer);
        let s = Session { s: s?, at };
        s.commitment();
        Some(s)
    }
    fn cosign(&self, id: &[u8], data: &[u8], asker: u8, c: &[u8]) -> Option<Vec<u8>> {
        let a = self.who.cosign(id, data, asker, c);
        let kept = a.as_ref().ok().cloned();
        case(&self.who.name("cosign"), &[id, data, c], &[object(self.at), asker as u64], blob(a));
        kept
    }
}

struct Session { s: Arc<SshSignSession>, at: u8 }

impl Session {
    fn commitment(&self) -> Vec<u8> {
        case("ssh_sign_session_commitment", &[], &[object(self.at)], bytes(self.s.commitment()));
        self.s.commitment()
    }
    /// Whether there was a signature.
    fn finish(&self, data: &[u8], cosigner: u8, answer: &[u8]) -> bool {
        let a = self.s.finish(data.to_vec(), cosigner, answer.to_vec());
        let made = a.is_ok();
        case("ssh_sign_session_finish", &[data, answer], &[object(self.at), cosigner as u64], blob(a));
        made
    }
    /// Its nonces are gone, its commitment is not; then it ends.
    fn over(self, data: &[u8], cosigner: u8, answer: &[u8]) {
        assert!(!self.finish(data, cosigner, answer));
        self.commitment();
        self.ends();
    }
    fn ends(self) {
        ends(self.at);
        closed("ssh_sign_session_commitment", &[], &[object(self.at)]);
        closed("ssh_sign_session_finish", &[b"d", b"a"], &[object(self.at), 2]);
    }
}

/// An answer that is not as it was sent.
fn changed(r: &mut Rng, answer: &[u8], kind: u64) -> Vec<u8> {
    let t = String::from_utf8(answer.to_vec()).unwrap();
    let hex: Vec<&str> = t.split('"').collect();    // {, v3, :{, c, :, C, ',', s, :, S, }}
    let (c, s) = (hex[5], hex[9]);
    let form = |c: &str, s: &str| format!("{{\"v3\":{{\"c\":\"{c}\",\"s\":\"{s}\"}}}}");
    match kind {
        0 => vec![],
        1 => t[..t.len() - 1].into(),
        2 => t.replace("v3", "v4").into(),
        3 => form(&c[1..], s).into(),
        4 => form(c, &s[1..]).into(),
        5 => form(&c.replacen(char::is_alphanumeric, "g", 1), s).into(),
        6 => form(c, &s.replacen(char::is_alphanumeric, "é", 2)).into(),
        7 => form(&c[2..], s).into(),
        8 => form(c, &s[2..]).into(),
        9 => form(&format!("{c}00"), s).into(),
        10 => form(c, &format!("{s}00")).into(),
        11 => form("", "").into(),
        12 => { let i = r.below(64) as usize; let mut b = c.to_string(); let new = if &b[i..=i] == "0" { "1" } else { "0" }; b.replace_range(i..=i, new); form(&b, s).into() }
        13 => { let i = r.below(63) as usize; let mut b = s.to_string(); let new = if &b[i..=i] == "0" { "1" } else { "0" }; b.replace_range(i..=i, new); form(c, &b).into() }
        14 => form(c, &"f".repeat(64)).into(),
        15 => form(c, &"0".repeat(64)).into(),
        16 => form(&format!("01{}", "0".repeat(126)), s).into(),
        17 => form(&format!("{}{}", &c[64..], &c[..64]), s).into(),
        18 => t.replace("\"c\"", "\"c\":\"\",\"c\"").into(),
        19 => format!("{{\"v3\":{{\"c\":\"{c}\"}}}}").into(),
        20 => format!("{{\"v3\":{{\"c\":\"{c}\",\"s\":7}}}}").into(),
        21 => format!("{{\"v3\":{{\"c\":\"{c}\",\"s\":\"\\ud800\"}}}}").into(),
        22 => { let mut b = answer.to_vec(); let i = t.find(s).unwrap(); b[i] = 0xff; b }
        // These are read all the same.
        23 => form(&c.to_uppercase(), &s.to_uppercase()).into(),
        24 => format!("[[\"{c}\",\"{s}\"]]").into(),
        25 => format!(" {{ \"x\" : [1, {{}}], \"v3\" : {{ \"s\" : \"{s}\", \"y\" : null, \"c\" : \"{c}\" }} }}\n").into(),
        26 => format!("{{\"\\u00763\":{{\"c\":\"\\u00{:02x}{}\",\"s\":\"{s}\"}}}}", c.as_bytes()[0], &c[1..]).into(),
        // `from_str_radix` takes a plus sign: "+f" is 15.
        27 => { let mut a = String::new(); for p in c.as_bytes().chunks(2) { a.push(if p[0] == b'0' { '+' } else { p[0] as char }); a.push(p[1] as char); }
                let mut b = String::new(); for p in s.as_bytes().chunks(2) { b.push(if p[0] == b'0' { '+' } else { p[0] as char }); b.push(p[1] as char); } form(&a, &b).into() }
        28 => form(&c.replacen(char::is_alphanumeric, "-", 1), s).into(),
        29 => form(&format!("++{}", &c[2..]), s).into(),
        30 => form(&format!("a+{}", &c[2..]), s).into(),
        _ => form(c, &format!("0-{}", &s[2..])).into(),
    }
}
const CHANGES: u64 = 32;

static MADE: Mutex<u64> = Mutex::new(0);

/// All that two of a vault do together, `a` asking. Places 20 to 29 are its sessions'.
fn together(r: &mut Rng, a: &Holder, b: &Holder, third: &Holder, id: &[u8]) {
    let key = a.public_key(id);
    let (me, you) = (a.who.id(), b.who.id());
    let data = good(r, &key);
    // As it goes: and never twice.
    let Some(s) = a.sign(id, 20) else { return };
    let c = s.commitment();
    let Some(answer) = b.cosign(id, &data, me, &c) else { s.ends(); return };
    let works = s.finish(&data, you, &answer);
    *MADE.lock().unwrap() += works as u64;
    s.over(&data, you, &answer);
    if !works { return; }
    // Two sessions of one key at once, each with its own answer, the later first; then crosswise.
    for cross in [false, true] {
        let (s, t) = (a.sign(id, 21).unwrap(), a.sign(id, 22).unwrap());
        let other = good(r, &key);
        let (x, y) = (b.cosign(id, &data, me, &s.commitment()).unwrap(), b.cosign(id, &other, me, &t.commitment()).unwrap());
        let (x, y) = if cross { (y, x) } else { (x, y) };
        assert_eq!(t.finish(&other, you, &y), !cross);
        s.commitment();
        assert_eq!(s.finish(&data, you, &x), !cross);
        t.over(&other, you, &y);
        s.over(&data, you, &x);
    }
    // A finish that fails, then the good one: the nonces are gone.
    for _ in 0..6 {
        let s = a.sign(id, 23).unwrap();
        let answer = b.cosign(id, &data, me, &s.commitment()).unwrap();
        let kind = r.below(CHANGES);
        let bad = changed(r, &answer, kind);
        s.finish(&data, you, &bad);
        s.over(&data, you, &answer);
    }
    // The answer of another device, one said to be another's, and other bytes than were co-signed.
    for kind in 0..8 {
        let s = a.sign(id, 24).unwrap();
        let c = s.commitment();
        let answer = b.cosign(id, &data, me, &c).unwrap();
        let (d, from, answer_) = match kind {
            0 => (data.clone(), third.who.id(), answer.clone()),
            1 => match third.cosign(id, &data, me, &c) { Some(x) => (data.clone(), you, x), None => { s.ends(); continue } },
            2 => (data.clone(), me, answer.clone()),
            3 => (data.clone(), 0, answer.clone()),
            4 => (data.clone(), 9, answer.clone()),
            5 => (good(r, &key), you, answer.clone()),
            6 => (request(r, &key), you, answer.clone()),
            _ => { let k = a.public_key(&some(r, 16)); (login(r, &k, 0), you, answer.clone()) }
        };
        s.finish(&d, from, &answer_);
        s.over(&data, you, &answer);
    }
    // What a co-signer refuses.
    let s = a.sign(id, 25).unwrap();
    let c = s.commitment();
    for kind in 0..10 {
        let long = r.below(130);
        let (id, d, asker, c) = match kind {
            0 => (id.to_vec(), data.clone(), you, c.clone()),
            1 => (id.to_vec(), data.clone(), 0, c.clone()),
            2 => (id.to_vec(), data.clone(), 9, c.clone()),
            3 => (id.to_vec(), data.clone(), me, some(r, long)),
            4 => (id.to_vec(), data.clone(), me, some(r, 64)),
            5 => (id.to_vec(), data.clone(), me, { let mut c = c.clone(); c[32..].fill(0); c[32] = 1; c }),
            6 => (some(r, long % 20), signature(r, 0), me, c.clone()),
            7 => (some(r, 16), data.clone(), me, c.clone()),
            8 => (id.to_vec(), request(r, &key), you, c.clone()),
            _ => (id.to_vec(), request(r, &key), me, c.clone()),
        };
        b.cosign(&id, &d, asker, &c);
    }
    s.ends();
    let n = r.below(33);
    a.public_key(&some(r, n));
    if let Some(s) = a.sign(&some(r, n), 26) { s.ends(); }
}

// ------------------------------------------------------- the sealed share

/// A device's key in software. It keeps what it was asked; `gives` is how long an answer it gives.
struct Hardware { key: SoftwareDeviceKey, gives: usize, asked: Mutex<Option<(Vec<u8>, Vec<u8>)>> }

impl DeviceKeyProvider for Hardware {
    fn ecdh(&self, peer: Vec<u8>) -> Said<Vec<u8>> {
        let mut x = self.key.ecdh(&PublicKey::from_sec1_bytes(&peer).unwrap()).unwrap().to_vec();
        x.resize(self.gives, 7);
        *self.asked.lock().unwrap() = Some((peer, x.clone()));
        Ok(x)
    }
}

/// Compressed: 33 bytes. (`to_sec1_bytes` gives P-256 whole.)
fn short(p: &PublicKey) -> Vec<u8> {
    let b = p.to_sec1_bytes();
    [&[2 | b[64] & 1], &b[1..33]].concat()
}

fn hardware(r: &mut Rng, gives: usize) -> (Arc<Hardware>, Vec<u8>) {
    let mut b: [u8; 32] = some(r, 32).try_into().unwrap();
    b[0] &= 0x7f;
    let key = SoftwareDeviceKey::from_bytes(b).unwrap();
    let public = key.public_key().unwrap();
    let public = if r.chance(2) { short(&public) } else { public.to_sec1_bytes().to_vec() };
    (Arc::new(Hardware { key, gives, asked: Mutex::new(None) }), public)
}

/// `ssh_open_share`, in Blood's two halves: the point the device key was asked with, and the rest.
fn open(at: u8, key: &Arc<Hardware>, own: &[u8], sealed: &[u8]) -> Option<Holder> {
    *key.asked.lock().unwrap() = None;
    let done = ssh_open_share(key.clone(), own.to_vec(), sealed.to_vec());
    let asked = key.asked.lock().unwrap().take();
    let again = || ssh_open_share(key.clone(), own.to_vec(), sealed.to_vec()).map(|_| ());
    let refused = |r: Said<()>| or_error(r, |f, _| f);
    case("ssh_open_share_begin", &[own, sealed], &[], match &asked { Some((peer, _)) => Some(F::default().u8(0).b(peer).0), None => refused(again()) });
    // Without the first half's answer the second refuses with the same words.
    let x = asked.map_or(vec![1; 32], |a| a.1);
    case("ssh_open_share_finish", &[own, sealed, &x], &[], match &done { Ok(_) => makes(at), Err(_) => refused(again()) });
    let h = Holder { who: Share(done.ok()?), at };
    share_says(&h);
    Some(h)
}

fn share_says(h: &Holder) {
    let Share(s) = &h.who else { return };
    case("ssh_share_device_id", &[], &[object(h.at)], Some(vec![s.device_id()]));
    case("ssh_share_epoch", &[], &[object(h.at)], Some(s.epoch().to_le_bytes().to_vec()));
}

fn seal_to(k: &KeyShare, at: u8, to: &[u8]) -> Option<Vec<u8>> {
    let s = k.ssh_sealed_share(to.to_vec());
    let kept = s.as_ref().ok().cloned();
    case("key_share_ssh_sealed_share", &[to], &[object(at)], blob(s));
    kept
}

/// `text` sealed as a kept share is.
fn kept(to: &[u8], text: &[u8]) -> Vec<u8> {
    let s = vulti_core::frost::seal_kept(&PublicKey::from_sec1_bytes(to).unwrap(), text, &mut OsRng).unwrap();
    forget();
    s
}

fn bad_key(r: &mut Rng) -> Vec<u8> {
    let (_, k) = hardware(r, 32);
    match r.below(7) {
        0 => vec![], 1 => vec![0], 2 => some(r, 33), 3 => k[..k.len() - 1].to_vec(),
        4 => { let mut k = k; k[0] = r.below(9) as u8; k }
        5 => { let mut k = k; let i = 1 + r.below(k.len() as u64 - 1) as usize; k[i] ^= 1; k }
        _ => { let n = r.below(100); some(r, n) }
    }
}

fn sealed_shares(r: &mut Rng, k: &KeyShare, at: u8, to: u8) -> Option<Holder> {
    let bad = bad_key(r);
    seal_to(k, at, &bad);
    let (key, own) = hardware(r, 32);
    let sealed = seal_to(k, at, &own)?;
    for kind in 0..12 {
        let (other, others) = hardware(r, 32);
        let bad = bad_key(r);
        let (short, _) = (Arc::new(Hardware { key: SoftwareDeviceKey::from_bytes(key.key.to_bytes()).unwrap(), gives: *r.pick_of(&[0, 31, 33, 65]), asked: Mutex::new(None) }), 0);
        let h = match kind {
            0 => open(30, &other, &others, &sealed),
            1 => open(30, &key, &others, &sealed),
            2 => open(30, &key, &bad, &sealed),
            3 => open(30, &key, &own, &sealed[..r.below(sealed.len() as u64) as usize]),
            4 => { let mut s = sealed.clone(); let i = r.below(s.len() as u64) as usize; s[i] ^= 1 << r.below(8); open(30, &key, &own, &s) }
            5 => { let n = r.below(34) as usize; open(30, &key, &own, &sealed[..n]) }
            6 => { let n = *r.pick_of(&[16384, 16385, 20000]); let mut s = sealed.clone(); s.resize(n, 0); open(30, &key, &own, &s) }
            7 => open(30, &short, &own, &sealed),
            8 => { let mut s = sealed.clone(); let i = r.below(34) as usize; s[i] ^= 1; open(30, &key, &own, &s) }
            9 => { let s = seal_device_package(own.clone(), DevicePackage { mark: "0123456789abcdef".into(), seq: 1, entries: vec![], recent: vec![] }).unwrap(); forget(); open(30, &key, &own, &s) }
            10 => { let t = [&b""[..], b"{}", b"null", OWN_GONE.as_bytes(), OTHER_GONE.as_bytes(), &OWN_GONE.as_bytes()[1..]][r.below(6) as usize]; let s = kept(&own, t); open(30, &key, &own, &s) }
            _ => { let t = altered(r, OTHER_GONE); let s = kept(&own, t.as_bytes()); open(30, &key, &own, &s) }
        };
        if let Some(h) = h { if r.chance(2) { let s = h.sign(NAMED, 31); if let Some(s) = s { s.ends(); } h.public_key(NAMED); } ends(30); share_closed(30); }
    }
    open(to, &key, &own, &sealed)
}

fn share_closed(at: u8) {
    closed("ssh_share_device_id", &[], &[object(at)]);
    closed("ssh_share_epoch", &[], &[object(at)]);
    closed("ssh_share_public_key", &[NAMED], &[object(at)]);
    closed("ssh_share_sign", &[NAMED], &[object(at)]);
    closed("ssh_share_cosign", &[NAMED, b"d", b"c"], &[object(at), 1]);
}

// ----------------------------------------------------------- odd roots

/// A share of the root (its JSON) that reads, or not, and is of no vault.
fn altered(r: &mut Rng, root: &str) -> String {
    match r.below(12) {
        0 => root.replacen("\"id\":", "\"id\":0,\"x\":", 1),
        1 => root.replacen("\"id\":", "\"id\":7,\"x\":", 1),
        2 => root.replacen("\"threshold\":2", "\"threshold\":3", 1),
        3 => root.replacen("\"threshold\":2", "\"threshold\":1", 1),
        4 => root.replacen("\"threshold\":2", "\"threshold\":0", 1),
        5 => root.replacen("\"verification_shares\":{", "\"verification_shares\":{},\"other\":{", 1),
        6 => root.replacen("\"epoch\":", "\"epoch\":4294967295,\"x\":", 1),
        7 => root.replacen("\"secret\":[", "\"secret\":[1,", 1),
        8 => root.replacen("\"group_public\":\"", "\"group_public\":\"0", 1),
        9 => root.replacen("\"verification_shares\":{\"1\"", "\"verification_shares\":{\"0\"", 1),
        10 => { let a = root.find("\"group_public\":\"").unwrap() + 16; let b = root.find("\"1\":\"").unwrap() + 5; format!("{}{}{}", &root[..b], &root[a..a + 64], &root[b + 64..]) }
        _ => root.replacen("\"verification_shares\":{", "\"cosigners\":{\"8\":\"5866666666666666666666666666666666666666666666666666666666666666\"},\"verification_shares\":{", 1),
    }
}

/// The share's JSON before its root, and the root.
fn cut(k: &KeyShare) -> (String, String) {
    let t = String::from_utf8(k.to_bytes().unwrap()).unwrap();
    let a = t.find(",\"sign\":").unwrap();
    (t[..a].into(), t[a + 8..t.len() - 2].into())
}

fn new_key(k: &KeyShare, at: u8) -> Option<SshKey> {
    let made = k.ssh_new_key();
    let kept = made.as_ref().ok().cloned();
    case("key_share_ssh_new_key", &[], &[object(at)], or_error(made, |f, k| f.b(&k.key_id).b(&k.public_key)));
    kept
}

fn odd_roots(r: &mut Rng, k: &KeyShare, others: &[Holder]) {
    let (before, root) = cut(k);
    // None at all: a vault from before.
    let t = format!("{before}}}}}");
    let k = opened(40, t.as_bytes()).unwrap();
    assert!(!k.has_signing_root());
    new_key(&k, 40);
    let bad = bad_key(r);
    seal_to(&k, 40, &bad);
    let (_, own) = hardware(r, 32);
    seal_to(&k, 40, &own);
    let h = Holder { who: Key(k), at: 40 };
    h.public_key(b"x");
    h.sign(b"x", 41);
    h.cosign(b"x", b"d", 1, b"c");
    ends(40);
    for gone in [altered(r, &root), altered(r, &root), altered(r, OTHER_GONE), OWN_GONE.into(), OTHER_GONE.into()] {
        let Some(k) = opened(40, format!("{before},\"sign\":{gone}}}}}").as_bytes()) else { continue };
        new_key(&k, 40);
        let h = Holder { who: Key(k.clone()), at: 40 };
        for id in [NAMED.to_vec(), some(r, 16)] {
            let key = h.public_key(&id);
            let data = good(r, &key);
            for o in others { together(r, &h, o, &others[0], &id); together(r, o, &h, &others[0], &id); }
            if let Some(s) = h.sign(&id, 42) {
                // Of the same length and form as an answer, and of nothing.
                let c: String = s.commitment().iter().map(|b| format!("{b:02x}")).collect();
                let a = format!("{{\"v3\":{{\"c\":\"{c}\",\"s\":\"01{}\"}}}}", "0".repeat(62));
                s.finish(&data, 2, a.as_bytes());
                s.over(&data, 2, a.as_bytes());
            }
            h.cosign(&id, &data, 2, &some(r, 64));
        }
        if let Some(s) = sealed_shares(r, &k, 40, 43) { s.sign(NAMED, 44).into_iter().for_each(Session::ends); ends(43); }
        ends(40);
    }
}

// -------------------------------------------------------------- formats

fn comment(r: &mut Rng) -> String {
    let n = r.below(8);
    (0..n).map(|_| r.pick(&["work", " ", "\t", "\n", "\u{85}", "\u{a0}", "ü", "用", "\u{3000}", "\u{7f}", "a@b", "\u{200b}", "\u{1680}", "🔑", "\0"])).collect()
}

fn der(r: &mut Rng) -> Vec<u8> {
    let mut n = || -> Vec<u8> {
        let long = *r.pick_of(&[1, 31, 32, 32, 32, 32, 33]);
        let mut b = some(r, long);
        if r.chance(4) { b[0] = 0; }
        if r.chance(6) { b[0] |= 0x80; }
        if b[0] & 0x80 != 0 && !r.chance(9) { b.insert(0, 0); }
        while b.len() > 1 && b[0] == 0 && b[1] & 0x80 == 0 && !r.chance(12) { b.remove(0); }
        if r.chance(30) { b = vec![0]; }
        let mut d = vec![2, b.len() as u8];
        d.extend(b);
        d
    };
    let both = [n(), n()].concat();
    let mut d = vec![0x30, both.len() as u8];
    d.extend(both);
    match r.below(12) { 0 => { d.pop(); } 1 => d.push(0), 2 => { let i = r.below(d.len() as u64) as usize; d[i] ^= 1 << r.below(8); } _ => {} }
    d
}

fn describe(data: &[u8], key: &[u8]) {
    case("ssh_describe", &[data, key], &[], or_error(ssh_describe(data.to_vec(), key.to_vec()), |f, s| match s {
        SshRequest::Login { user, host_key: None } => f.u8(0).s(user).u8(0),
        SshRequest::Login { user, host_key: Some(k) } => f.u8(0).s(user).u8(1).b(k),
        SshRequest::Signature { namespace } => f.u8(1).s(namespace),
    }));
}

fn asked(body: &[u8]) {
    case("ssh_agent_request", &[body], &[], Some(match ssh_agent_request(body.to_vec()) {
        SshAgentRequest::Identities => vec![0],
        SshAgentRequest::Sign { key, data } => F::default().u8(1).b(&key).b(&data).0,
        SshAgentRequest::Other => vec![2],
    }));
}

fn body_length(h: &[u8]) {
    case("ssh_agent_body_length", &[h], &[], Some(match ssh_agent_body_length(h.to_vec()) { Some(n) => F::default().u8(1).u32(n), None => F::default().u8(0) }.0));
}

fn formats(r: &mut Rng, scale: u64) {
    case("ssh_agent_failure", &[], &[], bytes(ssh_agent_failure()));
    for (name, s) in [("ssh_key_id_field", ssh_key_id_field()), ("ssh_signer_field", ssh_signer_field()), ("ssh_signer_two", ssh_signer_two())] { case(name, &[], &[], Some(F::default().s(&s).0)); }
    for h in [&b""[..], &[0, 0, 0], &[0; 4], &[0, 0, 0, 1], &[0, 4, 0, 0], &[0, 4, 0, 1], &[255; 4], &[0, 0, 0, 1, 0]] { body_length(h); }
    for b in [&b""[..], &[11], &[11, 0], &[13], &[12], &[27]] { asked(b); }
    for _ in 0..3000 * scale {
        let (_, point) = hardware(r, 32);
        let point = if r.chance(5) { bad_key(r) } else { PublicKey::from_sec1_bytes(&point).unwrap().to_sec1_bytes().to_vec() };
        let made = ssh_device_key(point.clone());
        case("ssh_device_key", &[&point], &[], blob(ssh_device_key(point.clone())));
        // A key blob of either kind, now and then one that is not.
        let mut key = made.unwrap_or_default();
        if r.chance(2) { key.clear(); put(&mut key, b"ssh-ed25519"); put(&mut key, &some(r, 32)); }
        if r.chance(6) && !key.is_empty() { match r.below(3) { 0 => { key.pop(); } 1 => key.push(0), _ => { let i = r.below(key.len() as u64) as usize; key[i] ^= 1; } } }
        for _ in 0..3 { describe(&request(r, &key), &key); }
        describe(&good(r, &key), &key);
        let (_, other) = hardware(r, 32);
        describe(&login(r, &key, 0), &other);
        let d = der(r);
        case("ssh_device_signature", &[&d], &[], blob(ssh_device_signature(d.clone())));
        let c = comment(r);
        let made = ssh_authorized_key(key.clone(), c.clone());
        let mut l = made.as_ref().cloned().unwrap_or(c.clone());
        case("ssh_authorized_key", &[&key, c.as_bytes()], &[], line(made));
        case("ssh_key_blob", &[l.as_bytes()], &[], blob(ssh_key_blob(l.clone())));
        match r.below(8) {
            0 => l = l.replace(' ', *r.pick_of(&["\t", "\u{a0}", "  ", "\n", "\u{2003}", "\u{200b}"])),
            1 => l = format!(" \u{3000}{l}"),
            2 => l = l.replacen("ssh-ed25519", "ssh-rsa", 1),
            3 => l = l.replacen("ssh-ed25519", "ecdsa-sha2-nistp256", 1),
            4 => l = l.replacen('A', *r.pick_of(&["=", "-", "", "AA", "ü"]), 1),
            5 => l = l.replace('=', ""),
            6 => { let n = r.below(l.chars().count() as u64 + 1) as usize; l = l.chars().take(n).collect(); }
            _ => l = l.replacen("= ", "=== ", 1),
        }
        case("ssh_key_blob", &[l.as_bytes()], &[], blob(ssh_key_blob(l.clone())));
        let n = r.below(200);
        let any = if r.chance(2) { some(r, n) } else { key.clone() };
        case("ssh_fingerprint", &[&any], &[], Some(F::default().s(&ssh_fingerprint(any.clone())).0));
        case("ssh_agent_signature", &[&any], &[], bytes(ssh_agent_signature(any.clone())));
        let h = [0, r.below(6) as u8, r.next() as u8 & r.next() as u8, r.next() as u8];
        body_length(&h);
        let mut b = vec![if r.chance(20) { 11 } else { 13 }];
        put(&mut b, &key);
        put(&mut b, &any);
        b.extend([0, 0, 0, r.below(5) as u8]);
        match r.below(10) { 0 => { let n = r.below(b.len() as u64) as usize; b.truncate(n); } 1 => b.push(0), 2 => { let i = r.below(9) as usize; b[i] ^= 1; } _ => {} }
        asked(&b);
        let n = r.below(4);
        let keys: Vec<SshIdentity> = (0..n).map(|_| { let n = r.below(60); SshIdentity { blob: some(r, n), comment: comment(r) } }).collect();
        let f = keys.iter().fold(F::default().u32(keys.len() as u32), |f, k| f.b(&k.blob).s(&k.comment)).0;
        case("ssh_agent_identities", &[&f], &[], bytes(ssh_agent_identities(keys)));
    }
}

/// Devices 1 and 3 of the vault replace device 2: the shares of 1, 2 and 3 after it.
fn reshared(old: &[Arc<KeyShare>]) -> Vec<Arc<KeyShare>> {
    let with = vec![1u8, 3];
    let all: Vec<_> = [0, 2].iter().map(|i| ReshareSession::new(&old[*i], with.clone()).unwrap()).collect();
    let dealings: Vec<_> = all.iter().map(|s| s.dealing().unwrap()).collect();
    let new = (1..=3).map(|me| {
        let mine: HashMap<u8, Vec<u8>> = with.iter().zip(&all).map(|(p, s)| (*p, s.share_for(me).unwrap())).collect();
        reshare_finalize(me, old[0].public_shares().unwrap(), with.clone(), dealings.clone(), mine).unwrap()
    }).collect();
    forget();
    new
}

pub fn cases(r: &mut Rng, scale: u64) {
    formats(r, scale);
    for at in [object(200), r.next()] {
        for (name, b, n) in [("new_key", &[][..], &[][..]), ("public_key", &[NAMED], &[]), ("sealed_share", &[&hardware(r, 32).1], &[]), ("sign", &[NAMED], &[]), ("cosign", &[NAMED, b"d", b"c"], &[1])] {
            closed(&format!("key_share_ssh_{name}"), b, &[&[at], n].concat());
        }
    }
    share_closed(200);
    for n in 0..24 * scale {
        let members = [&[1, 2, 3][..], &[1, 2, 4], &[1, 4, 5]][n as usize % 3];
        let made = vault(members);
        let keys: Vec<Holder> = made.iter().enumerate().map(|(at, k)| Holder { who: Key(opened(at as u8, &k.to_bytes().unwrap()).unwrap()), at: at as u8 }).collect();
        let shares: Vec<Holder> = made.iter().enumerate().map(|(at, k)| sealed_shares(r, k, at as u8, 10 + at as u8).unwrap()).collect();
        let key = new_key(&made[n as usize % 3], n as u8 % 3).unwrap();
        for (a, b, c) in [(0, 1, 2), (1, 2, 0), (2, 0, 1)] {
            assert_eq!(keys[a].public_key(&key.key_id), key.public_key);
            let pick = |r: &mut Rng, i: usize| if r.chance(2) { keys[i].clone() } else { shares[i].clone() };
            let (x, y, z) = (pick(r, a), pick(r, b), pick(r, c));
            together(r, &x, &y, &z, &key.key_id);
            share_says(&shares[a]);
        }
        // A share from before a key change, with the new ones.
        if members == [1, 2, 3] {
            let new = reshared(&made);
            let after = Holder { who: Key(opened(50, &new[1].to_bytes().unwrap()).unwrap()), at: 50 };
            assert_eq!(after.public_key(&key.key_id), key.public_key);
            let s = after.sign(&key.key_id, 51).unwrap();
            let data = good(r, &key.public_key);
            let answer = keys[0].cosign(&key.key_id, &data, 2, &s.commitment()).unwrap();
            assert!(!s.finish(&data, 1, &answer));
            s.over(&data, 1, &answer);
            let share = sealed_shares(r, &new[1], 50, 52).unwrap();
            assert!(matches!(&share.who, Share(s) if s.epoch() == 1));
            ends(52);
            ends(50);
        }
        if n % 4 == 0 { odd_roots(r, &made[0], &keys[1..2]); }
        // A session outlives the share it is from.
        let s = keys[0].sign(&key.key_id, 60).unwrap();
        let data = good(r, &key.public_key);
        let answer = shares[1].cosign(&key.key_id, &data, keys[0].who.id(), &s.commitment()).unwrap();
        ends(0);
        closed("key_share_ssh_sign", &[NAMED], &[object(0)]);
        assert!(s.finish(&data, keys[1].who.id(), &answer));
        s.over(&data, keys[1].who.id(), &answer);
        for at in [1, 2, 10, 11, 12] { ends(at); }
        share_closed(11);
    }
    assert!(*MADE.lock().unwrap() >= 48 * scale);
}
