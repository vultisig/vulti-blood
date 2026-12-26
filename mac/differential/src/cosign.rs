//! Co-signers: enrollment, the answer to an unlock ask, sealed parts and proofs.
//!
//! `open_enroll_part` asks the device's key between its two halves. Here a key
//! in software answers the Rust's callback, and the case has what it was asked
//! (`_begin`) and what it said (`_finish`).

use crate::common::*;
use crate::key::{asked, opened, vault};
use p384::elliptic_curve::{sec1::ToSec1Point, Group};
use serde_json::Value;
use std::sync::{Arc, Mutex};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_ffi::*;

fn fresh() { GIVEN.lock().unwrap().1.clear(); }
fn some(r: &mut Rng, n: u64) -> Vec<u8> { (0..n).map(|_| r.next() as u8).collect() }
fn blob(v: Result<Vec<u8>, VultiError>) -> Answer { or_error(v, |f, b| f.b(b)) }
fn id_of(v: Result<u8, VultiError>) -> Answer { or_error(v, |f, n| f.u8(*n)) }
fn json(b: &[u8]) -> Value { serde_json::from_slice(b).unwrap() }
fn text(v: &Value) -> Vec<u8> { serde_json::to_vec(v).unwrap() }
fn list(all: &[Vec<u8>]) -> Vec<u8> { all.iter().fold(F::default().u32(all.len() as u32), |f, b| f.b(b)).0 }

struct Lent { at: u8, k: Arc<KeyShare> }

/// A share with its JSON changed; none if it reads no more.
fn with(at: u8, k: &KeyShare, change: impl Fn(&mut Value)) -> Option<Lent> {
    let mut v = json(&k.to_bytes().unwrap());
    change(&mut v["v3"]);
    Some(Lent { at, k: opened(at, &text(&v))? })
}

fn same(at: u8, k: &KeyShare) -> Lent { Lent { at, k: opened(at, &k.to_bytes().unwrap()).unwrap() } }

fn enroll(s: &Lent, pair: &[u8], id: u8, seed: &[u8]) -> Option<Vec<u8>> {
    let got = enroll_part(&s.k, pair.to_vec(), id, seed.to_vec());
    let b = got.as_ref().ok().cloned();
    case("enroll_part", &[pair, seed], &[object(s.at), id as u64], blob(got));
    b
}

fn finish(at: u8, id: u8, public: &[u8], parts: &[Vec<u8>]) -> Option<Arc<KeyShare>> {
    let make = || enroll_cosigner(id, public.to_vec(), parts.to_vec());
    let got = make();
    case("enroll_cosigner", &[public, &list(parts)], &[id as u64], match &got { Ok(_) => makes(at), Err(_) => or_error(make().map(|_| ()), |f, _| f) });
    got.ok()
}

fn added(s: &Lent, id: u8, at: u8) -> Option<Lent> {
    let got = share_with_cosigner(&s.k, id);
    case("share_with_cosigner", &[], &[object(s.at), id as u64], match &got { Ok(_) => makes(at), Err(_) => or_error(share_with_cosigner(&s.k, id).map(|_| ()), |f, _| f) });
    Some(Lent { at, k: got.ok()? })
}

fn removed(s: &Lent, id: u8, at: u8) -> Lent {
    let k = share_without_cosigner(&s.k, id);
    case("share_without_cosigner", &[], &[object(s.at), id as u64], makes(at));
    Lent { at, k }
}

fn says(s: &Lent) {
    case("share_cosigners", &[], &[object(s.at)], Some(F::default().b(&share_cosigners(&s.k)).0));
    case("next_cosigner_id", &[], &[object(s.at)], id_of(next_cosigner_id(&s.k)));
}

/// True if it was answered.
fn unlock(s: &Lent, challenge: &[u8], allowed: &[Vec<u8>]) -> bool {
    fresh();
    let got = cosign_unlock(&s.k, challenge.to_vec(), allowed.to_vec());
    let ok = got.is_ok();
    case("cosign_unlock", &[challenge, &list(allowed)], &[object(s.at)], blob(got));
    ok
}

