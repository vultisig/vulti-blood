//! Sharing: the sharing record and the merge of its versions, members' own
//! choices, what goes to members, packages and grants.
//!
//! vulti-ffi merges the sharing record's versions only inside `reconcile`: what
//! `shared_state_of` says is held against a real vault's reconcile of the same
//! versions, sealed into a log here.

use crate::common::*;
use crate::entries::{entry, some_text};
use crate::sessions::{finalize, set};
use crate::slice::{password, when, DAY, NOW};
use p384::elliptic_curve::sec1::ToSec1Point;
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_ffi::*;

pub fn fresh() { GIVEN.lock().unwrap().1.clear(); }

impl F {
    pub fn grant(self, g: &MemberGrant) -> F { self.s(&g.id).texts(&g.ids).u32(g.keys).s(&g.purpose).u64(g.at).u64(g.until).bit(g.ended) }
    pub fn member(self, m: &SharedMember) -> F {
        let f = self.s(&m.id).s(&m.name).s(&m.kind).b(&m.key).b(&m.identity).u32(m.uid).u64(m.added_at).u64(m.last_seen).s(&m.synced).s(&m.sent)
            .u64(m.sent_seq).u64(m.synced_version).bit(m.own).bit(m.own_all).texts(&m.own_ids).texts(&m.own_kinds).bit(m.agent).bit(m.ask).texts(&m.open_ids)
            .u32(m.grants.len() as u32);
        m.grants.iter().fold(f, F::grant)
    }
    pub fn state(self, s: &SharedState) -> F {
        let f = s.members.iter().fold(self.bit(s.all).texts(&s.ids).u32(s.members.len() as u32), F::member);
        f.u64(s.created_at).u64(s.updated_at).s(&s.base).bit(s.codes).texts(&s.kinds)
    }
    pub fn status(self, s: &ShareStatus) -> F {
        let f = self.u8(s.device).u32(s.members.len() as u32);
        s.members.iter().fold(f, |f, m| f.s(&m.member).u64(m.last_seen).s(&m.synced).s(&m.sent).u64(m.sent_seq).u64(m.synced_version)).u64(s.created_at).u64(s.updated_at)
    }
}

pub fn frame(s: &SharedState) -> Vec<u8> { F::default().state(s).0 }
fn said(s: &SharedState) -> Answer { Some(frame(s)) }

// ------------------------------------------------------------- made-up input

const IDS: [&str; 12] = ["e0", "e1", "e2", "e3", "e4", "e5", "e6", "e7", "", "é\"\\", "E1", "e10"];
const KINDS: [&str; 10] = ["note", "card", "identity", "wifi", "secret", "ssh", "file", "login", "new", ""];
const MEMBERS: [&str; 6] = ["m1", "m2", "m3", "m4", "", "Ω\n"];

/// Mostly near each other, so that ties come; now and then the ends of the range.
fn at(r: &mut Rng) -> u64 { match r.below(40) { 0 => 0, 1 => u64::MAX, 2 => u64::MAX - 1, 3 => r.next(), _ => 100 + r.below(8) } }
fn some_of(r: &mut Rng, of: &[&str], most: u64) -> Vec<String> { (0..r.below(most)).map(|_| r.pick(of).to_string()).collect() }

fn member_grant(r: &mut Rng) -> MemberGrant {
    MemberGrant { id: r.pick(&["g1", "g2", "g3", "", "g\u{1}"]).into(), ids: some_of(r, &IDS, 5), keys: r.below(3) as u32, purpose: r.pick(&["use", "change", "\"new\""]).into(), at: at(r), until: at(r) + r.below(2) * 5 % 9, ended: r.chance(4) }
}

fn some_bytes(r: &mut Rng) -> Vec<u8> { let n = *r.pick_of(&[0u64, 1, 1, 2, 65]); (0..n).map(|_| r.next() as u8 & if n == 1 { 1 } else { 255 }).collect() }

fn member(r: &mut Rng) -> SharedMember {
    let own = r.chance(2);
    let agent = r.chance(2);
    SharedMember {
        id: r.pick(&MEMBERS).into(), name: r.pick(&["phone", "phone", "Mac", "bot", "ÉCOLE\t"]).into(), kind: r.pick(&["phone", "mac"]).into(),
        key: some_bytes(r), identity: some_bytes(r), uid: if r.chance(3) { r.next() as u32 } else { 0 }, added_at: at(r), last_seen: at(r),
        synced: r.pick(&["", "aa", "bb"]).into(), sent: r.pick(&["", "aa", "cc"]).into(), sent_seq: at(r), synced_version: if r.chance(2) { 0 } else { at(r) },
        own, own_all: r.chance(3), own_ids: if own || r.chance(4) { some_of(r, &IDS, 5) } else { vec![] }, own_kinds: if own || r.chance(4) { some_of(r, &KINDS, 4) } else { vec![] },
        agent, ask: r.chance(2), open_ids: if agent { some_of(r, &IDS, 4) } else { vec![] }, grants: if agent { (0..r.below(4)).map(|_| member_grant(r)).collect() } else { vec![] },
    }
}

pub fn state(r: &mut Rng) -> SharedState {
    SharedState {
        all: r.chance(3), ids: some_of(r, &IDS, 8), members: (0..r.below(5)).map(|_| member(r)).collect(), created_at: at(r), updated_at: at(r),
        base: if r.chance(2) { String::new() } else { note(r) }, codes: !r.chance(3), kinds: some_of(r, &KINDS, 5),
    }
}

/// What a user, or a session with a member, does to a state that was read.
fn touched(r: &mut Rng, s: &SharedState) -> SharedState {
    let mut s = s.clone();
    for _ in 0..1 + r.below(4) {
        let k = r.below(s.members.len().max(1) as u64) as usize;
        match r.below(12) {
            0 => s.all = !s.all,
            1 => s.codes = !s.codes,
            2 => s.ids = some_of(r, &IDS, 8),
            3 => s.kinds = some_of(r, &KINDS, 5),
            4 => s.members.push(member(r)),
            5 if !s.members.is_empty() => { s.members.remove(k); }
            6 if !s.members.is_empty() => { let id = s.members[k].id.clone(); s.members[k] = member(r); s.members[k].id = id; }
            7 if !s.members.is_empty() => s.members[k].own = !s.members[k].own,
            8 if !s.members.is_empty() => { s.members[k].ask = !s.members[k].ask; s.members[k].open_ids = some_of(r, &IDS, 4); }
            9 if !s.members.is_empty() => { let g = member_grant(r); s.members[k].grants.push(g); }
            10 if !s.members.is_empty() => { for g in &mut s.members[k].grants { g.ended |= r.chance(2); } }
            11 if !s.members.is_empty() => { let n = r.pick(&["phone", "b", "z"]).to_string(); s.members[k].name = n; }
            _ => s.ids.retain(|_| r.0 % 3 == 0),
        }
    }
    s.updated_at = if r.chance(3) { at(r) } else { s.updated_at.saturating_add(r.below(3)) };
    s
}

