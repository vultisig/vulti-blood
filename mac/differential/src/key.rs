//! `KeyShare`: what needs nothing but the share. The shares are made by
//! vulti-ffi's own setup and reshare, with the case program's random bytes.

use crate::common::*;
use std::collections::HashMap;
use std::sync::Arc;
use vulti_ffi::*;

/// The shares of a new vault for `members`: [1, 2, 3], [1, 2, 4] or [1, 4, 5].
pub fn vault(members: &[u8]) -> Vec<Arc<KeyShare>> {
    let context = b"a session".to_vec();
    let make = |m: u8| match members { [1, 2, 3] => SetupSession::new(m, context.clone()), [1, 2, 4] => SetupSession::two_devices(m, context.clone()), _ => SetupSession::one_device(m, context.clone()) }.unwrap();
    let all: Vec<_> = members.iter().map(|m| make(*m)).collect();
    let dealings: Vec<_> = all.iter().map(|s| s.dealing().unwrap()).collect();
    let made = all.iter().zip(members).map(|(s, me)| {
        let mine: HashMap<u8, Vec<u8>> = all.iter().zip(members).map(|(d, from)| (*from, d.share_for(*me).unwrap())).collect();
        s.finalize(dealings.clone(), mine).unwrap()
    }).collect();
    GIVEN.lock().unwrap().1.clear();
    made
}

fn bytes(b: Vec<u8>) -> Answer { Some(F::default().b(&b).0) }
fn blob(r: std::result::Result<Vec<u8>, VultiError>) -> Answer { or_error(r, |f, b| f.b(b)) }

/// Every call of the share in place `at`.
pub fn asked(at: u8, k: &KeyShare) {
    let h = [object(at)];
    let c = |name: &str, a: Answer| case(name, &[], &h, a);
    c("key_share_to_bytes", blob(k.to_bytes()));
    c("key_share_device_id", Some(vec![k.device_id()]));
    c("key_share_epoch", Some(k.epoch().to_le_bytes().to_vec()));
    c("key_share_members", bytes(k.members()));
    c("key_share_has_emergency_key", Some(vec![k.has_emergency_key() as u8]));
    c("key_share_is_one_device", Some(vec![k.is_one_device() as u8]));
    c("key_share_sealed_key", Some(match k.sealed_key() { Some(s) => F::default().u8(1).b(&s), None => F::default().u8(0) }.0));
    c("key_share_public_shares", blob(k.public_shares()));
    c("key_share_has_signing_root", Some(vec![k.has_signing_root() as u8]));
    c("key_share_signing_epoch", Some(match k.signing_epoch() { Some(e) => F::default().u8(1).u32(e), None => F::default().u8(0) }.0));
    c("key_share_vault_public_key", bytes(k.vault_public_key()));
}

/// The share is read from its blob, by both.
pub fn opened(at: u8, b: &[u8]) -> Option<Arc<KeyShare>> {
    let k = KeyShare::from_bytes(b.to_vec());
    case("key_share_from_bytes", &[b], &[], match &k { Ok(_) => makes(at), Err(_) => or_error(KeyShare::from_bytes(b.to_vec()).map(|_| ()), |f, _| f) });
    k.ok()
}