fn point(r: &mut Rng) -> p384::ProjectivePoint { p384::ProjectivePoint::GENERATOR * p384::Scalar::from(r.next() | 1) }
fn long(p: &p384::ProjectivePoint) -> Vec<u8> { p.to_affine().to_sec1_point(false).as_bytes().to_vec() }
fn short(p: &p384::ProjectivePoint) -> Vec<u8> { p.to_affine().to_sec1_point(true).as_bytes().to_vec() }

/// Bytes that are no form of the point, or another point: x with the other y, the point doubled, one more or less byte, any bit, no curve's.
fn near(r: &mut Rng, p: &p384::ProjectivePoint) -> Vec<u8> {
    let (l, s) = (long(p), short(p));
    match r.below(18) {
        0 => long(&-*p),
        1 => short(&-*p),
        2 => long(&p.double()),
        3 => long(&(*p + p384::ProjectivePoint::GENERATOR)),
        4 => vec![0],
        5 => vec![],
        6 => l[..96].to_vec(),
        7 => [&l[..], &[0]].concat(),
        8 => { let mut b = s.clone(); b[0] = r.next() as u8; b }
        9 => { let mut b = l.clone(); b[0] = r.next() as u8; b }
        // The compact form of SEC1: x alone.
        10 => { let mut b = s.clone(); b[0] = 5; b }
        11 => { let mut b = l.clone(); b[1..49].fill(0xff); b }
        12 => { let mut b = s.clone(); b[1..].fill(0); b }
        13 => { let mut b = l.clone(); b[1..].fill(0); b }
        14 => { let mut b = s.clone(); b.push(0); b }
        // The hybrid form.
        15 => { let mut b = l.clone(); b[0] = 6 + (l[96] & 1); b }
        16 => { let n = r.below(200); some(r, n) }
        _ => { let mut b = if r.chance(2) { l } else { s }; let i = r.below(8 * b.len() as u64); b[i as usize / 8] ^= 1 << (i % 8); b }
    }
}

/// JSON written otherwise, or damaged.
fn other(r: &mut Rng, b: &[u8]) -> Vec<u8> {
    let s = String::from_utf8(b.to_vec()).unwrap();
    match r.below(16) {
        0 => s.replace(':', " : ").replace(',', ",\n\t"),
        1 => s.replacen('{', "{\"more\":[1,{\"v3\":2}],", 1),
        2 => s.replacen("\"epoch\":", "\"epoch\":1,\"epoch\":", 1),
        3 => s.replacen("\"epoch\":", "\"epoch\":4294967296,\"was\":", 1),
        4 => s.replacen("\"epoch\":", "\"epoch\":-", 1),
        5 => s.replacen("\"epoch\"", "\"\\u0065poch\"", 1),
        6 => format!(" {s}\n"),
        7 => format!("{s}]"),
        8 => s[..r.below(s.len() as u64) as usize].into(),
        9 => format!("[{s}]"),
        10 => s.to_lowercase(),
        11 => { let at = s.rfind(",\"sign\":").unwrap_or(s.len() - 1); format!("{},\"sign\":{}}}", &s[..at], r.pick(&["null", "{}", "1", "[]"])) }
        12 => s.replacen("{\"v3\":", "[", 1).replacen(",\"sign\":", ",", 1).trim_end_matches('}').to_string() + "}]",
        13 => { let at = s.rfind(",\"sign\":").unwrap_or(s.len() - 1); format!("[{}]", s[..at].trim_start_matches("{\"v3\":")) }
        _ => { let mut v = b.to_vec(); let at = r.below(v.len() as u64) as usize; v[at] = b"0123456789ABCDEFabcdef\"{}[],:x"[r.below(30) as usize]; return v; }
    }.into_bytes()
}

/// The device's key: says `answer`, or the right one, and keeps what it was asked.
struct Device { key: SoftwareDeviceKey, answer: Option<Vec<u8>>, asked: Mutex<Option<(Vec<u8>, Vec<u8>)>> }
impl DeviceKeyProvider for Device {
    fn ecdh(&self, peer: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        let right = self.key.ecdh(&vulti_core::PublicKey::from_sec1_bytes(&peer).unwrap()).unwrap().to_vec();
        let said = self.answer.clone().unwrap_or(right);
        *self.asked.lock().unwrap() = Some((peer, said.clone()));
        Ok(said)
    }
}