// A note's JSON as no app of ours need have written it.

fn js(s: &str) -> String { serde_json::to_string(s).unwrap() }
fn number(r: &mut Rng) -> String { match r.below(120) { 0 => "-1".into(), 1 => "1.0".into(), 2 => "18446744073709551616".into(), 3 => "null".into(), 4 => "\"5\"".into(), _ => at(r).to_string() } }
fn small(r: &mut Rng) -> String { match r.below(60) { 0 => "4294967295".into(), 1 => "4294967296".into(), _ => r.below(9).to_string() } }
fn flag(r: &mut Rng) -> String { r.pick(&["true", "true", "true", "false", "false", "false", "true", "false"]).into() }
fn word(r: &mut Rng, of: &[&str]) -> String {
    match r.below(200) { 0 => "null".into(), 1 => "\"\\ud800\"".into(), 2 => "7".into(), 3 => "\"\\u0065\\u0031\"".into(), _ => js(r.pick(of)) }
}
fn hex(r: &mut Rng) -> String {
    match r.below(60) { 0 => "\"0\"".into(), 1 => "\"0g\"".into(), 2 => "\"+f+0\"".into(), 3 => "\"++\"".into(), 4 => "\"ABcd\"".into(), 5 => "\"é\"".into(), 6 => "\"0+\"".into(), 7 => "\"\\u0030a\"".into(), 8 => "\"-1\"".into(),
        _ => format!("\"{}\"", some_bytes(r).iter().map(|b| format!("{b:02x}")).collect::<String>()) }
}

/// The members given, some left out, one said twice, one more that nobody knows; or an array of them.
fn members_of(r: &mut Rng, must: usize, all: Vec<(&str, String)>) -> String {
    if r.chance(60) {
        let n = match r.below(4) { 0 => all.len() + 1, 1 => must, _ => all.len() };
        let mut v: Vec<String> = all.into_iter().map(|(_, v)| v).collect();
        v.push("0".into());
        return format!("[{}]", v[..n].join(","));
    }
    let mut out: Vec<String> = Vec::new();
    for (i, (k, v)) in all.iter().enumerate() {
        if r.chance(if i < must { 150 } else { 7 }) { continue; }
        out.push(format!("{}:{v}", js(k)));
        if r.chance(400) { out.push(format!("{}:{v}", js(k))); }
    }
    if r.chance(12) { let i = r.below(out.len() as u64 + 1) as usize; out.insert(i, r.pick(&["\"later\":[{\"x\":1e999}]", "\"later\":\"\\ud800\"", "\"\":null"]).into()); }
    if r.chance(12) && out.len() > 1 { let i = r.below(out.len() as u64) as usize; out.swap(0, i); }
    let gap = if r.chance(9) { " \n" } else { "" };
    format!("{{{}{gap}}}", out.join(&format!("{gap},{gap}")))
}

/// A map: names may come twice, and in any order.
fn map(r: &mut Rng, of: &[&str], most: u64, value: impl Fn(&mut Rng) -> String) -> String {
    if r.chance(150) { return "[]".into(); }
    let all: Vec<String> = (0..r.below(most)).map(|_| { let k = js(r.pick(of)); format!("{k}:{}", value(r)) }).collect();
    format!("{{{}}}", all.join(","))
}
fn array(r: &mut Rng, most: u64, value: impl Fn(&mut Rng) -> String) -> String {
    if r.chance(150) { return "{}".into(); }
    let all: Vec<String> = (0..r.below(most)).map(|_| value(r)).collect();
    format!("[{}]", all.join(","))
}
fn mark(r: &mut Rng) -> String { let v = vec![("on", flag(r)), ("at", number(r))]; members_of(r, 2, v) }
fn grant_json(r: &mut Rng) -> String {
    let v = vec![("id", word(r, &["g1", "g2", "g3"])), ("ids", array(r, 4, |r| word(r, &IDS))), ("purpose", word(r, &["use", "change"])), ("at", number(r)), ("until", number(r)), ("keys", small(r)), ("ended", flag(r))];
    // In the struct's own order when it is an array.
    if r.chance(60) { let mut v = v; let keys = v.remove(5); v.insert(2, keys); return format!("[{}]", v.into_iter().map(|(_, x)| x).collect::<Vec<_>>().join(",")); }
    members_of(r, 5, v)
}
fn member_json(r: &mut Rng) -> String {
    let own = vec![("on", flag(r)), ("on_at", number(r)), ("all", flag(r)), ("all_at", number(r)), ("marks", map(r, &IDS, 4, mark)), ("kinds", map(r, &KINDS, 4, mark))];
    let ask = vec![("on", flag(r)), ("on_at", number(r)), ("open", map(r, &IDS, 4, mark)), ("grants", map(r, &["g1", "g2", "g3", "other"], 4, grant_json))];
    let own = if r.chance(3) { "{}".into() } else { members_of(r, 0, own) };
    let ask = if r.chance(3) { "{}".into() } else { members_of(r, 0, ask) };
    let v = vec![("id", word(r, &MEMBERS)), ("name", word(r, &["phone", "Mac", "bot"])), ("kind", word(r, &["phone", "mac"])), ("key", hex(r)), ("identity", hex(r)), ("uid", small(r)),
        ("added_at", number(r)), ("last_seen", number(r)), ("synced", word(r, &["", "aa", "bb"])), ("sent", word(r, &["", "aa", "cc"])), ("sent_seq", number(r)), ("synced_version", number(r)),
        ("at", number(r)), ("own", own), ("agent", flag(r)), ("ask", ask)];
    members_of(r, 4, v)
}
pub fn note(r: &mut Rng) -> String {
    if r.chance(60) { return r.pick(&["", "{", "null", "[]", "[true]", "{}", "{\"all\":1}", " {} ", "{}x", "\"\"", "{\"marks\":null}", "{\"gone\":[]}", "{\"kinds\":{\"note\":null}}"]).into(); }
    let v = vec![("all", flag(r)), ("ids", array(r, 6, |r| word(r, &IDS))), ("members", array(r, 5, member_json)), ("all_at", number(r)), ("codes_off", flag(r)), ("codes_at", number(r)),
        ("marks", map(r, &IDS, 6, mark)), ("gone", map(r, &MEMBERS, 3, number)), ("kinds", map(r, &KINDS, 5, mark))];
    members_of(r, 0, v)
}

fn status(r: &mut Rng) -> ShareStatus {
    let one = |r: &mut Rng| MemberStatus { member: r.pick(&MEMBERS).into(), last_seen: at(r), synced: r.pick(&["", "aa", "bb"]).into(), sent: r.pick(&["", "aa", "cc"]).into(), sent_seq: at(r), synced_version: if r.chance(3) { 0 } else { at(r) } };
    ShareStatus { device: if r.chance(9) { r.next() as u8 } else { r.below(4) as u8 }, members: (0..r.below(5)).map(|_| one(r)).collect(), created_at: at(r), updated_at: at(r) }
}

