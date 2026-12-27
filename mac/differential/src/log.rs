//! A vault's log and the messages of a sync (`VaultLog`, `pack_delta` and the like). reconcile.rs has what an
//! open vault does with it.
//!
//! The Rust side writes the logs. Besides what its sessions seal, a device's records are sealed here by hand
//! (`Keys`), so that an entry has any dates and change times. `m` is known: it is the first the case program's
//! random source gave when the vault was made.

use crate::common::*;
use crate::entries::entry;
use crate::sessions::{finalize, list, other, set};
use std::sync::Arc;
use vulti_core::vault::VaultPublic;
use vulti_ffi::*;

/// How often each thing was seen that the cases are to reach: `VB_SEEN=1` prints it.
static SEEN: std::sync::Mutex<std::collections::BTreeMap<String, u64>> = std::sync::Mutex::new(std::collections::BTreeMap::new());
pub fn seen(what: impl Into<String>) { saw(what, 1); }
pub fn saw(what: impl Into<String>, n: u64) { *SEEN.lock().unwrap().entry(what.into()).or_insert(0) += n; }
/// `what`, and which error it was, if one.
pub fn how<T>(what: &str, r: &std::result::Result<T, VultiError>) {
    let e = match r { Ok(_) => "ok".into(), Err(VultiError::Malformed { reason }) if reason.contains(" at line ") => "no JSON".into(), Err(e) => format!("{e:?}") };
    seen(format!("{what}: {e}"));
}

pub fn print_seen() { if std::env::var("VB_SEEN").is_ok() { for (k, n) in SEEN.lock().unwrap().iter() { eprintln!("{n:>9}  {k}"); } } }

pub fn fresh() { GIVEN.lock().unwrap().1.clear(); }

/// Any error of vulti-ffi, as `or_error` has it.
pub fn failed(e: &VultiError) -> Answer {
    or_error::<()>(Err(match e {
        VultiError::Malformed { reason } => VultiError::Malformed { reason: reason.clone() },
        VultiError::Other { reason } => VultiError::Other { reason: reason.clone() },
        VultiError::BadPeer { device, reason } => VultiError::BadPeer { device: *device, reason: reason.clone() },
        VultiError::NotFound => VultiError::NotFound,
        _ => panic!("{e:?}: no call here gives it"),
    }), |f, _| f)
}
pub fn blob(r: &std::result::Result<Vec<u8>, VultiError>) -> Answer { match r { Ok(b) => Some(F::default().u8(0).b(b).0), Err(e) => failed(e) } }
pub fn made<T>(r: &std::result::Result<Arc<T>, VultiError>, at: u8) -> Answer { match r { Ok(_) => makes(at), Err(e) => failed(e) } }

// --------------------------------------------------------------- a vault

type Mac = hmac::Hmac<sha2::Sha256>;
fn hmac(key: &[u8], data: &[u8]) -> [u8; 32] {
    use hmac::{KeyInit, Mac as _};
    let mut m = <Mac as KeyInit>::new_from_slice(key).unwrap();
    m.update(data);
    m.finalize().into_bytes().into()
}

pub struct V { pub at: u8, pub v: Arc<Vault>, pub u: Arc<UnlockedVault>, public: VaultPublic, core: vulti_core::vault::UnlockedVault, author: [u8; 32], shares: Vec<u8>, partials: Vec<Vec<u8>> }

const AAD: &[u8] = b"vulti/entry/v1";

