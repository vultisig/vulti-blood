//! `SetupSession`, `ReshareSession`, the last steps of a reshare and
//! `KeyShare.partial_unlock`. All keys are made here, with the case program's random bytes.

use crate::common::*;
use crate::key::{asked, opened, vault};
use std::collections::{BTreeMap, HashMap};
use std::sync::Arc;
use vulti_ffi::*;

pub type Got<T> = std::result::Result<T, VultiError>;
/// `shares_for_me`, in an order that is always the same.
pub type Mine = BTreeMap<u8, Vec<u8>>;

pub fn blob(r: &Got<Vec<u8>>) -> Answer { match r { Ok(b) => Some(F::default().u8(0).b(b).0), Err(e) => failed(e) } }
pub fn failed(e: &VultiError) -> Answer {
    let again = match e {
        VultiError::Malformed { reason } => VultiError::Malformed { reason: reason.clone() },
        VultiError::NotEnoughDevices => VultiError::NotEnoughDevices,
        VultiError::BadPeer { device, reason } => VultiError::BadPeer { device: *device, reason: reason.clone() },
        VultiError::StaleShare => VultiError::StaleShare,
        VultiError::Other { reason } => VultiError::Other { reason: reason.clone() },
        _ => panic!("an error no session gives"),
    };
    // `--errors` counts which branches the cases reach.
    if std::env::var_os("VB_ERRORS").is_some() { eprintln!("{again:?}"); }
    or_error(Err::<(), _>(again), |f, _| f)
}
pub fn made<T>(r: &Got<Arc<T>>, at: u8) -> Answer { match r { Ok(_) => makes(at), Err(e) => failed(e) } }

pub fn list(all: &[Vec<u8>]) -> Vec<u8> { all.iter().fold(F::default().u32(all.len() as u32), |f, b| f.b(b)).0 }
fn map(all: &Mine) -> Vec<u8> { all.iter().fold(F::default().u32(all.len() as u32), |f, (d, b)| f.u8(*d).b(b)).0 }
fn hash(all: &Mine) -> HashMap<u8, Vec<u8>> { all.iter().map(|(d, b)| (*d, b.clone())).collect() }

const NAMES: [&str; 3] = ["setup_session_new", "setup_session_two_devices", "setup_session_one_device"];
const SETS: [[u8; 3]; 3] = [[1, 2, 3], [1, 2, 4], [1, 4, 5]];

fn setup(kind: usize, id: u8, context: &[u8], at: u8) -> Option<Arc<SetupSession>> {
    let c = context.to_vec();
    let s = match kind { 0 => SetupSession::new(id, c), 1 => SetupSession::two_devices(id, c), _ => SetupSession::one_device(id, c) };
    case(NAMES[kind], &[context], &[id as u64], made(&s, at));
    s.ok()
}

pub fn finalize(at: u8, s: &SetupSession, dealings: &[Vec<u8>], mine: &Mine, to: u8) -> Option<Arc<KeyShare>> {
    let k = s.finalize(dealings.to_vec(), hash(mine));
    case("setup_session_finalize", &[&list(dealings), &map(mine)], &[object(at)], made(&k, to));
    k.ok()
}

fn reshare(k: &KeyShare, from: u8, participants: &[u8], at: u8) -> Option<Arc<ReshareSession>> {
    let s = ReshareSession::new(k, participants.to_vec());
    case("reshare_session_new", &[participants], &[object(from)], made(&s, at));
    s.ok()
}

const LAST: [&str; 4] = ["reshare_finalize", "new_keys_finalize", "add_device_finalize", "emergency_finalize"];

fn last(which: usize, id: u8, old: &[u8], participants: &[u8], dealings: &[Vec<u8>], mine: &Mine, to: u8) -> Option<Arc<KeyShare>> {
    let f = [reshare_finalize, new_keys_finalize, add_device_finalize, emergency_finalize][which];
    let k = f(id, old.to_vec(), participants.to_vec(), dealings.to_vec(), hash(mine));
    case(LAST[which], &[old, participants, &list(dealings), &map(mine)], &[id as u64], made(&k, to));
    k.ok()
}
fn members(which: usize, participants: &[u8]) -> Vec<u8> {
    match which { 0 => vec![1, 2, 3], 1 => vec![1, 4, 5], 2 => vec![1, 2, 4], _ => emergency_members(participants.to_vec()) }
}