fn status_json(r: &mut Rng) -> String {
    if r.chance(20) { return r.pick(&["", "[]", "{}", "{\"members\":null}", "{\"members\":[{}]}", "{\"members\":{}}", "[[[\"m1\",5]]]"]).into(); }
    let v = array(r, 4, |r| { let v = vec![("member", word(r, &MEMBERS)), ("last_seen", number(r)), ("synced", word(r, &["", "aa", "bb"])), ("sent", word(r, &["", "aa"])), ("sent_seq", number(r)), ("synced_version", number(r))]; members_of(r, 1, v) });
    members_of(r, 0, vec![("members", v)])
}

// ------------------------------------------------------------ the calls

pub fn shared(s: &SharedState) -> Entry {
    let e = shared_entry(s.clone()).ok().unwrap();
    case("shared_entry", &[&frame(s)], &[], Some(F::default().entry(&e).0));
    e
}

fn status_record(s: &ShareStatus) -> Entry {
    let e = share_status_entry(s.clone()).ok().unwrap();
    case("share_status_entry", &[&F::default().status(s).0], &[], Some(F::default().entry(&e).0));
    e
}

/// The versions of a sharing record and some status records in a log of a
/// real vault: what its reconcile says is shared.
fn reconciled(v: &NewVault, versions: &[Entry], records: &[Entry], now: u64) -> Option<SharedState> {
    let log = VaultLog::new();
    let mut sealed: Vec<(String, Entry)> = Vec::new();
    for e in versions {
        let b = v.unlocked.seal_entry(&v.vault, e.clone()).unwrap();
        sealed.push((sha(&b), e.clone()));
        log.add(b);
    }
    for e in records { log.add(v.unlocked.seal_entry(&v.vault, e.clone()).unwrap()); }
    let got = v.unlocked.reconcile(&v.vault, &log, now).unwrap();
    // As the scan meets them: in the order of the records' names.
    sealed.sort_by(|a, b| a.0.cmp(&b.0));
    let mut newest: Option<(String, Entry)> = None;
    let mut others = Vec::new();
    for v in sealed {
        match &newest {
            Some(n) if (n.1.updated_at, &n.0) >= (v.1.updated_at, &v.0) => others.push(v.1),
            _ => if let Some(old) = newest.replace(v) { others.push(old.1) },
        }
    }
    let all = [vec![newest.unwrap().1], others].concat();
    fresh();
    case("shared_state_of", &[&F::default().entries(&all).0, &F::default().entries(records).0], &[now], got.shared.as_ref().and_then(|s| said(s)));
    got.shared
}

fn sha(b: &[u8]) -> String { use sha2::Digest; sha2::Sha256::digest(b).iter().map(|x| format!("{x:02x}")).collect() }

/// A sharing record nobody checked.
fn record(r: &mut Rng, notes: String) -> Entry { Entry { id: "vulti-shared".into(), notes, created_at: at(r), updated_at: at(r), ..Entry::default() } }

/// A vault of this run in places 30 and 31.
fn a_vault() -> NewVault {
    let s = set(1, b"sharing", 0);
    let k = finalize(0, &s.sessions[0], &s.dealings, &s.parts[0], 10).unwrap();
    fresh();
    let v = create_vault_unlocked(&k).unwrap();
    case("create_vault_unlocked", &[], &[object(10)], Some(F::default().u8(0).u64(object(30)).u64(object(31)).0));
    v
}

fn merges(r: &mut Rng, v: &NewVault, n: u64) {
    let mut pool: Vec<SharedState> = Vec::new();
    for _ in 0..n {
        let mut versions: Vec<Entry> = Vec::new();
        let base = if pool.is_empty() || r.chance(3) { state(r) } else { r.pick_of(&pool).clone() };
        for _ in 0..1 + r.below(5) {
            let e = match r.below(6) {
                0 => { let n = note(r); record(r, n) }
                1 => { let s = state(r); shared(&s) }
                2 if !pool.is_empty() => { let s = r.pick_of(&pool).clone(); let s = touched(r, &s); shared(&s) }
                _ => { let s = touched(r, &base); shared(&s) }
            };
            versions.push(e);
        }
        // Each its own time: which of two with one time is the newest hangs on how they were sealed.
        for i in 0..versions.len() { while versions[..i].iter().any(|e| e.updated_at == versions[i].updated_at) { versions[i].updated_at = versions[i].updated_at.wrapping_sub(1); } }
        let mut records: Vec<Entry> = Vec::new();
        for _ in 0..r.below(4) {
            let mut e = if r.chance(3) { let n = status_json(r); let mut e = record(r, n); e.id = format!("vulti-share-status-{}", r.below(4)); e } else { let s = status(r); status_record(&s) };
            if r.chance(9) { e.id = format!("vulti-share-status-{}", r.pick(&["+1", "", "+", "256", "0002", "-1", "2 ", "255", "x", "++1", "00000000000000000000001", "99999999999999999999"])); }
            if !records.iter().any(|x| x.id == e.id) { records.push(e); }
        }
        let now = at(r);
        if let Some(s) = reconciled(v, &versions, &records, now) { pool.push(s); if pool.len() > 40 { pool.remove(0); } }
    }
}

fn choices(r: &mut Rng, n: u64) {
    for _ in 0..n {
        let s = state(r);
        shared(&s);
        let u = status(r);
        status_record(&u);
        let id = r.pick(&MEMBERS).to_string();
        let f = frame(&s);
        case("member_share", &[&f, id.as_bytes()], &[], said(&member_share(s.clone(), id.clone())));
        let on = r.chance(2);
        case("share_own_choice", &[&f, id.as_bytes()], &[on as u64], said(&share_own_choice(s.clone(), id.clone(), on)));
        let other = state(r);
        case("set_member_share", &[&f, id.as_bytes(), &frame(&other)], &[], said(&set_member_share(s.clone(), id.clone(), other)));
        let ids = some_of(r, &IDS, 6);
        case("share_member_saves", &[&f, id.as_bytes(), &F::default().texts(&ids).0], &[], said(&share_member_saves(s, id.clone(), ids)));
    }
    let f = frame(&state(r));
    for bad in [&f[..f.len() - 1], &[&f[..], &[0]].concat(), b"", &[2]] {
        for name in ["shared_entry", "share_status_entry"] { case(name, &[bad], &[], None); }
        case("member_share", &[bad, b"m"], &[], None);
        case("share_own_choice", &[bad, b"m"], &[1], None);
        case("set_member_share", &[bad, b"m", &f], &[], None);
        case("set_member_share", &[&f, b"m", bad], &[], None);
        case("share_member_saves", &[bad, b"m", &[0; 4]], &[], None);
        case("share_member_saves", &[&f, b"m", bad], &[], None);
    }
    for id in [&b"\xff"[..]] {
        case("member_share", &[&f, id], &[], None);
        case("share_own_choice", &[&f, id], &[1], None);
        case("set_member_share", &[&f, id, &f], &[], None);
        case("share_member_saves", &[&f, id, &[0; 4]], &[], None);
    }
    case("share_own_choice", &[&f, b"m"], &[2], None);
}