/// A vault in place `at`, its session in the next, on both sides.
pub fn a_vault(at: u8) -> V {
    let s = set(2, b"log", 0);
    let keys: Vec<_> = (0..3).map(|i| finalize(i as u8, &s.sessions[i], &s.dealings, &s.parts[i], 3 + i as u8).unwrap()).collect();
    fresh();
    let n = create_vault_unlocked(&keys[0]).unwrap();
    let m = GIVEN.lock().unwrap().1[..32].to_vec();
    case("create_vault_unlocked", &[], &[object(3)], Some(F::default().u8(0).u64(object(at)).u64(object(at + 1)).0));
    let ask = n.vault.unlock_challenge().unwrap();
    let partials: Vec<Vec<u8>> = keys[..2].iter().map(|k| k.partial_unlock(ask.clone()).unwrap()).collect();
    fresh();
    for a in 0..6 { ends(a); }
    let public: VaultPublic = serde_json::from_slice(&n.vault.to_bytes().unwrap()).unwrap();
    let shares = keys[0].public_shares().unwrap();
    // The core's own session: what a record says, change times too.
    let core = {
        let read = |b: &[u8]| -> serde_json::Value { serde_json::from_slice(b).unwrap() };
        let ps: Vec<_> = partials.iter().map(|p| read(p)).collect();
        let v3s: Vec<_> = ps.iter().map(|p| serde_json::from_value(p["v3"].clone()).unwrap()).collect();
        let ks: Vec<_> = ps.iter().map(|p| (p["v3"]["id"].as_u64().unwrap() as u8, serde_json::from_value(p["k"].clone()).unwrap())).collect();
        public.unlock(&serde_json::from_value(read(&shares)["v3"].clone()).unwrap(), &v3s, &ks).unwrap()
    };
    // HKDF-SHA256 without a salt, one block.
    let author = hmac(&hmac(&[0; 32], &m), b"vulti/author-key/v3\x01");
    V { at, v: n.vault, u: n.unlocked, public, core, author, shares, partials }
}

impl V {
    /// Another session of the vault, as another device or a later unlock has, in place `at`.
    pub fn session(&self, at: u8) -> Arc<UnlockedVault> {
        let got = self.v.unlock(self.shares.clone(), self.partials.clone());
        case("vault_unlock", &[&self.shares, &list(&self.partials)], &[object(self.at)], made(&got, at));
        got.unwrap()
    }

    /// A session that is the Rust's alone.
    pub fn rust_session(&self) -> Arc<UnlockedVault> { self.v.unlock(self.shares.clone(), self.partials.clone()).unwrap() }

    /// The ids of which the log has two authenticated versions with the last date. A seal is stamped against the
    /// session's newest version of its entry, and of two with one date the Rust takes the one its hash map
    /// gives last: it answers differently from run to run (vault.md).
    pub fn ties(&self, l: &VaultLog) -> std::collections::BTreeSet<String> {
        let all: serde_json::Value = serde_json::from_slice(&json(l)).unwrap();
        let mut last: std::collections::BTreeMap<String, (u64, u32)> = Default::default();
        for s in all["records"].as_object().unwrap().values() {
            let s = s.as_str().unwrap();
            let Ok(b) = (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16)).collect::<std::result::Result<Vec<u8>, _>>() else { continue };
            let Ok((e, true)) = self.core.open_record(&b) else { continue };
            let x = last.entry(e.id.clone()).or_insert((e.updated_at, 0));
            if e.updated_at > x.0 { *x = (e.updated_at, 0); }
            if e.updated_at == x.0 { x.1 += 1; }
        }
        last.into_iter().filter(|(_, x)| x.1 > 1).map(|(id, _)| id).collect()
    }

    /// The ids of all authenticated records.
    pub fn ids(&self, l: &VaultLog) -> std::collections::BTreeSet<String> {
        let all: serde_json::Value = serde_json::from_slice(&json(l)).unwrap();
        all["records"].as_object().unwrap().values().filter_map(|s| {
            let s = s.as_str()?;
            let b = (0..s.len() / 2).map(|i| u8::from_str_radix(s.get(2 * i..2 * i + 2)?, 16).ok()).collect::<Option<Vec<u8>>>()?;
            match self.core.open_record(&b) { Ok((e, true)) => Some(e.id.clone()), _ => None }
        }).collect()
    }

    /// A record of `body`, `authored` as an unlocked session writes it.
    pub fn record(&self, body: &str, authored: bool) -> Vec<u8> {
        let tag: Option<String> = authored.then(|| hmac(&self.author, body.as_bytes()).iter().map(|b| format!("{b:02x}")).collect());
        self.tagged(body, serde_json::json!(tag))
    }

    /// A record of `body` with whatever stands for its tag.
    pub fn tagged(&self, body: &str, tag: serde_json::Value) -> Vec<u8> {
        let plain = serde_json::to_vec(&serde_json::json!({ "body": body, "auth": tag })).unwrap();
        let key: Vec<u8> = (0..self.public.entry3.len() / 2).map(|i| u8::from_str_radix(&self.public.entry3[2 * i..2 * i + 2], 16).unwrap()).collect();
        let to = vulti_core::seal3::HybridPublic::from_bytes(&key).unwrap();
        let sealed = vulti_core::seal3::seal(&to, &plain, AAD, &mut vulti_core::rng::OsRng).unwrap();
        fresh();
        sealed
    }

    /// `e` as an unlocked session writes it, but with its own change times.
    pub fn written(&self, e: &vulti_core::vault::Entry) -> Vec<u8> { self.record(&serde_json::to_string(e).unwrap(), true) }
    /// `e` with a tag that no session of this vault made: another key's, one bit off, cut, not hex, no text.
    pub fn forged(&self, r: &mut Rng, e: &vulti_core::vault::Entry) -> Vec<u8> {
        let body = serde_json::to_string(e).unwrap();
        let hex = |b: &[u8]| b.iter().map(|b| format!("{b:02x}")).collect::<String>();
        let mut right = hmac(&self.author, body.as_bytes()).to_vec();
        let tag = match r.below(6) {
            0 | 1 => hex(&hmac(&[7; 32], body.as_bytes())).into(),
            2 => { let i = r.below(right.len() as u64) as usize; right[i] ^= 1 << r.below(8); hex(&right).into() }
            3 => hex(&right[..31]).into(),
            4 => "".into(),
            _ => r.below(9).into(),
        };
        self.tagged(&body, tag)
    }
    /// `e` as a locked device writes it.
    pub fn saved(&self, e: &vulti_core::vault::Entry) -> Vec<u8> { self.record(&serde_json::to_string(e).unwrap(), false) }
}