/// The result is a whole share, and is ended.
fn check(at: u8, k: &Option<Arc<KeyShare>>, r: &mut Rng) {
    let Some(k) = k else { return };
    if r.chance(6) { asked(at, k); } else { case("key_share_to_bytes", &[], &[object(at)], blob(&k.to_bytes())); }
    ends(at);
}

// ------------------------------------------------------------ other JSON

pub fn text(b: &[u8]) -> String { String::from_utf8_lossy(b).into_owned() }
/// Where the value begins and ends that follows `name` for the `n`th time.
fn value(b: &str, name: &str, n: usize) -> Option<(usize, usize)> {
    let a = b.match_indices(&format!("\"{name}\":")).nth(n)?.0 + name.len() + 3;
    let (mut deep, mut quoted) = (0, false);
    for (i, c) in b[a..].char_indices() {
        if !quoted && deep == 0 && matches!(c, ',' | '}' | ']') { return Some((a, a + i)); }
        match c { '"' => quoted = !quoted, '{' | '[' if !quoted => deep += 1, '}' | ']' if !quoted => deep -= 1, _ => {} }
    }
    Some((a, b.len()))
}
pub fn with(b: &str, name: &str, n: usize, new: &str) -> String { value(b, name, n).map_or(b.into(), |(a, z)| format!("{}{new}{}", &b[..a], &b[z..])) }
pub fn get<'a>(b: &'a str, name: &str, n: usize) -> &'a str { value(b, name, n).map_or("null", |(a, z)| &b[a..z]) }
/// Without the member, wherever it stands but first.
pub fn without(b: &str, name: &str) -> String { value(b, name, 0).map_or(b.into(), |(a, z)| format!("{}{}", &b[..a - name.len() - 4], &b[z..])) }

/// A `Part3`, `AnyDealing` or `Public` written otherwise: some still read, some do not. `names`: its members.
pub fn other(r: &mut Rng, b: &[u8], names: &[&str]) -> Vec<u8> {
    if b.is_empty() { return vec![]; }
    let b = text(b);
    let name = *r.pick_of(names);
    let v = get(&b, name, 0).to_string();
    match r.below(24) {
        0 => b.replace(':', " :\t").replace(',', " ,\r\n"),
        1 => b.replacen('{', "{\"more\":[1,{\"v3\":2}],", 1),
        2 => b.replacen('{', &format!("{{\"{name}\":null,"), 1),
        3 => format!("{},\"{name}\":{v}}}", &b[..b.len() - 1]),
        4 | 5 => with(&b, name, 0, "null"),
        6 | 7 => without(&b, name),
        8 => with(&b, name, 0, "{}"),
        9 => with(&b, name, 0, "[]"),
        // As an array, whole, and with one less or more.
        10 | 11 => format!("[{}]", names.iter().map(|n| get(&b, n, 0)).collect::<Vec<_>>().join(",")),
        12 => format!("[{}]", get(&b, names[0], 0)),
        13 => format!("[{},1]", names.iter().map(|n| get(&b, n, 0)).collect::<Vec<_>>().join(",")),
        14 => b.replacen(&format!("\"{name}\""), &format!("\"\\u{:04x}{}\"", name.as_bytes()[0], &name[1..]), 1),
        15 => { let l = v.to_lowercase(); with(&b, name, 0, &l) }
        16 => format!("{b} "),
        17 => format!("{b}{{}}"),
        18 => b[..r.below(b.len() as u64) as usize].into(),
        19 => with(&b, name, 0, &v.replacen('"', "\"00", 1)),
        20 => with(&b, name, 0, &v.replacen("\"", "\"\\u0030", 1)),
        21 => b.replacen('{', "{\"\\ud800\":1,", 1),
        22 => b.replacen('{', &format!("{{\"deep\":{}{},", "[".repeat(200), "]".repeat(200)), 1),
        _ => { let mut v = b.into_bytes(); let at = r.below(v.len() as u64) as usize; v[at] = b"0123456789ABCDEFabcdef\"{}[],:x"[r.below(30) as usize]; return v }
    }.into_bytes()
}