// ------------------------------------------------- what goes to members

impl F {
    fn asked(self, all: &[AskFirstLogin]) -> F {
        all.iter().fold(self.u32(all.len() as u32), |f, a| f.s(&a.id).s(&a.host).s(&a.username).bit(a.owner_code)
            .some(&a.health, |f, h| f.texts(&h.why).u32(h.reused).u32(h.group).s(&h.weak).u64(h.changed)).s(&a.kind).s(&a.title).s(&a.key_type))
    }
    fn granted(self, g: &GrantLogin) -> F { [&g.id, &g.host, &g.username, &g.password, &g.notes, &g.kind, &g.title, &g.key_type, &g.passphrase, &g.public].iter().fold(self, |f, s| f.s(s)) }
    fn login_grant(self, g: &LoginGrant) -> F { g.logins.iter().fold(self.s(&g.id).s(&g.member).u64(g.until).s(&g.purpose).u32(g.logins.len() as u32), F::granted) }
    fn package(self, p: &SharePackage) -> F {
        let mut roster: Vec<_> = p.roster.iter().collect();
        roster.sort();
        let f = roster.iter().fold(self.b(&p.vault).u32(roster.len() as u32), |f, (id, k)| f.u8(**id).b(k)).s(&p.from).s(&p.member).u64(p.seq).entries(&p.logins).u64(p.version);
        p.note_keys.iter().fold(f.u32(p.note_keys.len() as u32), |f, k| f.b(k)).asked(&p.ask_first)
    }
}

/// Every key any item has or could: what is left out is seen as well as what goes.
const FIELDS: [&str; 34] = [
    "cardholder", "number", "expiry", "cvv", "pin", "bank", "network", "document", "name", "issuer", "issued", "expires", "birth", "sex", "address", "photos", "ssid", "password", "security",
    "hidden", "secret", "type", "passphrase", "public", "public_key", "private_key", "key_id", "signer", "comment", "notes", "title", "new", "", "Number",
];

fn any_item(r: &mut Rng) -> Item {
    let value = |r: &mut Rng| match r.below(9) { 0 => String::new(), 1 => "  ".into(), 2 => " 4242 4242 4242 4242 ".into(), 3 => some_text(r), 4 => "ssh-ed25519 AAAA me@laptop".into(), _ => format!("v{}", r.below(50)) };
    let mut fields: HashMap<String, String> = (0..r.below(9)).map(|_| (r.pick(&FIELDS).to_string(), value(r))).collect();
    if r.chance(3) { fields.insert("photos".into(), r.pick(&["e1,e2", " e3 ,", ",", "e4\u{a0},e5,,e6", "é\"\\"]).to_string()); }
    if r.chance(3) { fields.insert("type".into(), r.pick(&["API key", "Private key", ""]).to_string()); }
    Item { kind: r.pick(&["card", "identity", "wifi", "note", "ssh", "secret", "secret", "new", ""]).into(), title: if r.chance(3) { String::new() } else { some_text(r) }, fields, folder: r.pick(&["", "Taxes"]).into() }
}

/// Entries of a vault: ids that a state can name, now and then two with one id.
fn entries(r: &mut Rng, most: u64) -> Vec<Entry> {
    let same: Vec<String> = (0..3).map(|_| password(r)).collect();
    (0..r.below(most)).map(|_| {
        let mut e = entry(r);
        e.id = r.pick(&IDS).into();
        e.retired_at = if r.chance(6) { when(r) } else { 0 };
        e.item = r.chance(2).then(|| any_item(r));
        e.file = (e.item.is_none() && r.chance(3) || r.chance(20)).then(|| FileRef { label: some_text(r), name: some_text(r), mime: r.pick(&["", "a/b"]).into(), size: r.next(), blob: r.pick(&["00", "", "11"]).into(), key: "k\"".into(), folder: r.pick(&["", "Scans", "Scans/", "Scans/2025", "Scansion", "a/Scans"]).into() });
        if r.chance(4) { e.password = String::new(); } else if r.chance(2) { e.password = r.pick_of(&same).clone(); }
        e
    }).collect()
}

/// A state that shares a good part of them.
fn sharing(r: &mut Rng) -> SharedState {
    let mut s = state(r);
    if r.chance(2) { s.kinds = KINDS.iter().map(|k| k.to_string()).filter(|_| !r.chance(4)).collect(); }
    if r.chance(2) && !s.members.is_empty() {
        let m = &mut s.members[0];
        (m.agent, m.own_all) = (true, true);
        m.own_kinds = KINDS.iter().map(|k| k.to_string()).filter(|_| !r.chance(4)).collect();
        for g in &mut m.grants { g.ended = r.chance(5); }
    }
    s
}

fn ranges(r: &mut Rng, of: &[Entry]) -> HashMap<String, String> {
    let mut all = HashMap::new();
    for e in of {
        if !r.chance(3) { continue; }
        use sha1::Digest;
        let hash: String = sha1::Sha1::digest(e.password.as_bytes()).iter().map(|b| format!("{b:02X}")).collect();
        all.insert(hash[..5].to_string(), format!("{}:{}", &hash[5..], r.pick(&["1", "3861493", "0", "x"])));
    }
    all
}

fn shares(s: &SharedState, all: &[Entry]) {
    let (f, e) = (frame(s), F::default().entries(all).0);
    case("shared_logins", &[&f, &e], &[], Some(F::default().entries(&shared_logins(s.clone(), all.to_vec())).0));
    case("shared_blobs", &[&f, &e], &[], Some(F::default().texts(&shared_blobs(s.clone(), all.to_vec())).0));
    case("shared_ids", &[&f, &e], &[], Some(F::default().texts(&shared_ids(s.clone(), all.to_vec())).0));
    case("shared_digest", &[&f, &e], &[], Some(F::default().s(&shared_digest(s.clone(), all.to_vec())).0));
    let mut kinds: Vec<_> = shareable_kinds(all.to_vec()).into_iter().collect();
    kinds.sort();
    case("shareable_kinds", &[&e], &[], Some(kinds.iter().fold(F::default().u32(kinds.len() as u32), |f, (id, k)| f.s(id).s(k)).0));
}

fn logins_of(r: &mut Rng, s: &SharedState, all: &[Entry], id: &str) -> MemberLogins {
    let (now, replies) = (NOW + r.below(DAY), ranges(r, all));
    let m = member_logins(s.clone(), all.to_vec(), id.into(), now, replies.clone());
    let rf = replies.iter().fold(F::default().u32(replies.len() as u32), |f, (k, v)| f.s(k).s(v)).0;
    case("member_logins", &[&frame(s), &F::default().entries(all).0, id.as_bytes(), &rf], &[now], Some(F::default().entries(&m.logins).asked(&m.ask_first).0));
    m
}