/// A blob written otherwise: some of these still read, some do not.
fn other(r: &mut Rng, b: &str) -> String {
    let cut = |b: &str, from: &str, to: &str| -> Option<String> { let a = b.find(from)?; let z = a + b[a..].find(to)?; Some(format!("{}{}", &b[..a], &b[z..])) };
    match r.below(24) {
        0 => b.replace(":", " : ").replace(",", ",\n\t"),
        1 => b.replacen("{\"v3\":", "{\"x\":[1,{\"v3\":2}],\"v3\":", 1),
        2 => b.replacen("{\"v3\":", "{\"v3\":null,\"v3\":", 1),
        3 => b.replacen("\"epoch\":", "\"epoch\":1,\"epoch\":", 1),
        4 => cut(b, ",\"pq\":", ",\"sign\"").unwrap_or(b.into()),
        5 => cut(b, ",\"sign\":", "}}").map(|s| s.replacen("}}", "}", 0)).unwrap_or(b.into()),
        6 => b.replacen("\"pq\":\"", "\"pq\":null,\"old\":\"", 1),
        7 => b.replacen("\"id\":", "\"id\":25", 1),
        8 => b.replacen("\"id\":", "\"id\":-", 1),
        9 => b.replacen("\"secret\":\"", "\"secret\":\"FF", 1),
        n @ (10 | 11) => {
            let Some(a) = b.find("\"secret\":\"").map(|a| a + 10) else { return b.into() };
            let Some(z) = b[a..].find('"').map(|z| a + z) else { return b.into() };
            let new = if n == 11 { b[a..z].to_lowercase() } else { (if r.chance(2) { "0" } else { "F" }).repeat(z - a) };
            format!("{}{new}{}", &b[..a], &b[z..])
        }
        12 => b.replacen("\"1\":", "\"01\":", 1),
        13 => b.replacen("\"1\":", "\"6\":", 1),
        14 => b.replacen("\"threshold\":2", "\"threshold\":2.0", 1),
        15 => b.replacen("\"epoch\":0", "\"epoch\":4294967296", 1),
        // As after many key changes: the vault key's epoch, or that and the signing root's.
        20 | 21 => b.replacen("\"epoch\":0", &format!("\"epoch\":{}", r.next() as u32), 1),
        22 | 23 => b.replace("\"epoch\":0", &format!("\"epoch\":{}", r.below(300))),
        16 => format!("{b} "),
        17 => format!("{b}x"),
        18 => b.replacen("v3", "\\u00763", 1),
        _ => { let mut v = b.as_bytes().to_vec(); let at = r.below(v.len() as u64) as usize; v[at] = b"0123456789ABCDEFabcdef\"{}[],:x"[r.below(30) as usize]; String::from_utf8_lossy(&v).into_owned() }
    }
}

pub fn cases(r: &mut Rng, scale: u64) {
    for b in [&b""[..], b"{}", b"[]", b"null", b"{\"v3\":{}}", b"{\"v3\":[]}", b"\xff", b"{\"v3\":"] { opened(0, b); }
    for name in ["to_bytes", "device_id", "epoch", "members", "has_emergency_key", "is_one_device", "sealed_key", "public_shares", "has_signing_root", "signing_epoch", "vault_public_key"] {
        closed(&format!("key_share_{name}"), &[], &[object(200)]);
        closed(&format!("key_share_{name}"), &[], &[r.next()]);
    }
    closed("key_share_with_sealed_key", &[b"x"], &[object(200)]);
    for n in 0..60 * scale {
        for (at, k) in vault([&[1, 2, 3][..], &[1, 2, 4], &[1, 4, 5]][n as usize % 3]).iter().enumerate() {
            let (at, b) = (at as u8, k.to_bytes().unwrap());
            let k = opened(at, &b).unwrap();
            asked(at, &k);
            // Another beside it: the first stays as it was.
            let sealed: Vec<u8> = (0..r.below(200)).map(|_| r.next() as u8).collect();
            let s = k.with_sealed_key(sealed.clone());
            case("key_share_with_sealed_key", &[&sealed], &[object(at)], makes(at + 10));
            asked(at + 10, &s);
            asked(at, &k);
            ends(at);
            closed("key_share_to_bytes", &[], &[object(at)]);
            asked(at + 10, &s);
            ends(at + 10);
            let text = String::from_utf8(if r.chance(3) { s.to_bytes().unwrap() } else { b }).unwrap();
            for _ in 0..40 {
                let mut t = other(r, &text);
                if r.chance(4) { t = other(r, &t); }
                if let Some(k) = opened(50, t.as_bytes()) { asked(50, &k); ends(50); }
            }
        }
    }
}