const PART: [&str; 3] = ["x", "k", "s"];
const SIGNED: [&str; 2] = ["v3", "sign"];

/// What a member may be sent that is wrong, or only written otherwise.
/// `foreign`: the dealings and parts of a session these do not belong to.
fn spoil(r: &mut Rng, dealings: &mut Vec<Vec<u8>>, mine: &mut Mine, foreign: &(Vec<Vec<u8>>, Mine)) {
    let (d, f) = (r.below(dealings.len().max(1) as u64) as usize, r.below(foreign.0.len() as u64) as usize);
    let ids: Vec<u8> = mine.keys().copied().collect();
    if dealings.is_empty() || ids.is_empty() { return }
    let from = *r.pick_of(&ids);
    match r.below(26) {
        0 => { dealings.remove(d); }
        1 => { let again = dealings[d].clone(); dealings.push(again); }
        2 => dealings[d] = foreign.0[f].clone(),
        3 => dealings.push(foreign.0[f].clone()),
        4 => { let more = text(&foreign.0[f]); dealings.push(with(&more, "dealer", 0, "9").into_bytes()); }
        5 => dealings.reverse(),
        6 | 7 => dealings[d] = without(&text(&dealings[d]), "sign").into_bytes(),
        8 => { mine.remove(&from); }
        9 => { mine.insert(9, mine[&from].clone()); }
        10 => { if let Some(p) = foreign.1.values().nth(f) { mine.insert(from, p.clone()); } }
        11 => { let name = r.pick(&["k", "s"]); mine.insert(from, without(&text(&mine[&from]), name).into_bytes()); }
        // One value of another's: a share that fits its commitments on one curve only.
        12 | 13 => if let Some(p) = foreign.1.values().nth(f) {
            let name = r.pick(&["x", "k", "s"]);
            mine.insert(from, with(&text(&mine[&from]), name, 0, get(&text(p), name, 0)).into_bytes());
        },
        14 => { let t = text(&dealings[d]); dealings[d] = with(&t, "proof", r.below(2) as usize, "null").into_bytes(); }
        15 => { let t = text(&dealings[d]); dealings[d] = with(&t, "commitments", r.below(2) as usize, "[]").into_bytes(); }
        16 => { let (t, o, n) = (text(&dealings[d]), text(&foreign.0[f]), r.below(2) as usize);
            let c = get(&o, "commitments", n).to_string(); dealings[d] = with(&t, "commitments", n, &c).into_bytes(); }
        17 => { let (t, n) = (text(&dealings[d]), r.below(2) as usize);
            let c = get(&t, "commitments", n).to_string(); let first = c[1..].split(',').next().unwrap_or("").trim_end_matches(']').to_string();
            dealings[d] = with(&t, "commitments", n, &if r.chance(2) { format!("[{first}]") } else { c.replacen('[', &format!("[{first},"), 1) }).into_bytes(); }
        18 => { let (t, o, n) = (text(&dealings[d]), text(&foreign.0[f]), r.below(2) as usize); dealings[d] = with(&t, "sign", 0, get(&o, "sign", 0)).into_bytes(); let _ = n; }
        19 => { let t = text(&dealings[d]); dealings[d] = with(&t, "dealer", r.below(2) as usize, r.pick(&["0", "1", "2", "3", "4", "5", "9", "255", "256"])).into_bytes(); }
        20 | 21 | 22 => dealings[d] = other(r, &dealings[d].clone(), &SIGNED),
        _ => { let t = other(r, &mine[&from].clone(), &PART); mine.insert(from, t); }
    }
}

// ---------------------------------------------------------------- setup

pub struct Set { kind: usize, pub sessions: Vec<Arc<SetupSession>>, pub dealings: Vec<Vec<u8>>, pub parts: Vec<Mine> }