fn running(r: &mut Rng, s: &SharedState, all: &[Entry], id: &str) -> Vec<LoginGrant> {
    let now = at(r);
    let g = running_grants(s.clone(), all.to_vec(), id.into(), now);
    case("running_grants", &[&frame(s), &F::default().entries(all).0, id.as_bytes()], &[now], Some(g.iter().fold(F::default().u32(g.len() as u32), F::login_grant).0));
    g
}

fn grants_of(e: &Entry) -> Option<GrantLogin> {
    let g = grant_item(e.clone());
    case("grant_item", &[&F::default().entry(e).0], &[], g.as_ref().map(|g| F::default().granted(g).0));
    g
}

/// Each kind with each of its fields and of all others' set, shared in every
/// way there is: what comes out is written down here, by hand, from SPEC.md 6.11.
fn every_field() {
    let kinds = item_kinds();
    let mut keys: Vec<String> = FIELDS.iter().map(|s| s.to_string()).collect();
    for k in &kinds { for f in &k.fields { if !keys.contains(&f.key) { keys.push(f.key.clone()); } } }
    let everything = SharedState { all: true, ids: vec!["x".into()], members: vec![], created_at: 1, updated_at: 1, base: String::new(), codes: true, kinds: KINDS.iter().map(|k| k.to_string()).collect() };
    let whole = |id: &str| Entry { id: id.into(), host: "bank.com".into(), username: "user".into(), password: "pass".into(), notes: "notes".into(), quick: true, created_at: 5, updated_at: 6, edit_of: Some("was".into()),
        totp: Some(Totp { secret: "MZXW6YTB".into(), issuer: "i".into(), account: "a".into(), digits: 6, period: 30, algorithm: TotpAlgorithm::Sha1, piece: 0, alone: false, fixed: false }),
        passkey: Some(Passkey { rp_id: "bank.com".into(), credential_id: vec![1], user_handle: vec![2], user_name: "u".into(), user_display_name: "d".into(), private_key: vec![7; 32], created_at: 3 }),
        password_history: vec![PastPassword { password: "old".into(), replaced_at: 4 }], login_url: Some("https://bank.com/in".into()), owner_code: false,
        second_factor: Some(SecondFactor { method: "app".into(), detail: "d".into() }), changes: vec!["c".into()], note_line: "line".into(), label: "work".into(), alt_hosts: vec!["b.com".into()], ..Entry::default() };
    let ask = |all: Vec<Entry>| -> Vec<Entry> { shares(&everything, &all); shared_logins(everything.clone(), all) };
    let goes: [(&str, &[&str], bool); 6] = [("card", &["cardholder", "expiry", "number"], false), ("identity", &["document", "expires", "issued", "issuer", "name", "number"], false), ("wifi", &["password", "ssid"], false),
        ("note", &[], true), ("ssh", &["key_id", "public_key", "signer"], false), ("secret", &[], false)];
    for k in kinds.iter().map(|k| k.kind.as_str()).chain(["new", "", "Card", "login", "file"]) {
        let it = |only: Option<&str>| Item { kind: k.into(), title: "t".into(), fields: keys.iter().filter(|f| only.is_none_or(|o| o == *f)).map(|f| (f.clone(), format!("value of {f}"))).collect(), folder: "Taxes".into() };
        let out = ask(vec![Entry { item: Some(it(None)), ..whole("x") }]);
        match goes.iter().find(|g| g.0 == k && k != "secret") {
            None => assert!(out.is_empty(), "{k} was shared"),
            Some((_, fields, notes)) => {
                let i = out[0].item.clone().unwrap();
                let mut had: Vec<&str> = i.fields.keys().map(String::as_str).collect();
                had.sort();
                assert_eq!(had, *fields);
                assert_eq!(out[0], Entry { id: "x".into(), created_at: 5, updated_at: 6, notes: if *notes { "notes".into() } else { String::new() }, item: Some(Item { folder: String::new(), ..i }), ..Entry::default() });
            }
        }
        for f in &keys { ask(vec![Entry { item: Some(it(Some(f))), ..whole("x") }]); }
        // As a grant: a secret key's own four and its title.
        let g = grants_of(&Entry { item: Some(it(None)), ..whole("x") });
        assert_eq!(g.is_some(), k == "secret");
        for f in &keys { grants_of(&Entry { item: Some(it(Some(f))), ..whole("x") }); }
    }
    // A login, a file; each with one thing changed.
    let file = FileRef { label: "l".into(), name: "n".into(), mime: "m".into(), size: 9, blob: "b".into(), key: "k".into(), folder: "f".into() };
    let out = ask(vec![Entry { file: Some(file.clone()), ..whole("x") }]);
    assert_eq!(out, [Entry { id: "x".into(), created_at: 5, updated_at: 6, file: Some(FileRef { folder: String::new(), ..file.clone() }), ..Entry::default() }]);
    let out = ask(vec![whole("x")]);
    assert_eq!(out, [Entry { totp: None, owner_code: true, password_history: vec![], login_url: None, ..whole("x") }]);
    for e in [Entry { password: String::new(), ..whole("x") }, Entry { deleted: true, ..whole("x") }, Entry { retired_at: 1, ..whole("x") }, Entry { deleted: true, file: Some(file.clone()), ..whole("x") },
        Entry { retired_at: 1, file: Some(file.clone()), ..whole("x") }, Entry { file: Some(FileRef { folder: "Scans".into(), ..file.clone() }), ..whole("x") }, Entry { file: Some(FileRef { folder: "Scans/a".into(), ..file.clone() }), ..whole("x") }] {
        assert!(ask(vec![e.clone()]).is_empty());
        grants_of(&e);
    }
    ask(vec![Entry { file: Some(FileRef { folder: "Scansion".into(), ..file.clone() }), ..whole("x") }]);
    ask(vec![Entry { totp: None, owner_code: true, ..whole("x") }]);
    grants_of(&whole("x"));
    // A photo of an item, that is live or not.
    for deleted in [false, true] {
        let card = Entry { deleted, item: Some(Item { kind: "card".into(), title: String::new(), fields: [("photos".to_string(), "y, x".to_string())].into(), folder: String::new() }), ..whole("c") };
        assert_eq!(ask(vec![card, Entry { file: Some(file.clone()), ..whole("x") }]).iter().any(|e| e.file.is_some()), deleted);
    }
}

// ------------------------------------------------------------- packages

struct Soft(Arc<SoftwareDeviceKey>, Option<Vec<u8>>, Mutex<Option<(Vec<u8>, Vec<u8>)>>);
struct Lent(Arc<Soft>);
impl DeviceKeyProvider for Lent {
    fn ecdh(&self, peer: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        let x = match &self.0 .1 { Some(x) => x.clone(), None => self.0 .0.ecdh(&vulti_core::PublicKey::from_sec1_bytes(&peer).unwrap()).unwrap().to_vec() };
        *self.0 .2.lock().unwrap() = Some((peer, x.clone()));
        Ok(x)
    }
}