// --------------------------------------------------------------- the logs

pub fn json(l: &VaultLog) -> Vec<u8> { l.to_bytes().unwrap() }

/// `bytes` as a log in place `at` on both sides, if it reads.
pub fn log_of(at: u8, bytes: &[u8]) -> Option<Arc<VaultLog>> {
    let got = VaultLog::from_bytes(bytes.to_vec());
    how("from_bytes", &got);
    case("vault_log_from_bytes", &[bytes], &[], made(&got, at));
    got.ok()
}

fn b(v: Vec<u8>) -> Answer { Some(F::default().b(&v).0) }
fn parts(r: &std::result::Result<Vec<Vec<u8>>, VultiError>) -> Answer { match r { Ok(p) => Some([&[0][..], &list(p)].concat()), Err(e) => failed(e) } }

/// All that a log says of itself. `whole`: its bytes too.
pub fn log_says(at: u8, l: &VaultLog) {
    let o = [object(at)];
    case("vault_log_to_bytes", &[], &o, blob(&l.to_bytes()));
    case("vault_log_count", &[], &o, Some(l.count().to_le_bytes().to_vec()));
    case("vault_log_version", &[], &o, Some(l.version().to_le_bytes().to_vec()));
    case("vault_log_fingerprint", &[], &o, b(l.fingerprint()));
    case("vault_log_summary", &[], &o, blob(&l.summary()));
}

/// A record added, on both sides, to a log that is looked at after.
pub fn add(at: u8, l: &VaultLog, sealed: &[u8]) {
    l.add(sealed.to_vec());
    changes("vault_log_add", &[sealed], &[object(at)], Some(vec![1]));
}

/// A log of the Rust's own making: some rounds of a few records and a reconcile. `u`: whose session.
pub fn grown(r: &mut Rng, v: &V, stranger: &V, from: Option<&VaultLog>, rounds: u64) -> Arc<VaultLog> {
    let l = match from { Some(l) => VaultLog::from_bytes(json(l)).unwrap(), None => VaultLog::new() };
    // Not `v.u`: a session remembers the list it read last, and Blood's would not be told of these.
    let u = v.rust_session();
    for i in 0..rounds {
        for _ in 0..1 + r.below(4) {
            let mut e = entry(r);
            e.id = format!("g{}", r.below(9));
            e.totp = None;
            if r.chance(3) { e.notes = "\"\\é".repeat(r.below(300) as usize); }
            l.add(match r.below(8) {
                0 => (0..r.below(80)).map(|_| r.next() as u8).collect(),
                1 => stranger.u.seal_entry(&stranger.v, e).unwrap(),
                2 | 3 => v.v.seal_entry(e).unwrap(),
                _ => u.seal_entry(&v.v, e).unwrap(),
            });
        }
        if !r.chance(4) { u.reconcile(&v.v, &l, 1000 + i).unwrap(); }
    }
    fresh();
    l
}

const LOG: [&str; 3] = ["records", "retired", "batches"];