fn open(key: &SoftwareDeviceKey, answer: Option<Vec<u8>>, own: &[u8], sealed: &[u8]) -> Option<Vec<u8>> {
    let d = Arc::new(Device { key: SoftwareDeviceKey::from_bytes(key.to_bytes()).unwrap(), answer, asked: Mutex::new(None) });
    let got = open_enroll_part(d.clone(), own.to_vec(), sealed.to_vec());
    let b = got.as_ref().ok().cloned();
    let answer = blob(got);
    let was = d.asked.lock().unwrap().clone();
    match was {
        Some((peer, said)) => {
            case("open_enroll_part_begin", &[own, sealed], &[], Some(F::default().u8(0).b(&peer).0));
            case("open_enroll_part_finish", &[own, sealed, &said], &[], answer);
        }
        // Refused before the key is asked: by both halves.
        None => {
            case("open_enroll_part_begin", &[own, sealed], &[], answer.clone());
            case("open_enroll_part_finish", &[own, sealed, &[1; 32]], &[], answer);
        }
    }
    b
}

fn seal(part: &[u8], key: &[u8]) -> Option<Vec<u8>> {
    fresh();
    let got = seal_enroll_part(part.to_vec(), key.to_vec());
    let b = got.as_ref().ok().cloned();
    case("seal_enroll_part", &[part, key], &[], blob(got));
    b
}

fn prove(s: &Lent, context: &[u8]) -> Option<Vec<u8>> {
    fresh();
    let got = prove_holds_share(&s.k, context.to_vec());
    let b = got.as_ref().ok().cloned();
    case("prove_holds_share", &[context], &[object(s.at)], blob(got));
    b
}

fn verify(s: &Lent, proof: &[u8], context: &[u8]) {
    case("verify_holds_share", &[proof, context], &[object(s.at)], id_of(verify_holds_share(&s.k, proof.to_vec(), context.to_vec())));
}

fn software(r: &mut Rng) -> SoftwareDeviceKey { loop { if let Ok(k) = SoftwareDeviceKey::from_bytes(some(r, 32).try_into().unwrap()) { return k; } } }

fn plain_cases(r: &mut Rng, scale: u64) {
    case("cosigner_first_id", &[], &[], Some(vec![cosigner_first_id()]));
    case("cosigner_last_id", &[], &[], Some(vec![cosigner_last_id()]));
    for id in 0..=255u8 { case("is_cosigner_id", &[], &[id as u64], Some(vec![is_cosigner_id(id) as u8])); }
    for bad in [256, 262, u64::MAX] {
        case("is_cosigner_id", &[], &[bad], None);
        case("enroll_part", &[&[1, 2], &[7; 32]], &[object(200), bad], None);
        case("enroll_cosigner", &[b"{}", &list(&[])], &[bad], None);
        case("share_with_cosigner", &[], &[object(200), bad], None);
        case("share_without_cosigner", &[], &[object(200), bad], None);
    }
    for _ in 0..1000 * scale { fresh(); let seed = new_enroll_seed(); case("new_enroll_seed", &[], &[], Some(F::default().b(&seed).0)); }
    for bad in [object(200), r.next(), 0] {
        for of in ["next_cosigner_id", "share_cosigners"] { closed(of, &[], &[bad]); }
        for of in ["share_with_cosigner", "share_without_cosigner"] { closed(of, &[], &[bad, 6]); }
        closed("enroll_part", &[&[1, 2], &[7; 32]], &[bad, 6]);
        closed("cosign_unlock", &[b"x", &list(&[])], &[bad]);
        closed("prove_holds_share", &[b"x"], &[bad]);
        closed("verify_holds_share", &[b"{}", b"x"], &[bad]);
    }
    // Lists that are cut short, too long or say too much.
    let good = list(&[vec![1; 9], vec![]]);
    for bad in [&good[..good.len() - 1], &good[..3], &[], &[&good[..], &[0]].concat(), &[255, 255, 255, 255, 1, 2, 3, 4], &[1, 0, 0, 0, 255, 255, 255, 255]] {
        case("enroll_cosigner", &[b"{}", bad], &[6], None);
        case("cosign_unlock", &[b"x", bad], &[object(200)], None);
    }
}