/// Both halves; `x`: what the key says in the place of the truth.
fn open(key: &Arc<SoftwareDeviceKey>, x: Option<Vec<u8>>, own: &[u8], sealed: &[u8]) -> Option<SharePackage> {
    let soft = Arc::new(Soft(key.clone(), x, Mutex::new(None)));
    let got = open_share_package(Arc::new(Lent(soft.clone())), own.to_vec(), sealed.to_vec());
    let kept = got.as_ref().ok().cloned();
    let answer = or_error(got, F::package);
    match soft.2.lock().unwrap().take() {
        Some((peer, x)) => {
            case("open_share_package_begin", &[own, sealed], &[], Some(F::default().u8(0).b(&peer).0));
            case("open_share_package_finish", &[own, sealed, &x], &[], answer);
        }
        None => {
            case("open_share_package_begin", &[own, sealed], &[], answer.clone());
            case("open_share_package_finish", &[own, sealed, &[7; 32]], &[], answer);
        }
    }
    kept
}

fn seal(p: &SharePackage, to: &[u8]) -> Option<Vec<u8>> {
    fresh();
    let got = seal_share_package(to.to_vec(), p.clone());
    let kept = got.as_ref().ok().cloned();
    case("seal_share_package", &[to, &F::default().package(p).0], &[], or_error(got, |f, b| f.b(b)));
    kept
}

fn seal_grant(g: &LoginGrant, to: &[u8]) {
    fresh();
    case("seal_login_grant", &[to, &F::default().login_grant(g).0], &[], or_error(seal_login_grant(to.to_vec(), g.clone()), |f, b| f.b(b)));
}

fn long(k: &SoftwareDeviceKey) -> Vec<u8> { k.public_key().unwrap().to_sec1_point(false).as_bytes().to_vec() }

fn a_key(r: &mut Rng) -> Vec<u8> {
    let k = SoftwareDeviceKey::generate(&mut vulti_core::rng::OsRng);
    let b = long(&k);
    match r.below(8) { 0 => k.public_key().unwrap().to_sec1_point(true).as_bytes().to_vec(), 1 => vec![4; 65], 2 => b[..64].to_vec(), 3 => vec![], 4 => { let mut b = b; b[0] = 6; b } _ => b }
}