/// Bytes of a message, some changed: mostly near the front, where the counts are.
fn hurt(r: &mut Rng, b: &[u8]) -> Vec<u8> {
    let mut b = b.to_vec();
    for _ in 0..1 + r.below(2) {
        if b.is_empty() { return b; }
        let at = r.below(b.len() as u64) as usize;
        let at = if r.chance(2) { at.min(r.below(60) as usize) } else { at };
        match r.below(4) { 0 => b.truncate(at), 1 => b.push(r.next() as u8), 2 => b[at] = b[at].wrapping_add(1), _ => b[at] ^= 1 << r.below(8) }
    }
    b
}

/// A number, a hex digit or a name changed inside: still JSON, mostly.
fn nudged(r: &mut Rng, b: &[u8]) -> Vec<u8> {
    let mut b = b.to_vec();
    let digits: Vec<usize> = (0..b.len()).filter(|i| b[*i].is_ascii_hexdigit()).collect();
    if digits.is_empty() { return b; }
    let at = *r.pick_of(&digits);
    b[at] = b"0123456789abcdefABCDEFg"[r.below(23) as usize];
    b
}

/// The free functions, of any bytes.
fn messages(bytes: &[u8]) {
    how("unpack_sync", &unpack_sync(bytes.to_vec()));
    seen(format!("pack_summary packs: {}", pack_summary(bytes.to_vec()) != bytes));
    seen(format!("pack_delta packs: {}", pack_delta(bytes.to_vec()) != bytes));
    seen(format!("delta_changes 0: {}", delta_changes(bytes.to_vec()) == 0));
    case("pack_summary", &[bytes], &[], b(pack_summary(bytes.to_vec())));
    case("pack_delta", &[bytes], &[], b(pack_delta(bytes.to_vec())));
    case("unpack_sync", &[bytes], &[], blob(&unpack_sync(bytes.to_vec())));
    case("delta_changes", &[bytes], &[], Some(delta_changes(bytes.to_vec()).to_le_bytes().to_vec()));
}

fn sketched(bytes: &[u8]) {
    how("sketch_fingerprint", &sketch_fingerprint(bytes.to_vec()));
    case("sketch_fingerprint", &[bytes], &[], blob(&sketch_fingerprint(bytes.to_vec()))); }

/// What `delta` does to a copy of `l`, and what that is then.
fn applied(v: &V, l: &[u8], delta: &[u8]) -> Option<Arc<VaultLog>> {
    let copy = log_of(50, l)?;
    let got = copy.apply(&v.v, delta.to_vec());
    changes("vault_log_apply", &[delta], &[object(50), object(v.at)], match &got {
        Ok(a) => Some(F::default().u8(0).u32(a.records_added).u32(a.records_retired).0),
        Err(e) => failed(e),
    });
    how("apply", &got);
    log_says(50, &copy);
    ends(50);
    // The same once more: here an argument may be damaged.
    let again = log_of(50, l)?;
    let got = again.apply(&v.v, delta.to_vec());
    case("vault_log_apply", &[delta], &[object(50), object(v.at)], match &got {
        Ok(a) => Some(F::default().u8(0).u32(a.records_added).u32(a.records_retired).0),
        Err(e) => failed(e),
    });
    ends(50);
    Some(copy)
}

fn asked(r: &mut Rng, at: u8, l: &VaultLog, summary: &[u8], sketch: &[u8]) {
    let o = object(at);
    case("vault_log_delta_for", &[summary], &[o], blob(&l.delta_for(summary.to_vec())));
    how("delta_for", &l.delta_for(summary.to_vec()));
    how("delta_parts_for_sketch", &l.delta_parts_for_sketch(sketch.to_vec(), 9000));
    let whole = l.delta_for(summary.to_vec()).map_or(100, |d| d.len() as u64);
    for _ in 0..2 {
        let max = match r.below(6) { 0 => r.below(200), 1 => u64::MAX, 2 => 7000 + r.below(8000), _ => r.below(whole + 200) };
        case("vault_log_delta_parts_for", &[summary], &[o, max], parts(&l.delta_parts_for(summary.to_vec(), max)));
        case("vault_log_delta_parts_for_sketch", &[sketch], &[o, max], parts(&l.delta_parts_for_sketch(sketch.to_vec(), max)));
    }
    // Where one part is just enough, and a byte to either side: what a part is counted to hold shows there alone.
    let one = |max: u64| l.delta_parts_for(summary.to_vec(), max).map_or(true, |p| p.len() == 1);
    let (mut low, mut high) = (0, whole + 400);
    while low < high { let mid = (low + high) / 2; if one(mid) { high = mid } else { low = mid + 1 } }
    for max in [high.saturating_sub(1), high, high + 1] {
        case("vault_log_delta_parts_for", &[summary], &[o, max], parts(&l.delta_parts_for(summary.to_vec(), max)));
    }
}

