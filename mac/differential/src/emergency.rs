//! Emergency keys: the QR texts, `HiddenPicture` and `EmergencyKey`.
//!
//! Sealing a text and opening one that vulti-ffi sealed take 2^20 rounds, so
//! there are tens of them a seed. The format lets a text name 2^10 rounds or
//! more: `text` makes such ones, also with bodies no honest device writes, and
//! what is done with an opened key is tried on those.

use crate::common::*;
use crate::key::{asked, opened, vault};
use chacha20poly1305::aead::{Aead, KeyInit, Payload};
use chacha20poly1305::{ChaCha20Poly1305, Nonce};
use hmac::Mac;
use serde_json::Value;
use std::sync::Arc;
use vulti_ffi::*;

fn fresh() { GIVEN.lock().unwrap().1.clear(); }
fn texts(r: Result<String, VultiError>) -> Answer { or_error(r, |f, t| f.s(t)) }
fn hex(b: &[u8]) -> String { b.iter().map(|b| format!("{b:02X}")).collect() }
fn unhex(s: &str) -> Vec<u8> { (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect() }
fn some(r: &mut Rng, n: u64) -> Vec<u8> { (0..n).map(|_| r.next() as u8).collect() }

/// A QR text as emergency.rs `seal_body` makes them, of any version, rounds and body.
pub fn text(r: &mut Rng, version: u8, log2: u8, body: &[u8], passphrase: &str) -> String {
    let mac = <hmac::Hmac<sha2::Sha256> as hmac::KeyInit>::new_from_slice(passphrase.trim().as_bytes()).unwrap();
    let random = some(r, 28);
    let once = |parts: &[&[u8]]| -> [u8; 32] { let mut m = mac.clone(); parts.iter().for_each(|p| m.update(p)); m.finalize().into_bytes().into() };
    let mut u = once(&[&random[..16], &1u32.to_be_bytes()]);
    let mut key = u;
    for _ in 1..1u32 << log2 { u = once(&[&u]); key.iter_mut().zip(u).for_each(|(o, x)| *o ^= x); }
    let aad = [b"vulti/emergency/v1".as_slice(), &[version, log2]].concat();
    let ct = ChaCha20Poly1305::new((&key).into()).encrypt(Nonce::from_slice(&random[16..]), Payload { msg: body, aad: &aad }).unwrap();
    format!("VULTIK1:{}", hex(&[&[version, log2][..], &random, &ct].concat()))
}

fn json(k: &KeyShare) -> Value { serde_json::from_slice(&k.to_bytes().unwrap()).unwrap() }
fn blob(v: &Value) -> Vec<u8> { serde_json::to_vec(v).unwrap() }

/// emergency.rs `body_of`.
pub fn body(k: &KeyShare) -> Vec<u8> {
    let v = &json(k)["v3"];
    let of = |v: &Value| v.as_str().map(unhex).unwrap_or_else(|| v.as_array().map_or(vec![0; 32], |a| a.iter().map(|x| x.as_u64().unwrap() as u8).collect()));
    [&k.epoch().to_be_bytes()[..], &of(&v["secret"]), &of(&v["pq"]), &of(&v["sign"]["secret"])].concat()
}

const SPACE: [char; 12] = [' ', '\t', '\n', '\r', '\u{b}', '\u{85}', '\u{a0}', '\u{1680}', '\u{2009}', '\u{2028}', '\u{3000}', '\u{200b}'];
fn space(r: &mut Rng) -> String { let n = if r.chance(3) { r.below(4) } else { 0 }; (0..n).map(|_| *r.pick_of(&SPACE)).collect() }

fn passphrase(r: &mut Rng, short: bool) -> String {
    let n = match (short, r.below(6)) { (true, _) => r.below(8), (_, 0) => 8, (_, 1) => 60 + r.below(10), (_, 2) => 100 + r.below(100), _ => 8 + r.below(20) };
    let plain = r.chance(2);
    let s: String = (0..n).map(|_| if plain { char::from(33 + r.below(94) as u8) } else { *r.pick_of(&['a', 'é', 'ß', '中', '€', '😀', '\u{301}', ' ', '-', 'Σ', 'İ', 'Ä']) }).collect();
    space(r) + &s + &space(r)
}

/// A vault's name: `p` written otherwise, one that is refused, or another.
fn name(r: &mut Rng, p: &str) -> String {
    match r.below(9) {
        0 => p.to_uppercase(),
        1 => p.to_lowercase(),
        2 => format!("  {}\t", p.split_whitespace().collect::<Vec<_>>().join("  \u{a0}")),
        3 => String::new(),
        4 => " \n".into(),
        5 => "a\u{0}b".into(),
        6 => p.trim().chars().take(64).collect(),
        7 => p.into(),
        _ => "My Vault".into(),
    }
}

/// The four that make a text, with a share in place `at`.
fn sealing(which: u64, at: u8, k: &KeyShare, spare: &[u8], epoch: u32, p: &str, v: &str) -> Option<String> {
    fresh();
    let (p1, v1) = (p.to_string(), v.to_string());
    let (name, a, n, got) = match which {
        0 => ("seal_emergency_key", vec![p.as_bytes(), v.as_bytes()], object(at), seal_emergency_key(k, p1, v1)),
        1 => ("seal_emergency_code", vec![spare, p.as_bytes(), v.as_bytes()], object(at), seal_emergency_code(k, spare.to_vec(), p1, v1)),
        2 => ("decoy_emergency_key", vec![p.as_bytes(), v.as_bytes()], epoch as u64, decoy_emergency_key(epoch, p1, v1)),
        _ => ("decoy_emergency_code", vec![p.as_bytes(), v.as_bytes()], epoch as u64, decoy_emergency_code(epoch, p1, v1)),
    };
    let text = got.as_ref().ok().cloned();
    case(name, &a, &[n], texts(got));
    text
}

/// Opened by both, and what an opened key says of itself.
pub fn open(at: u8, t: &str, p: &str) -> Option<Arc<EmergencyKey>> {
    let got = EmergencyKey::open(t.into(), p.into());
    let answer = match &got { Ok(_) => makes(at), Err(_) => or_error(EmergencyKey::open(t.into(), p.into()).map(|_| ()), |f, _| f) };
    case("emergency_key_open", &[t.as_bytes(), p.as_bytes()], &[], answer);
    let k = got.ok()?;
    says(at, &k);
    Some(k)
}

fn says(at: u8, k: &EmergencyKey) {
    case("emergency_key_epoch", &[], &[object(at)], Some(k.epoch().to_le_bytes().to_vec()));
    case("emergency_key_is_hidden", &[], &[object(at)], Some(vec![k.is_hidden() as u8]));
}

fn share_for(at: u8, k: &EmergencyKey, own_at: u8, own: &KeyShare, new: u8) {
    let got = k.share_for(own);
    let answer = match &got { Ok(_) => makes(new), Err(_) => or_error(k.share_for(own).map(|_| ()), |f, _| f) };
    case("emergency_key_share_for", &[], &[object(at), object(own_at)], answer);
    if let Ok(s) = got { asked(new, &s); ends(new); }
}

fn picture(at: u8, p: &HiddenPicture) { case("hidden_picture_bytes", &[], &[object(at)], Some(F::default().b(&p.bytes()).0)); }

pub fn picture_of(at: u8, b: &[u8]) -> Option<Arc<HiddenPicture>> {
    let p = HiddenPicture::from_bytes(b.to_vec());
    case("hidden_picture_from_bytes", &[b], &[], match &p { Ok(_) => makes(at), Err(_) => or_error(HiddenPicture::from_bytes(b.to_vec()).map(|_| ()), |f, _| f) });
    p.ok()
}

pub fn seal(at: u8, p: &HiddenPicture, share_at: u8, k: &KeyShare) -> Option<Vec<u8>> {
    fresh();
    let got = p.seal(k);
    let b = got.as_ref().ok().cloned();
    case("hidden_picture_seal", &[], &[object(at), object(share_at)], or_error(got, |f, b| f.b(b)));
    b
}

/// A share as an app may have it: another id, no share of k, no root, ids of the public shares moved.
fn changed(r: &mut Rng, k: &KeyShare, other: &KeyShare) -> Vec<u8> {
    let mut j = json(k);
    let v = &mut j["v3"];
    match r.below(12) {
        0 => v["id"] = r.below(8).into(),
        1 => { v.as_object_mut().unwrap().remove("pq"); }
        2 => { v.as_object_mut().unwrap().remove("sign"); }
        3 => v["sign"] = json(other)["v3"]["sign"].clone(),
        4 => v["public"]["epoch"] = r.below(4).into(),
        5 => { v["public"]["verification_shares"].as_object_mut().unwrap().remove(*r.pick_of(&["4", "5"])); }
        6 => { v["sign"]["public"]["verification_shares"].as_object_mut().unwrap().remove(*r.pick_of(&["4", "5"])); }
        7 => {
            let m = v["public"]["verification_shares"].as_object_mut().unwrap();
            let (four, five) = (m.get("4").cloned(), m.get("5").cloned());
            if let Some(f) = four { m.insert("5".into(), f); }
            if let (Some(f), true) = (five, r.chance(2)) { m.insert("4".into(), f); }
        }
        8 => v["sealed_key"] = some(r, 145).into(),
        9 => { let m = v["sign"]["public"]["verification_shares"].as_object_mut().unwrap(); let x = m["1"].clone(); m.insert("4".into(), x); }
        _ => {}
    }
    blob(&j)
}

/// A body: scalars at the ends of their ranges or past them, or no root.
fn odd(r: &mut Rng, mut b: Vec<u8>) -> Vec<u8> {
    let n384 = unhex("ffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973");
    let n256 = unhex("ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551");
    let l = unhex("edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010");
    let (at, order, big) = *r.pick_of(&[(4, &n384, true), (52, &n256, true), (84, &l, false)]);
    let mut v = order.clone();
    let last = if big { v.len() - 1 } else { 0 };
    match r.below(6) { 0 => v[last] -= 1, 1 => v[last] += 1, 2 => v.fill(0), 3 => v.fill(0xff), 4 => { v.fill(0); v[last] = 1; } _ => {} }
    b[at..at + v.len()].copy_from_slice(&v);
    b
}

pub fn hide(at: u8, p: &HiddenPicture, rgba: &[u8], w: u32, h: u32) -> Option<MarkedPicture> {
    let mut made = None;
    let answer = or_error(p.hide(rgba.to_vec(), w, h).map(|m| made.insert(m)), |f, m| f.b(&m.rgba).u32(m.width).u32(m.height));
    case("hidden_picture_hide", &[rgba], &[object(at), w as u64, h as u64], answer);
    made
}

pub fn find(at: u8, rgba: &[u8], w: u32, h: u32) -> Option<Arc<EmergencyKey>> {
    let k = EmergencyKey::from_picture(rgba.to_vec(), w, h);
    let answer = match &k { Ok(_) => makes(at), Err(_) => or_error(EmergencyKey::from_picture(rgba.to_vec(), w, h).map(|_| ()), |f, _| f) };
    case("emergency_key_from_picture", &[rgba], &[w as u64, h as u64], answer);
    k.ok()
}

/// Keys hidden in pictures and found again: seconds each, so a part of its own.
pub fn pictures(r: &mut Rng, scale: u64) {
    // Sizes that are not the picture's, and shapes that no key fits in or is read from: refused before any work.
    let p = picture_of(20, &some(r, 16)).unwrap();
    for n in 0..400 * scale {
        let (w, h) = match n % 5 { 0 => (r.below(40) as u32, r.below(40) as u32), 1 => (r.below(15) as u32, r.below(200) as u32), 2 => (16 + r.below(8) as u32, 200 + r.below(99) as u32), 3 => (0, r.next() as u32), _ => (r.below(30) as u32, 16) };
        let mut b = some(r, w as u64 * h as u64 * 4);
        // Whole, it would be tried at every strength: too slow for so many.
        if w.min(h) >= 16 && w.max(h) < 7 * w.min(h) { b.pop(); } else if r.chance(3) { b.truncate(r.below(b.len() as u64 + 1) as usize); } else if r.chance(3) { b.push(0); }
        assert!(hide(20, &p, &b, w, h).is_none());
        assert!(find(30, &b, w, h).is_none());
    }
    for (w, h) in [(1 << 31, 1 << 31), (u32::MAX, u32::MAX), (1 << 16, 1 << 16), (1 << 31, 2), (1, 1 << 30)] {
        for b in [&[][..], &[0; 4], &[0; 8]] { hide(20, &p, b, w, h); find(30, b, w, h); }
    }
    for (w, h) in [(1u64 << 32, 1), (1, 1 << 32), (u64::MAX, 1)] {
        case("hidden_picture_hide", &[&[0; 4]], &[object(20), w, h], None);
        case("emergency_key_from_picture", &[&[0; 4]], &[w, h], None);
    }
    for bad in [object(200), 0, u64::MAX] { closed("hidden_picture_hide", &[&[0; 4]], &[bad, 1, 1]); }
    ends(20);
    closed("hidden_picture_hide", &[&[0; 4]], &[object(20), 1, 1]);
    // Pictures with no key in them.
    for n in 0..8 * scale as u32 {
        let (w, h) = (100 + r.below(500) as u32, 100 + r.below(500) as u32);
        let b = if n % 3 == 0 { some(r, w as u64 * h as u64 * 4) } else { emergency_gallery_picture(r.next() as u32, w, h) };
        find(30, &b, w, h).inspect(|_| ends(30));
    }

    for n in 0..2 * scale as u32 {
        let all = vault([&[1, 4, 5][..], &[1, 2, 4]][n as usize % 2]);
        let k: Vec<_> = all.iter().enumerate().map(|(i, k)| opened(i as u8, &k.to_bytes().unwrap()).unwrap()).collect();
        let (p, q) = (picture_of(20, &some(r, 16)).unwrap(), picture_of(21, &some(r, 16)).unwrap());
        let (w, h) = [(2048, 2048), (700 + r.below(300) as u32, 900), (300, 200 + r.below(99) as u32), (2600, 1900)][r.below(4) as usize];
        let source = emergency_gallery_picture(r.next() as u32, w, h);
        let Some(m) = hide(20, &p, &source, w, h) else { for at in [0, 1, 2, 20, 21] { ends(at); } continue };
        // As it is, and changed: noise, a corner painted over, cut, upside down.
        let (w, h) = (m.width as usize, m.height as usize);
        for change in 0..5 {
            let (mut b, mut h2) = (m.rgba.clone(), h);
            match change {
                1 => for v in &mut b { *v = v.saturating_add(r.below(24) as u8); },
                2 => for y in 0..h / 3 { b[4 * y * w..4 * y * w + 4 * (w / 2)].fill(9); },
                3 => { h2 = h * 3 / 4; b.truncate(4 * w * h2); }
                4 => b.reverse(),
                _ => {}
            }
            if let Some(o) = find(30, &b, w as u32, h2 as u32) {
                says(30, &o);
                for (at, x) in [(20, &p), (21, &q)] { case("emergency_key_is_key_of", &[], &[object(30), object(at)], Some(vec![o.is_key_of(x) as u8])); }
                ends(30);
            } else { assert!(change != 0); }
        }
        let o = find(30, &m.rgba, m.width, m.height).unwrap();
        for i in 0..3 { for s in 0..3 { for (pat, x) in [(20, &p), (21, &q)] {
            let mut sealed = seal(pat, x, s, &k[s as usize]).unwrap_or(vec![4; 145]);
            for damage in 0..4 {
                match damage { 1 => sealed[20] ^= 1, 2 => sealed[0] = 3, 3 => { sealed.pop(); } _ => {} }
                let own = k[i as usize].with_sealed_key(sealed.clone());
                case("key_share_with_sealed_key", &[&sealed], &[object(i)], makes(10));
                share_for(30, &o, 10, &own, 40);
                ends(10);
            }
        } } }
        share_for(30, &o, 0, &k[0], 40);
        for at in [0, 1, 2, 20, 21, 30] { ends(at); }
    }
}

pub fn cases(r: &mut Rng, scale: u64) {
    case("emergency_device_id", &[], &[], Some(vec![emergency_device_id()]));
    case("spare_key_id", &[], &[], Some(vec![spare_key_id()]));
    case("min_passphrase_length", &[], &[], Some(min_passphrase_length().to_le_bytes().to_vec()));
    for n in 0..1500 * scale {
        let len = if n % 9 == 0 { r.below(400) } else { r.below(6) };
        let ids: Vec<u8> = (0..len).map(|_| if r.chance(3) { r.next() as u8 } else { r.below(7) as u8 }).collect();
        case("emergency_members", &[&ids], &[], Some(F::default().b(&emergency_members(ids.clone())).0));
        fresh();
        let sealed = emergency_decoy_sealed();
        case("emergency_decoy_sealed", &[], &[], Some(F::default().b(&sealed).0));
    }
    // No such object, a made-up number, and one of another kind.
    let mine = vault(&[1, 4, 5]);
    let four = opened(0, &mine[1].to_bytes().unwrap()).unwrap();
    let p = picture_of(1, &[7; 16]).unwrap();
    let short = text(r, 5, 10, &body(&four), "a passphrase");
    let key = open(2, &short, "a passphrase").unwrap();
    for bad in [object(200), r.next(), 0, u64::MAX] {
        for of in ["hidden_picture_bytes", "emergency_key_epoch", "emergency_key_is_hidden"] { closed(of, &[], &[bad]); }
        for (of, a, b) in [("hidden_picture_seal", 1, 0), ("emergency_key_is_key_of", 2, 1), ("emergency_key_share_for", 2, 0)] {
            closed(of, &[], &[object(a), bad]);
            closed(of, &[], &[bad, object(b)]);
        }
        closed("seal_emergency_key", &[b"a passphrase", b"main"], &[bad]);
        closed("seal_emergency_code", &[&[4; 145], b"a passphrase", b"main"], &[bad]);
    }
    for (of, wrong) in [("hidden_picture_bytes", 0), ("hidden_picture_bytes", 2), ("emergency_key_epoch", 0), ("emergency_key_epoch", 1), ("emergency_key_is_hidden", 1)] { closed(of, &[], &[object(wrong)]); }
    for a in 0..3 { for b in 0..3 {
        if (a, b) != (1, 0) { closed("hidden_picture_seal", &[], &[object(a), object(b)]); }
        if (a, b) != (2, 1) { closed("emergency_key_is_key_of", &[], &[object(a), object(b)]); }
        if (a, b) != (2, 0) { closed("emergency_key_share_for", &[], &[object(a), object(b)]); }
    } }
    closed("seal_emergency_key", &[b"a passphrase", b"main"], &[object(1)]);
    says(2, &key); picture(1, &p); asked(0, &four);
    // No text, and numbers that are no u32.
    for bad in [&b"\xff\xfe passphrase"[..], b"a passphras\xc3"] {
        case("seal_emergency_key", &[bad, b"main"], &[object(0)], None);
        case("seal_emergency_key", &[b"a passphrase", bad], &[object(0)], None);
        case("seal_emergency_code", &[&[4; 145], bad, b"main"], &[object(0)], None);
        case("decoy_emergency_key", &[bad, b"main"], &[1], None);
        case("decoy_emergency_code", &[b"a passphrase", bad], &[1], None);
        case("emergency_key_open", &[bad, b"a passphrase"], &[], None);
        case("emergency_key_open", &[short.as_bytes(), bad], &[], None);
        case("is_emergency_key", &[bad], &[], None);
    }
    case("decoy_emergency_key", &[b"a passphrase", b"main"], &[1 << 32], None);
    case("decoy_emergency_code", &[b"a passphrase", b"main"], &[u64::MAX], None);
    for at in 0..3 { ends(at); }

    for n in 0..40 * scale {
        let members = [&[1, 4, 5][..], &[1, 2, 4], &[1, 2, 3]][if n % 8 == 7 { 2 } else { n as usize % 2 }];
        let (all, others) = (vault(members), vault(members));
        // Places: shares 0 to 9, pictures 20 on, keys 30 on, new shares 40 on.
        let k: Vec<_> = all.iter().enumerate().map(|(i, k)| opened(i as u8, &k.to_bytes().unwrap()).unwrap()).collect();
        let odd_shares: Vec<_> = (3..10u8).filter_map(|at| { let i = r.below(3) as usize; Some((at, opened(at, &changed(r, &k[i], &others[i]))?)) }).collect();
        let shares: Vec<(u8, Arc<KeyShare>)> = k.iter().enumerate().map(|(i, k)| (i as u8, k.clone())).chain(odd_shares).collect();

        // Pictures.
        fresh();
        let made = HiddenPicture::new();
        case("hidden_picture_new", &[], &[], makes(20));
        let decoy = HiddenPicture::decoy();
        case("hidden_picture_decoy", &[], &[], makes(21));
        picture(20, &made); picture(21, &decoy);
        let again = picture_of(22, &made.bytes()).unwrap();
        for _ in 0..12 { let n = if r.chance(2) { 16 } else { r.below(40) }; let b = some(r, n); if let Some(p) = picture_of(23, &b) { picture(23, &p); ends(23); } }
        let mut spares = vec![];
        for (at, k) in &shares { for (pat, p) in [(20, &made), (21, &decoy), (22, &again)] { spares.extend(seal(pat, p, *at, k)); } }
        picture(20, &made);

        // What is refused before anything is stretched.
        for _ in 0..60 {
            let (at, k) = r.pick_of(&shares).clone();
            let short = r.chance(3);
            let p = passphrase(r, short);
            let mut v = name(r, &p);
            let which = r.below(4);
            let mut spare = if spares.is_empty() || r.chance(3) { some(r, 145) } else { r.pick_of(&spares).clone() };
            if r.chance(3) { spare.truncate(r.below(146) as usize); }
            // Goes on to the slow part: it is made one that does not.
            let slow = match which { 0 => matches!(k.device_id(), 4 | 5) && json(&k)["v3"]["pq"].is_string(), 1 => k.device_id() == 4 && spare.len() == 145 && spare[0] == 4 && json(&k)["v3"]["pq"].is_string(), _ => true };
            if slow { v = p.clone(); }
            sealing(which, at, &k, &spare, r.next() as u32, &p, &v);
        }

        // Texts with few rounds.
        let mut keys = vec![];
        for i in 0..14u8 {
            let p = passphrase(r, i % 5 == 4);
            let from = r.pick_of(&k).clone();
            let mut b = body(&from);
            if r.chance(3) { b = odd(r, b); }
            if r.chance(6) { b[..4].copy_from_slice(&(r.next() as u32).to_be_bytes()); }
            let version = 3 + r.below(4) as u8;
            if version < 5 { b.truncate(84); }
            if version % 2 == 0 { b.extend(some(r, if version == 6 { 145 } else { 113 })); }
            let log2 = 10 + r.below(3) as u8;
            let t = text(r, version, log2, &b, &p);
            let (a, z) = (space(r), space(r));
            if let Some(o) = open(30 + i, &format!("{a}{t}{z}"), p.trim()) { keys.push((30 + i, o)); }
            // Written otherwise, damaged, or with another passphrase.
            for _ in 0..12 {
                let mut c: Vec<char> = t.chars().collect();
                let mut q = p.clone();
                match r.below(10) {
                    0 => c = t.to_lowercase().chars().collect(),
                    1 => c = c[..8].iter().copied().chain(t[8..].to_lowercase().chars()).collect(),
                    2 => c.truncate(r.below(t.len() as u64) as usize),
                    3 => c.push('0'),
                    4 => c.extend(['0', '0']),
                    5 => { c[9] = char::from(b'0' + r.below(10) as u8); }
                    6 => { c[10] = '0'; c[11] = *r.pick_of(&['0', '9', 'A', 'B', 'a']); }
                    7 => q.push('x'),
                    8 => q = passphrase(r, true),
                    _ => { let at = 12 + r.below(t.len() as u64 - 12) as usize; c[at] = *r.pick_of(&['0', '1', 'F', 'f', 'G', ' ', 'é']); }
                }
                let t: String = c.into_iter().collect();
                case("is_emergency_key", &[t.as_bytes()], &[], Some(vec![is_emergency_key(t.clone()) as u8]));
                if let Some(o) = open(60, &t, &q) { says(60, &o); ends(60); }
            }
        }
        for (at, o) in &keys {
            for (own_at, own) in &shares { share_for(*at, o, *own_at, own, 70); }
            let (pat, p) = *r.pick_of(&[(20, &made), (21, &decoy)]);
            case("emergency_key_is_key_of", &[], &[object(*at), object(pat)], Some(vec![o.is_key_of(p) as u8]));
        }
        for (at, _) in keys { ends(at); closed("emergency_key_epoch", &[], &[object(at)]); closed("emergency_key_share_for", &[], &[object(at), object(0)]); }
        for at in 20..23 { ends(at); closed("hidden_picture_bytes", &[], &[object(at)]); }
        for (at, k) in &shares { asked(*at, k); ends(*at); }
    }

    // At the rounds the app uses: 2^20.
    for n in 0..14 * scale {
        let all = vault(&[1, 4, 5]);
        // Now and then of a vault with no signing root.
        let k: Vec<_> = all.iter().enumerate().map(|(i, k)| { let mut j = json(k); if n % 3 == 2 { j["v3"].as_object_mut().unwrap().remove("sign"); } opened(i as u8, &blob(&j)).unwrap() }).collect();
        fresh();
        let made = HiddenPicture::new();
        case("hidden_picture_new", &[], &[], makes(20));
        let spare = seal(20, &made, 2, &k[2]).unwrap();
        for which in 0..4 {
            let at = if which == 0 && n % 2 == 1 { 2 } else { 1 };
            let p = passphrase(r, false);
            let Some(t) = sealing(which, at, &k[at as usize], &spare, r.next() as u32, &p, r.pick(&["main", "My Vault", "", "a\u{0}", "ΟΔΟΣ"])) else { continue };
            let o = open(30, &t, &p).unwrap();
            for own in 0..3 { share_for(30, &o, own, &k[own as usize], 40); }
            ends(30);
            if n % 4 == 0 { assert!(open(30, &t, &format!("{}x", p.trim())).is_none()); }
        }
        for at in [0, 1, 2, 20] { ends(at); }
    }
}