/// A package's JSON as another program would write it.
fn package_json(r: &mut Rng, vault: &[u8]) -> String {
    let hexed = |b: &[u8]| format!("\"{}\"", b.iter().map(|x| format!("{x:02x}")).collect::<String>());
    let blob = "ab".repeat(32);
    let totp = |r: &mut Rng| match r.below(20) { 0 => "{}".into(), 1 => "null".into(), 2 => r#"{"secret":"","issuer":"","account":"","digits":6,"period":30}"#.into(), _ => serde_json::to_string(&vulti_core::totp::Totp::from(crate::slice::totp(r))).unwrap() };
    let login = |r: &mut Rng| {
        let item = { let v = vec![("kind", word(r, &["card", "ssh", "note", "new"])), ("title", word(r, &["", "t"])), ("fields", map(r, &["a", "b", "photos"], 4, |r| word(r, &["", "x", "é"])))]; members_of(r, 1, v) };
        let file = { let v = vec![("label", word(r, &["l"])), ("name", word(r, &["n"])), ("mime", word(r, &["", "m"])), ("size", number(r)), ("blob", word(r, &[&blob, &blob, &blob, "00", &blob.to_uppercase()])), ("key", word(r, &["k"]))]; members_of(r, 6, v) };
        let mut v = vec![("id", word(r, &IDS)), ("host", word(r, &["", "bank.com"])), ("username", word(r, &["", "ann"])), ("password", word(r, &["", "pass"]))];
        if r.chance(2) { v.push(("totp", totp(r))); }
        v.push(("owner_code", flag(r)));
        v.push(("notes", word(r, &["", "a note"])));
        if r.chance(3) { v.push(("title", word(r, &["", "t"]))); }
        if r.chance(3) { v.push(("item", item)); }
        if r.chance(3) { v.push(("file", file)); }
        if r.chance(9) { v.push((r.pick(&["title", "item", "file", "totp"]), "null".into())); }
        // As an array only when none is left out: `members_of` would put them in the wrong places.
        let keep = r.0;
        let out = members_of(r, 4, v);
        if out.starts_with('[') { r.0 = keep; return r#"["e1","h","u","p",null,true,"n",null,null,null]"#.into(); }
        out
    };
    let asked = |r: &mut Rng| {
        let health = { let v = vec![("why", array(r, 3, |r| word(r, &["weak", "old"]))), ("reused", small(r)), ("group", small(r)), ("weak", word(r, &["", "w"])), ("changed", number(r))]; members_of(r, 1, v) };
        let v = vec![("id", word(r, &IDS)), ("host", word(r, &["", "h"])), ("username", word(r, &["", "u"])), ("owner_code", flag(r)), ("health", if r.chance(3) { "null".into() } else { health }), ("kind", word(r, &["", "secret"])), ("title", word(r, &["", "t"])), ("key_type", word(r, &["", "API key"]))];
        members_of(r, 3, v)
    };
    let key = |r: &mut Rng| match r.below(30) { 0 => "\"0g\"".into(), 1 => "\"+4\"".into(), 2 => "7".into(), _ => { let k = a_key(r); hexed(&k) } };
    let roster = if r.chance(40) { r.pick(&["{\"01\":\"\"}", "{\"-1\":\"\"}", "{\"256\":\"\"}", "{\"\":\"\"}", "{\"\\u0031\":\"\"}", "{\"1\":5}", "[]", "null", "{\"+1\":\"\"}", "{\"1.0\":\"\"}", "{\" 1\":\"\"}"]).into() }
        else { map(r, &["1", "2", "4", "0", "255", "10"], 4, |r| if r.chance(40) { "\"xy\"".into() } else { hex(r) }) };
    let v = vec![("v", if r.chance(30) { r.pick(&["0", "2", "255", "256", "null"]).into() } else { "1".into() }), ("vault", if r.chance(30) { hex(r) } else { hexed(vault) }), ("roster", roster), ("from", word(r, &["", "Ann's Mac"])), ("member", word(r, &MEMBERS)),
        ("seq", number(r)), ("logins", array(r, 5, login)), ("version", number(r)), ("note_keys", array(r, 12, key)), ("ask_first", array(r, 4, asked))];
    let v = members_of(r, 7, v);
    if r.chance(40) { return v[..v.len() - 1].into(); }
    v
}

fn packages(r: &mut Rng, v: &NewVault, n: u64) {
    use vulti_core::rng::OsRng;
    let vault = v.vault.to_bytes().unwrap();
    let blob = "ab".repeat(32);
    for i in 0..n {
        let key = Arc::new(SoftwareDeviceKey::generate(&mut OsRng));
        let own = long(&key);
        let s = sharing(r);
        let mut all = entries(r, 12);
        for e in &mut all { if let Some(f) = &mut e.file { if !r.chance(4) { f.blob = blob.clone(); } } }
        let id = s.members.first().map_or("m1".into(), |m| m.id.clone());
        fresh();
        let m = logins_of(r, &s, &all, &id);
        // What a session sends; now and then entries no `shared_logins` gave.
        let logins = if r.chance(3) { all.clone() } else { m.logins };
        let keys: Vec<Vec<u8>> = (0..r.below(14)).map(|_| a_key(r)).collect();
        let keys = keys.iter().chain(keys.iter().take(3)).cloned().collect();
        let p = SharePackage { vault: vault.clone(), roster: (0..r.below(4)).map(|_| (r.below(6) as u8 * 50, some_bytes(r))).collect(), from: some_text(r), member: id, seq: at(r), logins, version: if r.chance(3) { 0 } else { at(r) }, note_keys: keys, ask_first: m.ask_first };
        let Some(b) = seal(&p, &own) else { panic!("not sealed") };
        assert!(open(&key, None, &own, &b).is_some());
        if i % 4 == 0 {
            let brief = key.public_key().unwrap().to_sec1_point(true).as_bytes().to_vec();
            open(&key, None, &brief, &b);
            seal(&p, &brief);
            for bad in [vec![], vec![0], own[..64].to_vec(), vec![4; 65]] { seal(&p, &bad); open(&key, None, &bad, &b); seal_grant(&LoginGrant { id: "g".into(), member: "m".into(), until: 5, purpose: "use".into(), logins: vec![] }, &bad); }
            let other = Arc::new(SoftwareDeviceKey::generate(&mut OsRng));
            fresh();
            open(&other, None, &own, &b);
            open(&key, None, &long(&other), &b);
            for x in [0, 1, 31, 32, 33] { open(&key, Some((0..x).map(|_| r.next() as u8).collect()), &own, &b); }
        }
        let mut hurt = b.clone();
        match r.below(4) { 0 => hurt.truncate(r.below(b.len() as u64) as usize), 1 => hurt.truncate(r.below(50) as usize), 2 => { let k = r.below(33) as usize; hurt[k] ^= 1 << r.below(8); } _ => { let k = r.below(b.len() as u64) as usize; hurt[k] ^= 1 << r.below(8); } }
        open(&key, None, &own, &hurt);
        for _ in 0..6 {
            let inside = package_json(r, &vault);
            let to = vulti_core::PublicKey::from_sec1_bytes(&own).unwrap();
            let b = vulti_core::share::seal_to_device(&to, inside.as_bytes(), &mut OsRng).unwrap();
            fresh();
            open(&key, None, &own, &b);
        }
        // Grants.
        let id = s.members.first().map_or("m1".into(), |m| m.id.clone());
        for mut g in running(r, &s, &all, &id) { seal_grant(&g, &own); if r.chance(9) { g.logins.clear(); seal_grant(&g, &own); } }
    }
}

/// The largest package there is, and one byte more: the notes stay behind,
/// then the secure notes, then it is refused.
fn sizes(v: &NewVault) {
    let key = Arc::new(SoftwareDeviceKey::generate(&mut vulti_core::rng::OsRng));
    let own = long(&key);
    let package = |logins: Vec<Entry>| SharePackage { vault: v.vault.to_bytes().unwrap(), roster: HashMap::new(), from: "f".into(), member: "m".into(), seq: 1, logins, version: 0, note_keys: vec![], ask_first: vec![] };
    let note = |n: usize| Entry { id: "n".into(), item: Some(Item { kind: "note".into(), title: "t".into(), fields: HashMap::new(), folder: String::new() }), notes: "x".repeat(n), ..Entry::default() };
    let login = |password: usize, notes: usize| Entry { id: "l".into(), password: "p".repeat(password), notes: "y".repeat(notes), ..Entry::default() };
    const MOST: usize = 384 * 1024;
    let length = |p: &SharePackage| { let b = seal_share_package(own.clone(), p.clone()).unwrap(); fresh(); b.len() - 49 };
    let round = |f: &dyn Fn(usize) -> Vec<Entry>, first: usize, over: &dyn Fn(Option<SharePackage>)| {
        let pad = MOST - length(&package(f(first))) + first;
        assert_eq!(length(&package(f(pad))), MOST);
        for n in [pad - 1, pad, pad + 1, pad + 1000] {
            let sealed = seal(&package(f(n)), &own);
            let got = sealed.and_then(|b| open(&key, None, &own, &b));
            if n > pad { over(got); } else { assert_eq!(got.unwrap().logins.len(), f(n).len()); }
        }
    };
    round(&|n| vec![login(1, n), note(5)], 1, &|p| { let l = p.unwrap().logins; assert!(l.len() == 2 && l[0].notes.is_empty() && l[1].notes == "xxxxx"); });
    round(&|n| vec![login(1, 0), note(n), login(2, 0)], 1, &|p| assert_eq!(p.unwrap().logins.len(), 2));
    round(&|n| vec![login(n, 0)], 1, &|p| assert!(p.is_none()));
    round(&|n| vec![login(n, 9)], 1, &|_| ());
    let b = seal(&package(vec![note(400_000), login(5, 400_000), Entry { totp: Some(crate::slice::totp(&mut Rng(1))), owner_code: true, ..login(3, 9) }]), &own).unwrap();
    assert_eq!(open(&key, None, &own, &b).unwrap().logins.len(), 2);
    // A grant's 1 to 50.
    let one = GrantLogin { id: "e".into(), host: "h".into(), username: "u".into(), password: "p\u{1}".into(), notes: String::new(), kind: String::new(), title: String::new(), key_type: String::new(), passphrase: "x".into(), public: String::new() };
    for n in [0, 1, 2, 49, 50, 51, 80] { seal_grant(&LoginGrant { id: "g\"".into(), member: "m".into(), until: u64::MAX, purpose: "use".into(), logins: vec![one.clone(); n] }, &own); }
    // More ask-first logins than one package takes.
    for (logins, keys) in [(4090usize, 20usize), (4097, 3), (0, 4100)] {
        let mut all: Vec<Entry> = (0..logins).map(|i| Entry { id: format!("l{i:05}"), host: "h.com".into(), password: format!("p{}", i / 2), ..Entry::default() }).collect();
        all.extend((0..keys).map(|i| Entry { id: format!("k{i:05}"), item: Some(Item { kind: "secret".into(), title: format!("{i}"), fields: HashMap::new(), folder: String::new() }), ..Entry::default() }));
        let mut m = member(&mut Rng(5));
        (m.id, m.own, m.agent, m.ask, m.open_ids) = ("m".into(), false, true, logins > 0, vec!["l00007".into()]);
        let s = SharedState { all: true, ids: vec![], members: vec![m], created_at: 0, updated_at: 0, base: String::new(), codes: true, kinds: vec!["secret".into()] };
        let got = logins_of(&mut Rng(3), &s, &all, "m");
        assert_eq!(got.ask_first.len(), 4096);
        let p = SharePackage { ask_first: got.ask_first.iter().chain(&got.ask_first).take(4100).map(|a| AskFirstLogin { health: None, ..a.clone() }).collect(), ..package(vec![]) };
        if let Some(b) = seal(&p, &own) { assert_eq!(open(&key, None, &own, &b).unwrap().ask_first.len(), 4096); }
    }
}

// ---------------------------------------------------------- taking saves in

fn saves(r: &mut Rng, v: &NewVault, n: u64) {
    const SITES: [&str; 12] = ["bank.com", "www.bank.com", "okta.com", "acme.okta.com", "b.okta.com", "okta.com..", "", " ", "10.0.0.1", "github.io", "ann.github.io", "Bank.com."];
    const USERS: [&str; 4] = ["ann", "bob", "", "Ann"];
    for _ in 0..n {
        let mut s = state(r);
        s.all = r.chance(6);
        let mut all = entries(r, 8);
        for e in &mut all { e.host = r.pick(&SITES).into(); e.username = r.pick(&USERS).into(); if !r.chance(4) { e.file = None; } }
        if r.chance(2) { s.ids = all.iter().filter(|_| r.0 % 5 != 0).map(|e| e.id.clone()).collect(); }
        if r.chance(4) { let k = r.below(s.ids.len().max(1) as u64) as usize; if k < s.ids.len() { s.ids.remove(k); } }
        let mut save = entry(r);
        save.host = r.pick(&SITES).into(); save.username = r.pick(&USERS).into();
        save.edit_of = r.chance(2).then(|| r.pick(&USERS).into());
        save.item = r.chance(6).then(|| any_item(r));
        if r.chance(5) { save.item = Some(Item { kind: "note".into(), title: "t".into(), fields: HashMap::new(), folder: String::new() }); save.edit_of = r.chance(9).then(String::new).or(all.first().map(|e| e.id.clone())); }
        if !r.chance(9) { save.file = None; }
        if !r.chance(9) { save.passkey = None; }
        // A note's Edit, of a note that is there or not, shared by itself, with all notes, or not.
        let note = || Item { kind: "note".into(), title: "t".into(), fields: HashMap::new(), folder: String::new() };
        if r.chance(4) && !all.is_empty() {
            let k = r.below(all.len() as u64) as usize;
            if !r.chance(5) { all[k].item = Some(note()); all[k].deleted = r.chance(5); }
            (save.item, save.edit_of) = (Some(note()), Some(all[k].id.clone()));
            s.kinds = if r.chance(2) { vec!["card".into(), "note".into()] } else { vec!["card".into()] };
            if r.chance(2) { s.ids.retain(|i| *i != all[k].id); }
        // An Edit that names the site as a released version does, for a login on another host of it.
        } else if r.chance(4) {
            (save.host, save.item, save.file, save.passkey) = (r.pick(&["okta.com", "okta.com..", "github.io", "acme.okta.com"]).into(), None, None, None);
            save.edit_of = Some("ann".into());
            for e in &mut all { if !r.chance(4) { e.host = r.pick(&["acme.okta.com", "b.okta.com", "ann.github.io"]).into(); e.username = "ann".into(); } }
        }
        let sealed = if r.chance(4) { v.unlocked.seal_entry(&v.vault, save.clone()) } else { v.vault.seal_entry(save.clone()) };
        // (A piece of a code is refused.)
        let Ok(mut b) = sealed else { continue };
        match r.below(12) { 0 => b.truncate(r.below(b.len() as u64) as usize), 1 => { let k = r.below(b.len() as u64) as usize; b[k] ^= 1; } 2 => b.clear(), _ => {} }
        fresh();
        // No passkey of a member's is taken, as 26.9 has it and the pin has not: of one that opens, a note's Edit alone goes by what else it is.
        let a_note = save.edit_of.is_some() && save.item.as_ref().is_some_and(|i| i.kind == "note");
        let ok = v.unlocked.member_save_allowed(b.clone(), all.clone(), s.clone()) && (save.passkey.is_none() || a_note);
        let (e, f) = (F::default().entries(&all).0, frame(&s));
        case("unlocked_vault_member_save_allowed", &[&b, &e, &f], &[object(31)], Some(vec![ok as u8]));
        case("unlocked_vault_accepted_id_of", &[&b], &[object(31)], Some(F::default().s(&v.unlocked.accepted_id_of(b.clone())).0));
        case("accepted_entry_id", &[&b], &[], Some(F::default().s(&accepted_entry_id(b.clone())).0));
        case("accepted_save_id", &[&F::default().entry(&save).0, &b], &[], Some(F::default().s(&accepted_save_id(save, b.clone())).0));
    }
    let (e, f) = (F::default().entries(&[]).0, frame(&state(r)));
    for bad in [object(200), 0, r.next(), object(10), object(30)] {
        closed("unlocked_vault_member_save_allowed", &[b"x", &e, &f], &[bad]);
        closed("unlocked_vault_accepted_id_of", &[b"x"], &[bad]);
    }
    for bad in [&b""[..], &[1, 0, 0, 0], &[255; 40]] {
        case("unlocked_vault_member_save_allowed", &[b"x", bad, &f], &[object(31)], None);
        case("unlocked_vault_member_save_allowed", &[b"x", &e, bad], &[object(31)], None);
        case("accepted_save_id", &[bad, b"x"], &[], None);
        for name in ["shared_logins", "shared_blobs", "shared_ids", "shared_digest"] { case(name, &[&f, bad], &[], None); case(name, &[bad, &e], &[], None); }
        case("shareable_kinds", &[bad], &[], None);
        case("grant_item", &[bad], &[], None);
        case("running_grants", &[bad, &e, b"m"], &[0], None);
        case("running_grants", &[&f, bad, b"m"], &[0], None);
        for (a, b, c) in [(bad, &e[..], &[0; 4][..]), (&f, bad, &[0; 4]), (&f, &e, &[1, 0, 0, 0])] { case("member_logins", &[a, b, b"m", c], &[0], None); }
        case("seal_share_package", &[b"", bad], &[], None);
        case("seal_login_grant", &[b"", bad], &[], None);
    }
    case("running_grants", &[&f, &e, b"\xff"], &[0], None);
    case("member_logins", &[&f, &e, b"\xff", &[0; 4]], &[0], None);
}

pub fn cases(r: &mut Rng, scale: u64) {
    let v = a_vault();
    choices(r, 3_000 * scale);
    merges(r, &v, 1_500 * scale);
    let kinds = share_kinds();
    case("share_kinds", &[], &[], Some(kinds.iter().fold(F::default().u32(kinds.len() as u32), |f, k| f.s(&k.kind).s(&k.name).s(&k.plural)).0));
    every_field();
    for _ in 0..3_000 * scale {
        let (s, all) = (sharing(r), entries(r, 14));
        fresh();
        shares(&s, &all);
        if let Some(e) = all.first() { grants_of(e); }
        let id = s.members.first().map_or("m1".to_string(), |m| m.id.clone());
        let id = if r.chance(9) { r.pick(&MEMBERS).to_string() } else { id };
        logins_of(r, &s, &all, &id);
        running(r, &s, &all, &id);
    }
    packages(r, &v, 300 * scale);
    sizes(&v);
    saves(r, &v, 2_000 * scale);
    for at in [10, 30, 31] { ends(at); }
}