fn logs(r: &mut Rng, v: &V, stranger: &V, scale: u64) {
    // Numbers of nothing, of an ended object and of one of another kind.
    let empty = br#"{"records":{},"retired":{}}"#;
    let l = VaultLog::new();
    case("vault_log_new", &[], &[], makes(40));
    log_says(40, &l);
    for bad in [object(200), 0, r.next(), object(v.at)] {
        for of in ["vault_log_to_bytes", "vault_log_count", "vault_log_version", "vault_log_fingerprint", "vault_log_summary", "vault_log_sketch"] { closed(of, &[], &[bad]); }
        closed("vault_log_add", &[b"x"], &[bad]);
        for s in [&empty[..], b"{}"] {
            closed("vault_log_delta_for", &[s], &[bad]);
            closed("vault_log_delta_parts_for", &[s], &[bad, 9]);
            closed("vault_log_delta_parts_for_sketch", &[s], &[bad, 9]);
            closed("vault_log_apply", &[s], &[bad, object(v.at)]);
            if bad != object(v.at) { closed("vault_log_apply", &[s], &[object(40), bad]); }
        }
    }
    closed("vault_log_apply", &[empty], &[object(40), object(40)]);
    ends(40);
    closed("vault_log_count", &[], &[object(40)]);

    let mut last = VaultLog::new();
    for n in 0..60 * scale {
        // Two devices' copies: of one past, mostly.
        let rounds = r.below(4);
        let from = r.chance(2).then_some(&*last);
        let past = grown(r, v, stranger, from, rounds);
        let more = [1 + r.below(4), if n % 20 == 19 { 40 } else { r.below(3) }];
        let (a, z) = (grown(r, v, stranger, Some(&past), more[0]), grown(r, v, stranger, Some(&past), more[1]));
        let z = if r.chance(5) { grown(r, v, stranger, None, 2) } else { z };
        let (ja, jz) = (json(&a), json(&z));
        log_of(41, &ja).unwrap();
        log_says(41, &a);
        fresh();
        // Texts that are nearly lowercase hex, each length and place: what is read is written again letter for letter.
        let near: Vec<String> = (0..24).map(|i| {
            let mut t: Vec<u8> = (0..r.below(40)).map(|_| b"0123456789abcdef"[r.below(16) as usize]).collect();
            if i % 3 != 0 && !t.is_empty() { let at = t.len() - 1 - r.below(t.len().min(9) as u64) as usize; t[at] = b"ABCDEFGg@`/:\x7f"[r.below(13) as usize]; }
            format!("\"{i:02}\":\"{}\"", String::from_utf8(t).unwrap())
        }).collect();
        let near = format!("{{\"records\":{{{}}},\"retired\":{{}}}}", near.join(","));
        if let Some(l) = log_of(42, near.as_bytes()) { log_says(42, &l); ends(42); }
        fresh();
        let sk = a.sketch();
        case("vault_log_sketch", &[], &[object(41)], b(sk.clone()));
        let (sum, theirs) = (z.summary().unwrap(), z.sketch());
        fresh();
        sketched(&sk);
        asked(r, 41, &a, &sum, &theirs);
        let s2 = other(r, &sum, &LOG[..2]);
        let k2 = hurt(r, &theirs);
        asked(r, 41, &a, &s2, &k2);
        sketched(&k2);
        asked(r, 41, &a, &a.summary().unwrap(), &sk);
        ends(41);

        // Sent whole, in parts, and changed on the way.
        let d = a.delta_for(sum.clone()).unwrap();
        let after = applied(v, &jz, &d).unwrap();
        applied(v, &json(&after), &d);
        applied(stranger, &jz, &d);
        for p in a.delta_parts_for(sum.clone(), 9000).unwrap().iter().take(4) { applied(v, &jz, p); messages(p); }
        let foreign = grown(r, stranger, v, None, 2).delta_for(br#"{"records":[],"retired":[]}"#.to_vec()).unwrap();
        applied(v, &jz, &foreign);
        for _ in 0..8 {
            let x = if r.chance(2) { nudged(r, &d) } else { other(r, &d, &LOG) };
            applied(v, &jz, &x);
            messages(&x);
        }

        for m in [&d, &sum, &a.summary().unwrap(), &foreign] {
            messages(m);
            let (ps, pd) = (pack_summary(m.clone()), pack_delta(m.clone()));
            messages(&ps); messages(&pd);
            for p in [ps, pd] { for _ in 0..4 { let x = hurt(r, &p); messages(&x); } }
            for _ in 0..3 { let x = if r.chance(2) { nudged(r, m) } else { other(r, m, &LOG) }; messages(&x); }
        }
        for _ in 0..4 {
            let x = if r.chance(2) { nudged(r, &ja) } else { other(r, &ja, &LOG) };
            if let Some(l) = log_of(42, &x) { log_says(42, &l); add(42, &l, b"some record"); log_says(42, &l); ends(42); }
        }

        // Records added: new, there already, retired already, and what is none.
        let l = log_of(43, &ja).unwrap();
        for _ in 0..3 { let e = entry(r); let s = v.v.seal_entry(Entry { totp: None, ..e }).unwrap(); fresh(); add(43, &l, &s); add(43, &l, &s); }
        add(43, &l, b"");
        log_says(43, &l);
        case("vault_log_add", &[b"another one"], &[object(43)], Some(vec![1]));
        ends(43);
        last = after;
        if last.count() > 60 { last = VaultLog::new(); }
    }
    for x in [&b""[..], b"{", b"\xb1", b"\xb2", b"\xb3", b"[[],{}]", b"[[],[]]", b"null", b"\xff"] { messages(x); sketched(x); log_of(44, x).map(|_| ends(44)); }
}

// ------------------------------------------------------------ the devices

pub fn put_behind(f: F, all: &[DeviceBehind]) -> F {
    all.iter().fold(f.u32(all.len() as u32), |f, d| f.u8(d.id).s(&d.name).u64(d.last_seen).u32(d.missing).u64(d.oldest_missing).bit(d.unknown))
}

fn devices(r: &mut Rng, scale: u64) {
    const DAY: u64 = 86_400;
    for _ in 0..4000 * scale {
        let now = if r.chance(9) { crate::slice::when(r) } else { 100 * DAY };
        let all: Vec<DeviceBehind> = (0..r.below(7)).map(|_| DeviceBehind {
            id: *r.pick_of(&[0, 1, 1, 2, 2, 3, 4, 6, 255]), name: r.pick(&["", "Phone", "Mac", "é", "Phone 2"]).into(),
            last_seen: match r.below(6) { 0 => crate::slice::when(r), 1 => 0, _ => 100 * DAY - 30 * DAY + r.below(3) - 1 },
            missing: r.below(3) as u32, oldest_missing: r.below(3), unknown: r.chance(4),
        }).collect();
        let roster: Vec<u8> = (0..r.below(5)).map(|_| *r.pick_of(&[1, 2, 3, 4, 6, 9])).collect();
        let me = *r.pick_of(&[0, 1, 2, 3, 6, 255]);
        case("unseen_devices", &[&put_behind(F::default(), &all).0, &roster], &[me as u64, now], Some(put_behind(F::default(), &unseen_devices(all, me, roster.clone(), now)).0));
        let name = if r.chance(3) { crate::entries::some_text(r).repeat(1 + r.below(12) as usize) } else { "é🔑x".repeat(r.below(24) as usize) };
        let d = DeviceSeen { id: r.next() as u8, name, synced_at: crate::slice::when(r), watermark: if r.chance(3) { 0 } else { r.next() >> r.below(64) } };
        let f = F::default().u8(d.id).s(&d.name).u64(d.synced_at).u64(d.watermark).0;
        case("device_entry", &[&f], &[], Some(F::default().entry(&device_entry(d)).0));
    }
    let none = put_behind(F::default(), &[]).0;
    case("unseen_devices", &[&none, &[1]], &[256, 0], None);
    for bad in [&b""[..], &[1, 0, 0, 0], &[0; 5]] { case("unseen_devices", &[bad, &[1]], &[1, 0], None); case("device_entry", &[bad], &[], None); }
}

pub fn cases(r: &mut Rng, scale: u64) {
    devices(r, scale);
    let (v, stranger) = (a_vault(20), a_vault(22));
    logs(r, &v, &stranger, scale);
    for at in 20..24 { ends(at); }
    print_seen();
}