pub fn cases(r: &mut Rng, scale: u64) {
    plain_cases(r, scale);
    for n in 0..24 * scale {
        let members = [&[1, 2, 3][..], &[1, 2, 4], &[1, 4, 5]][n as usize % 3];
        // Places: members 0 to 2, another vault's 3, odd ones 5 on, co-signers 20 on, new ones 40 on.
        let (setup, strangers) = (vault(members), vault(members));
        let m: Vec<Lent> = setup.iter().enumerate().map(|(i, k)| same(i as u8, k)).collect();
        let stranger = same(3, &strangers[0]);
        let publics: Vec<u8> = setup[0].public_shares().unwrap();
        let bare = with(5, &m[0].k, |v| { v.as_object_mut().unwrap().remove("pq"); }).unwrap();
        let epoch = with(6, &m[1].k, |v| v["public"]["epoch"] = 7.into()).unwrap();
        let three = with(7, &m[0].k, |v| v["public"]["threshold"] = 3.into()).unwrap();
        let nobody = with(8, &m[0].k, |v| v["id"] = 9.into()).unwrap();
        let few = with(9, &m[0].k, |v| { let o = v["public"]["verification_shares"].as_object_mut().unwrap(); for i in &members[1..] { o.remove(&i.to_string()); } }).unwrap();
        let odd = [&bare, &epoch, &three, &nobody, &few, &stranger];
        for s in m.iter().chain(odd) { says(s); }

        // Enrollment by each pair, in either order.
        let mut cosigners: Vec<Lent> = vec![];
        for (i, (a, b)) in [(0, 1), (0, 2), (1, 2), (2, 0)].into_iter().enumerate() {
            let id = 6 + r.below(10) as u8;
            let seed = some(r, 32);
            let pair = if r.chance(2) { [members[a], members[b]] } else { [members[b], members[a]] };
            let one = enroll(&m[a], &pair, id, &seed).unwrap();
            let two = enroll(&m[b], &pair, id, &seed).unwrap();
            let at = 20 + i as u8;
            let parts = if r.chance(2) { vec![one.clone(), two.clone()] } else { vec![two.clone(), one.clone()] };
            let k = finish(at, id, &publics, &parts).unwrap();
            let c = Lent { at, k };
            asked(at, &c.k); says(&c);
            cosigners.push(c);
            // Refused, or a share that is not right.
            let late = enroll(&epoch, &pair, id, &seed);
            let far = enroll(&stranger, &pair, id, &seed);
            let seeded = enroll(&m[b], &pair, id, &some(r, 32)).unwrap();
            let elsewhere = enroll(&m[b], &pair, if id == 15 { 6 } else { id + 1 }, &seed).unwrap();
            let mut wrong: Vec<Vec<Vec<u8>>> = vec![vec![], vec![one.clone()], vec![one.clone(), one.clone()], vec![one.clone(), two.clone(), two.clone()], vec![one.clone(), seeded], vec![one.clone(), elsewhere]];
            wrong.extend([late, far].into_iter().flatten().map(|p| vec![one.clone(), p]));
            let mut v = json(&two);
            v["from"] = r.next().to_le_bytes()[0].into(); wrong.push(vec![one.clone(), text(&v)]);
            v["from"] = members[b].into(); v["epoch"] = 9.into(); wrong.push(vec![one.clone(), text(&v)]);
            let mut v = json(&two); v["k"] = json(&one)["k"].clone(); wrong.push(vec![one.clone(), text(&v)]);
            for _ in 0..8 { wrong.push(vec![one.clone(), other(r, &two)]); wrong.push(vec![other(r, &one), two.clone()]); }
            for w in &wrong { if let Some(k) = finish(41, id, &publics, w) { asked(41, &k); ends(41); } }
            for _ in 0..16 { let p = other(r, &publics); if let Some(k) = finish(41, id, &p, &parts) { asked(41, &k); ends(41); } }
            for x in [&bare, &three, &few, &nobody, &stranger] { finish(41, id, &x.k.public_shares().unwrap(), &parts).map(|_| ends(41)); }
            let taken = share_with_cosigner(&m[0].k, id).unwrap().public_shares().unwrap();
            finish(41, id, &taken, &parts);
            for bad in [0, 1, 4, 5, 16, 255, members[1]] { finish(41, bad, &publics, &parts); }
            finish(41, 6, b"", &[]); finish(41, 6, b"{}", &parts); finish(41, 6, b"{\"v3\":{}}", &parts);
        }
        // Parts of every kind of share, pair, id and seed.
        for s in m.iter().chain(odd).chain(&cosigners) {
            for _ in 0..12 {
                let pair: Vec<u8> = match r.below(8) { 0 => vec![], 1 => vec![s.k.device_id()], 2 => members.to_vec(), 3 => vec![s.k.device_id(); 2], 4 => vec![s.k.device_id(), 9], 5 => vec![members[0], members[1]], _ => vec![members[r.below(3) as usize], s.k.device_id()] };
                let id = if r.chance(3) { *r.pick_of(&[0, 1, 2, 4, 5, 16, 255]) } else { 6 + r.below(10) as u8 };
                let n = if r.chance(5) { r.below(70) } else { 32 };
                enroll(s, &pair, id, &some(r, n));
            }
        }

        // Public shares with and without a co-signer.
        for s in [&m[0], &m[2], &few, &nobody, &cosigners[0]] {
            for id in (4..17).chain([0, 1, 255]) {
                if let Some(k) = added(s, id, 42) { asked(42, &k.k); says(&k); let g = removed(&k, id, 43); asked(43, &g.k); says(&g); ends(43); ends(42); }
            }
            let g = removed(s, r.next() as u8, 43); asked(43, &g.k); ends(43);
        }
        // One after another, until there is no id left.
        let mut full = same(44, &m[1].k);
        for id in 6..16 { full = Lent { at: if full.at == 44 { 45 } else { 44 }, k: added(&full, id, if full.at == 44 { 45 } else { 44 }).unwrap().k }; says(&full); ends(if full.at == 44 { 45 } else { 44 }); }
        let g = removed(&full, 6 + r.below(10) as u8, 43); says(&g); asked(43, &g.k); ends(43); ends(full.at);

        // The answer to an unlock ask.
        let real = Vault::create(&setup[0]).unwrap().unlock_challenge().unwrap();
        let decoy = Vault::create(&strangers[0]).unwrap().unlock_challenge().unwrap();
        let allowed = vec![real.clone(), decoy.clone()];
        let p = p384::ProjectivePoint::from(p384::PublicKey::from_sec1_bytes(&real).unwrap());
        for c in &cosigners {
            assert!(unlock(c, &real, &allowed) && unlock(c, &decoy, &allowed));
            assert!(unlock(c, &short(&p), &allowed) && unlock(c, &real, &[vec![], vec![9; 97], short(&p)]) && unlock(c, &long(&p), &[real.clone(), real.clone()]));
            assert!(!unlock(c, &real, &[]) && !unlock(c, &real, &[decoy.clone()]) && !unlock(c, &long(&-p), &allowed) && !unlock(c, &long(&p.double()), &allowed));
            for _ in 0..25 { let q = near(r, &p); unlock(c, &q, &allowed); }
            // What is allowed is damaged; and both the same nonsense, which is no point.
            for _ in 0..12 { let q = near(r, &p); unlock(c, &real, &[q.clone()]); unlock(c, &q, &[q.clone()]); unlock(c, &q.clone(), &[decoy.clone(), q]); }
            for _ in 0..6 { let q = point(r); unlock(c, &long(&q), &allowed); unlock(c, &short(&q), &[real.clone(), long(&q)]); }
        }
        // Every bit of the challenge, against the right ones.
        for i in 0..real.len() * 8 { if (i as u64 + n) % 8 == 0 { let mut b = real.clone(); b[i / 8] ^= 1 << (i % 8); assert!(!unlock(&cosigners[0], &b, &allowed)); } }
        for s in m.iter().chain(odd) { assert!(!unlock(s, &real, &allowed)); }
        // A co-signer's id is what counts, then its place in the public shares, its share, and its share of k.
        let c = &cosigners[1].k;
        let cid = c.device_id();
        let zeros = "0".repeat(96);
        let changed = [
            with(46, c, |v| { v.as_object_mut().unwrap().remove("pq"); }),
            with(47, c, |v| { v["public"].as_object_mut().unwrap().remove("cosigners"); }),
            with(48, c, |v| v["secret"] = zeros.clone().into()),
            with(49, c, |v| v["id"] = members[0].into()),
            with(50, c, |v| v["id"] = if cid == 6 { 7 } else { cid - 1 }.into()),
            with(51, c, |v| v["id"] = 16.into()),
            with(52, &m[0].k, |v| v["id"] = 6.into()),
            with(53, c, |v| { v.as_object_mut().unwrap().remove("pq"); v["secret"] = zeros.clone().into(); }),
        ];
        for s in changed.iter().flatten() { for _ in 0..3 { unlock(s, &real, &allowed); } unlock(s, &real, &[]); unlock(s, b"", &allowed); ends(s.at); }

        // Parts sealed to a co-signer's device key.
        for _ in 0..4 {
            let (key, wrong) = (software(r), software(r));
            let pk = key.public_key().unwrap();
            let (own, brief) = (pk.to_sec1_point(false).as_bytes().to_vec(), pk.to_sec1_point(true).as_bytes().to_vec());
            let part = enroll_part(&m[0].k, members[..2].to_vec(), 6, some(r, 32)).unwrap();
            let sealed = seal(&part, &own).unwrap();
            assert_eq!(open(&key, None, &own, &sealed).unwrap(), part);
            open(&key, None, &brief, &sealed);
            seal(&part, &brief);
            open(&wrong, None, &own, &sealed);
            open(&key, None, wrong.public_key().unwrap().to_sec1_point(false).as_bytes(), &sealed);
            for n in [0, 1, 31, 32, 32, 32, 33, 64] { let x = some(r, n); open(&key, Some(x), &own, &sealed); }
            for x in [vec![0; 32], vec![0xff; 32]] { open(&key, Some(x), &own, &sealed); }
            for bad in [vec![], vec![0], own[..64].to_vec(), brief[1..].to_vec(), vec![4; 65], [&own[..], &[0]].concat(), some(r, 65)] { seal(&part, &bad); open(&key, None, &bad, &sealed); }
            for _ in 0..12 {
                let mut b = sealed.clone();
                match r.below(4) { 0 => b.truncate(r.below(sealed.len() as u64) as usize), 1 => b.push(0), 2 => { let i = r.below(33) as usize; b[i] ^= 1 << r.below(8); } _ => { let i = r.below(b.len() as u64) as usize; b[i] ^= 1 << r.below(8); } }
                open(&key, None, &own, &b);
                let t = other(r, &part);
                seal(&t, &own);
                if r.chance(2) { seal(&t, b"no key"); }
                // Sealed to the key by another program: the part written otherwise.
                let n = r.below(300);
                let inside = if r.chance(5) { some(r, n) } else { t };
                let made = vulti_core::seal::seal(&pk, &inside, b"vulti/cosign-part/v1", &mut vulti_core::rng::OsRng).unwrap();
                fresh();
                open(&key, None, &own, &made);
            }
            let made = vulti_core::seal::seal(&pk, &part, b"vulti/other/v1", &mut vulti_core::rng::OsRng).unwrap();
            fresh();
            open(&key, None, &own, &made);
        }

        // Proofs.
        for s in m.iter().chain(odd).chain(&cosigners) {
            for _ in 0..6 { let n = r.below(400); let c = some(r, n); if let Some(p) = prove(s, &c) { verify(&cosigners[0], &p, &c); } }
            let n = r.below(400);
            let context = some(r, n);
            let Some(proof) = prove(s, &context) else { continue };
            for v in [&m[0], &m[1], &cosigners[0], &epoch, &stranger, &few] { verify(v, &proof, &context); }
            for _ in 0..8 {
                let v = &cosigners[r.below(4) as usize];
                let mut c = context.clone(); c.push(1);
                verify(v, &proof, &c);
                verify(v, &other(r, &proof), &context);
                let mut j = json(&proof);
                match r.below(3) { 0 => j["id"] = (r.below(10) as u8).into(), 1 => j["epoch"] = r.below(3).into(), _ => j["s"] = json(&setup[0].to_bytes().unwrap())["v3"]["secret"].clone() }
                verify(v, &text(&j), &context);
            }
        }
        for s in m.iter().chain(odd).chain(&cosigners) { asked(s.at, &s.k); ends(s.at); closed("cosign_unlock", &[&real, &list(&allowed)], &[object(s.at)]); }
    }
}