/// A whole setup by sessions in places `at`..: each call of them is a case.
pub fn set(kind: usize, context: &[u8], at: u8) -> Set {
    let ids = SETS[kind];
    let sessions: Vec<_> = ids.iter().zip(at..).map(|(id, at)| setup(kind, *id, context, at).unwrap()).collect();
    let mut parts = vec![Mine::new(); 3];
    let dealings = sessions.iter().zip(at..).zip(ids).map(|((s, at), me)| {
        case("setup_session_members", &[], &[object(at)], Some(F::default().b(&s.members()).0));
        for to in 0..3 {
            let p = s.share_for(ids[to]);
            case("setup_session_share_for", &[], &[object(at), ids[to] as u64], blob(&p));
            parts[to].insert(me, p.unwrap());
        }
        let d = s.dealing();
        case("setup_session_dealing", &[], &[object(at)], blob(&d));
        d.unwrap()
    }).collect();
    Set { kind, sessions, dealings, parts }
}

fn setups(r: &mut Rng, scale: u64) {
    for n in 0..36 * scale {
        let kind = n as usize % 3;
        let context: Vec<u8> = (0..[0, 1, 16, 32, 300, 1000][r.below(6) as usize]).map(|_| r.next() as u8).collect();
        let s = set(kind, &context, 0);
        // Another session's: of the same kind and context, or not.
        let same = r.chance(2);
        let o = set(if same { kind } else { r.below(3) as usize }, if same { &context } else { b"another" }, 10);
        for i in 0..3 {
            for to in [0, 9, 255, r.next() as u8] { case("setup_session_share_for", &[], &[object(i as u8), to as u64], blob(&s.sessions[i].share_for(to))); }
            // Twice: the session stays.
            for to in [20, 21] {
                let k = finalize(i as u8, &s.sessions[i], &s.dealings, &s.parts[i], to);
                assert!(k.is_some());
                check(to, &k, r);
            }
            for _ in 0..22 {
                let (mut d, mut p) = (s.dealings.clone(), s.parts[i].clone());
                let j = r.below(3) as usize;
                let foreign = (o.dealings.clone(), if r.chance(2) { o.parts[j].clone() } else { s.parts[(i + 1) % 3].clone() });
                spoil(r, &mut d, &mut p, &foreign);
                if r.chance(4) { spoil(r, &mut d, &mut p, &foreign); }
                let k = finalize(i as u8, &s.sessions[i], &d, &p, 20);
                check(20, &k, r);
            }
            // For another member, and with nothing.
            finalize(i as u8, &s.sessions[i], &s.dealings, &s.parts[(i + 1) % 3], 20);
            finalize(i as u8, &s.sessions[i], &[], &s.parts[i], 20);
            finalize(i as u8, &s.sessions[i], &s.dealings, &Mine::new(), 20);
            // Frames that are none.
            for f in [&[][..], &[1, 0, 0, 0], &[255; 9], &[0, 0, 0, 0, 0]] {
                case("setup_session_finalize", &[f, &map(&s.parts[i])], &[object(i as u8)], None);
                case("setup_session_finalize", &[&list(&s.dealings), f], &[object(i as u8)], None);
            }
            let twice = F::default().u32(2).u8(1).b(b"{}").u8(1).b(b"{}").0;
            case("setup_session_finalize", &[&list(&s.dealings), &twice], &[object(i as u8)], None);
        }
        let _ = s.kind;
        for at in [0, 1, 2, 10, 11, 12] {
            ends(at);
            closed("setup_session_members", &[], &[object(at)]);
            closed("setup_session_dealing", &[], &[object(at)]);
            closed("setup_session_share_for", &[], &[object(at), 1]);
            closed("setup_session_finalize", &[&list(&s.dealings), &map(&s.parts[0])], &[object(at)]);
        }
    }
}

/// A scalar of P-384 and one of Ed25519 as their draws give it, and the order less 2.
fn small(v: u8) -> (Vec<u8>, Vec<u8>) { let (mut p, mut e) = (vec![0; 48], vec![0; 64]); p[47] = v; e[0] = v; (p, e) }
const LESS_TWO: (&str, &str) = ("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52971", "ebd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010");
fn unhex(s: &str) -> Vec<u8> { (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect() }

fn forced(all: Vec<Option<Vec<u8>>>) { *FORCED.lock().unwrap() = all.into(); }

/// Draws that no test meets by chance: a zero in each place, and constants that sum to zero.
fn rare_setups(r: &mut Rng, scale: u64) {
    for (kind, ids) in SETS.iter().enumerate() {
        for id in 0..=255u8 {
            if ids.contains(&id) { continue }
            setup(kind, id, b"x", 0);
        }
        case(NAMES[kind], &[b"x"], &[256], None);
    }
    for n in 0..20 * scale {
        for place in 0..8usize {
            let kind = r.below(3) as usize;
            let id = SETS[kind][n as usize % 3];
            // Device 1 draws two for `k` between the three and the three.
            let lengths: &[usize] = if id == 1 { &[48, 48, 48, 32, 32, 64, 64, 64] } else { &[48, 48, 48, 64, 64, 64] };
            if place >= lengths.len() { continue }
            forced((0..=place).map(|i| (i == place).then(|| vec![0; lengths[i]])).collect());
            let s = setup(kind, id, b"zero", 0);
            forced(vec![]);
            if let Some(s) = s {
                for to in [1, 2, 200] { case("setup_session_share_for", &[], &[object(0), to], blob(&s.share_for(to as u8))); }
                case("setup_session_dealing", &[], &[object(0)], blob(&s.dealing()));
                ends(0);
            }
        }
    }
    // Constants 1, 1 and n - 2 (the vault key's sum), or l - 2 (the root's).
    for root in [false, true] {
        for kind in 0..3 {
            let ids = SETS[kind];
            let sessions: Vec<_> = (0..3).map(|i| {
                let mut e = unhex(LESS_TWO.1); e.resize(64, 0);
                let (p, e) = if i == 2 { (unhex(LESS_TWO.0), e) } else { small(1) };
                let mut draws = vec![(!root).then_some(p), Some(small(3 + i as u8).0), Some(small(9).0)];
                if i == 0 { draws.extend([Some(vec![7; 32]), Some(vec![8; 32])]); }
                draws.push(root.then_some(e));
                forced(draws);
                let s = setup(kind, ids[i], b"sum", i as u8).unwrap();
                forced(vec![]);
                s
            }).collect();
            let dealings: Vec<_> = sessions.iter().map(|s| s.dealing().unwrap()).collect();
            for i in 0..3 {
                let mine: Mine = sessions.iter().zip(ids).map(|(s, from)| (from, s.share_for(ids[i]).unwrap())).collect();
                assert!(finalize(i as u8, &sessions[i], &dealings, &mine, 20).is_none());
            }
            for i in 0..3 { ends(i); }
        }
    }
}

// -------------------------------------------------------------- reshare

/// A share as its blob says otherwise: what a reshare or an unlock looks at.
pub fn edited(r: &mut Rng, k: &KeyShare) -> Vec<u8> {
    let b = text(&k.to_bytes().unwrap());
    match r.below(12) {
        0 => without(&b, "pq"),
        1 | 2 => without(&b, "sign"),
        3 => with(&b, "id", 0, r.pick(&["0", "9", "2", "255"])),
        4 => with(&b, "id", 1, r.pick(&["0", "9", "2", "255"])),
        5 => with(&b, "threshold", 0, r.pick(&["0", "1", "3", "255"])),
        6 => with(&b, "threshold", 1, r.pick(&["0", "1", "3", "255"])),
        7 => with(&b, "epoch", r.below(2) as usize, r.pick(&["0", "4294967295", "4294967294", "7"])),
        8 => with(&b, "secret", 0, "\"00\""),
        9 => with(&with(&b, "pq", 0, "\"00\""), "id", 0, "1"),
        10 => without(&without(&b, "sign"), "pq"),
        // The same point as a co-signer's: 6 is one, and no member.
        _ => { let vs = get(&b, "verification_shares", 0).to_string(); let one = get(&vs, "1", 0).to_string();
            with(&with(&b, "verification_shares", 0, &format!("{vs},\"cosigners\":{{\"6\":{one}}}")), "id", 0, "6") }
    }.into_bytes()
}

/// `shares`: whoever takes part, in places `at`... Their new shares, checked and ended.
fn round(r: &mut Rng, which: usize, all: &[(u8, Arc<KeyShare>)], participants: &[u8], spoiled: u64) -> Vec<(u8, Arc<KeyShare>)> {
    let to = members(which, participants);
    let run = |r: &mut Rng, at: u8| {
        let mut parts = vec![Mine::new(); to.len()];
        let mut dealings = vec![];
        for (i, p) in participants.iter().enumerate() {
            let k = &all.iter().find(|(id, _)| id == p).unwrap().1;
            opened(at, &k.to_bytes().unwrap()).unwrap();
            let s = reshare(k, at, participants, at + 1 + i as u8).unwrap();
            ends(at);
            for (n, m) in to.iter().enumerate() {
                let part = s.share_for(*m);
                case("reshare_session_share_for", &[], &[object(at + 1 + i as u8), *m as u64], blob(&part));
                parts[n].insert(*p, part.unwrap());
            }
            let odd = r.next() as u8;
            for m in [0, odd] { case("reshare_session_share_for", &[], &[object(at + 1 + i as u8), m as u64], blob(&s.share_for(m))); }
            let d = s.dealing();
            case("reshare_session_dealing", &[], &[object(at + 1 + i as u8)], blob(&d));
            dealings.push(d.unwrap());
            ends(at + 1 + i as u8);
            closed("reshare_session_dealing", &[], &[object(at + 1 + i as u8)]);
            closed("reshare_session_share_for", &[], &[object(at + 1 + i as u8), 1]);
        }
        (dealings, parts)
    };
    let (dealings, parts) = run(r, 30);
    let (again, others) = run(r, 40);
    let old = all[0].1.public_shares().unwrap();
    let mut new = vec![];
    for (n, me) in to.iter().enumerate() {
        let k = last(which, *me, &old, participants, &dealings, &parts[n], 50);
        check(50, &k, r);
        for _ in 0..spoiled {
            let (mut d, mut p, mut o, mut who, mut id) = (dealings.clone(), parts[n].clone(), old.clone(), participants.to_vec(), *me);
            let foreign = (again.clone(), if r.chance(2) { others[n].clone() } else { parts[(n + 1) % to.len()].clone() });
            match r.below(12) {
                0 => id = *r.pick_of(&[0, 1, 2, 3, 4, 5, 9, 255]),
                1 => who = r.pick(&[&[][..], &[1], &[1, 1], &[0, 1], &[1, 2, 3], &[2, 1], &[1, 9], &[1, 2], &[1, 3], &[1, 4], &[1, 5], &[4, 5], &[1, 4, 5], &[1, 0]]).to_vec(),
                2 | 3 => o = other(r, &old, &SIGNED),
                4 => { let t = text(&old); o = with(&t, "epoch", r.below(2) as usize, r.pick(&["4294967295", "4294967294", "4294967296", "-1", "3"])).into_bytes(); }
                5 => { let t = text(&old); o = with(&t, "threshold", r.below(2) as usize, r.pick(&["0", "1", "3", "255"])).into_bytes(); }
                // Another key, with the shares that go with this one.
                6 => { let (t, n) = (text(&old), r.below(2) as usize); let vs = get(&t, "verification_shares", n).to_string(); o = with(&t, "group_public", n, get(&vs, "1", 0)).into_bytes(); }
                7 => { let (t, n) = (text(&old), r.below(2) as usize); let vs = get(&t, "verification_shares", n).to_string();
                    let changed = if r.chance(2) { vs.replacen("\"1\"", "\"8\"", 1) } else { with(&vs, "1", 0, get(&t, "group_public", n)) };
                    o = with(&t, "verification_shares", n, &changed).into_bytes(); }
                _ => { spoil(r, &mut d, &mut p, &foreign); if r.chance(4) { spoil(r, &mut d, &mut p, &foreign); } }
            }
            let k = last(which, id, &o, &who, &d, &p, 50);
            check(50, &k, r);
        }
        if n == 0 {
            for f in [&[][..], &[1, 0, 0, 0], &[255; 9]] {
                case(LAST[which], &[&old, participants, f, &map(&parts[n])], &[*me as u64], None);
                case(LAST[which], &[&old, participants, &list(&dealings), f], &[*me as u64], None);
            }
            case(LAST[which], &[&old, participants, &list(&dealings), &map(&parts[n])], &[256], None);
        }
        new.push((*me, k.unwrap()));
    }
    new
}

fn reshares(r: &mut Rng, scale: u64) {
    for n in 0..15 * scale {
        // From three devices, from two, from one; with a signing root or, as of an older version, without.
        for (kind, ids) in SETS.iter().enumerate() {
            let mut all: Vec<(u8, Arc<KeyShare>)> = ids.iter().copied().zip(vault(ids)).collect();
            if n % 3 == 2 { all = all.iter().map(|(id, k)| (*id, KeyShare::from_bytes(without(&text(&k.to_bytes().unwrap()), "sign").into_bytes()).unwrap())).collect(); }
            for (id, k) in &all { tried(r, *id, k, ids); }
            for turn in 0..2 {
                let have: Vec<u8> = all.iter().map(|(id, _)| *id).collect();
                let mut who = vec![have[0], *r.pick_of(&have[1..])];
                if r.chance(4) { who.reverse(); }
                if r.chance(4) { who = have.clone(); }
                let which = if turn == 0 { [0, 2, 1][kind] } else { r.below(4) as usize };
                let which = if (n + turn) % 3 == 0 { 3 } else { which };
                all = round(r, which, &all, &who, 14);
            }
        }
    }
}

/// `reshare_session_new` and `partial_unlock` of a share, as it is and edited.
fn tried(r: &mut Rng, id: u8, k: &KeyShare, ids: &[u8]) {
    let long = k.vault_public_key();
    let mut short = long[..49].to_vec(); short[0] = 2 + (long[96] & 1);
    for turn in 0..6 {
        let blob_of = if turn == 0 { k.to_bytes().unwrap() } else { edited(r, k) };
        let Some(k) = opened(60, &blob_of) else { continue };
        let sets: [&[u8]; 9] = [ids, &[ids[0], ids[1]], &[ids[0], ids[2]], &[id], &[], &[id, id], &[0, id], &[id, 9], &[8, 9]];
        for _ in 0..4 {
            let who = *r.pick_of(&sets);
            // Now and then a zero where it draws: after the first check, `k`, the root.
            if r.chance(4) { let place = r.below(3) as usize; forced((0..=place).map(|i| (i == place).then(|| vec![0; 64])).collect()); }
            let s = reshare(&k, 60, who, 61);
            forced(vec![]);
            if let Some(s) = s {
                case("reshare_session_dealing", &[], &[object(61)], blob(&s.dealing()));
                for to in [1, 4] { case("reshare_session_share_for", &[], &[object(61), to], blob(&s.share_for(to as u8))); }
                ends(61);
            }
        }
        let mut asks = vec![long.clone(), short.clone()];
        for _ in 0..5 {
            let mut c = if r.chance(2) { long.clone() } else { short.clone() };
            match r.below(10) {
                0 => c[0] = r.next() as u8 % 8,
                1 => { let at = r.below(c.len() as u64) as usize; c[at] ^= 1 << r.below(8); }
                2 => c.truncate(r.below(c.len() as u64) as usize),
                3 => c.push(0),
                4 => c = vec![0],
                5 => c = vec![],
                6 => { c = short.clone(); c[0] ^= 1; }
                7 => { c = long.clone(); c[0] = 6 + (long[96] & 1); }
                8 => { c = short.clone(); c[1..].fill(255); }
                _ => { c = short.clone(); c[0] = 5; }
            }
            asks.push(c);
        }
        for c in asks {
            if r.chance(8) { forced(vec![Some(vec![0; 48])]); }
            let p = k.partial_unlock(c.clone());
            forced(vec![]);
            case("key_share_partial_unlock", &[&c], &[object(60)], blob(&p));
        }
        ends(60);
        closed("reshare_session_new", &[ids], &[object(60)]);
        closed("key_share_partial_unlock", &[&short], &[object(60)]);
    }
}

pub fn cases(r: &mut Rng, scale: u64) {
    // A number of another kind is none of these.
    let k = vault(&SETS[0]).remove(0);
    opened(0, &k.to_bytes().unwrap());
    setup(0, 1, b"kinds", 1);
    closed("setup_session_members", &[], &[object(0)]);
    closed("reshare_session_dealing", &[], &[object(1)]);
    closed("reshare_session_new", &[&[1, 2]], &[object(1)]);
    closed("key_share_device_id", &[], &[object(1)]);
    case("setup_session_share_for", &[], &[object(1), 256], None);
    case("reshare_session_share_for", &[], &[object(1), 256], None);
    ends(0);
    ends(1);
    rare_setups(r, scale);
    setups(r, scale);
    reshares(r, scale);
}
