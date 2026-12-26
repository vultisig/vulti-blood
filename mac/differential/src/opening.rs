//! Opening a vault: `Vault`, `create_vault_unlocked`, `restore_unlock`, and what an
//! open session does for co-signers. All vaults are made here, with the case program's random bytes.
//!
//! What two `UnlockedVault`s hold cannot be compared: it does not leave them. That
//! both hold the same keys shows in the tag and the pieces they make.

use crate::common::*;
use crate::emergency::{body, hide, find, open, picture_of, seal, text as code_text};
use crate::entries::entry;
use crate::key::{asked, opened};
use crate::sessions::{blob, edited, failed, finalize, get, list, made, other, set, text, with, without};
use std::sync::Arc;
use vulti_ffi::*;

fn fresh() { GIVEN.lock().unwrap().1.clear(); }
fn many(at: &[u8]) -> Answer { Some(at.iter().fold(F::default().u8(0), |f, a| f.u64(object(*a))).0) }

/// `create_vault_unlocked` of the share in place `from`, into `to` and `to + 1`.
fn create(from: u8, k: &KeyShare, to: u8) -> Option<NewVault> {
    fresh();
    let got = create_vault_unlocked(k);
    case("create_vault_unlocked", &[], &[object(from)], match &got { Ok(_) => many(&[to, to + 1]), Err(e) => failed(e) });
    got.ok()
}

/// What a vault says of itself.
fn vault_says(at: u8, v: &Vault) {
    case("vault_to_bytes", &[], &[object(at)], blob(&v.to_bytes()));
    case("vault_unlock_challenge", &[], &[object(at)], blob(&v.unlock_challenge()));
}

fn vault_of(at: u8, b: &[u8]) -> Option<Arc<Vault>> {
    let v = Vault::from_bytes(b.to_vec());
    case("vault_from_bytes", &[b], &[], made(&v, at));
    let v = v.ok()?;
    vault_says(at, &v);
    Some(v)
}

fn seal_entry(at: u8, v: &Vault, e: Entry) {
    fresh();
    let got = v.seal_entry(e.clone());
    case("vault_seal_entry", &[&F::default().entry(&e).0], &[object(at)], blob(&got));
}

/// The tag, whether each of `proofs` is one, and the pieces of `entries`.
fn session_says(r: &mut Rng, at: u8, u: &UnlockedVault, few: bool) -> Vec<u8> {
    let request: Vec<u8> = (0..r.below(80)).map(|_| r.next() as u8).collect();
    let tag = u.cosign_proof(request.clone());
    case("unlocked_vault_cosign_proof", &[&request], &[object(at)], Some(F::default().b(&tag).0));
    let mut asks = vec![(request.clone(), tag.clone()), (request.clone(), vec![]), (request.clone(), tag[..31].to_vec()), (request.clone(), [&tag[..], &[0]].concat())];
    let mut wrong = tag.clone(); wrong[r.below(32) as usize] ^= 1 << r.below(8);
    asks.extend([(request.clone(), wrong), ([&request[..], &[0]].concat(), tag.clone())]);
    for (q, p) in asks { let ok = u.cosign_proof_ok(q.clone(), p.clone()); case("unlocked_vault_cosign_proof_ok", &[&q, &p], &[object(at)], Some(vec![ok as u8])); }
    for id in if few { vec![6 + r.below(10) as u8] } else { vec![0, 1, 5, 6, 9, 15, 16, 255] } {
        let all: Vec<Entry> = (0..r.below(6)).map(|_| { let mut e = entry(r); if r.chance(2) { e.totp = Some(crate::slice::totp(r)); } e }).collect();
        let got = u.cosigner_pieces(all.clone(), id);
        let answer = match &got { Ok(list) => Some(list.iter().fold(F::default().u8(0).u32(list.len() as u32), |f, p| f.s(&p.entry_id).totp(&p.piece)).0), Err(e) => failed(e) };
        case("unlocked_vault_cosigner_pieces", &[&F::default().entries(&all).0], &[object(at), id as u64], answer);
    }
    tag
}

/// Opened by both. The session is compared, and ended.
fn unlock(r: &mut Rng, at: u8, v: &Vault, public: &[u8], partials: &[Vec<u8>]) -> bool {
    let got = v.unlock(public.to_vec(), partials.to_vec());
    case("vault_unlock", &[public, &list(partials)], &[object(at)], made(&got, 90));
    let Ok(u) = got else { return false };
    session_says(r, 90, &u, true);
    ends(90);
    closed("unlocked_vault_cosign_proof", &[b"x"], &[object(90)]);
    true
}

const PARTIAL: [&str; 2] = ["v3", "k"];
const VAULT: [&str; 4] = ["entry3", "wrapped_m", "retire_ec", "retire_pq"];

/// What two devices send, wrong or written otherwise; `foreign`: of another vault or unlock.
fn spoil(r: &mut Rng, p: &mut Vec<Vec<u8>>, foreign: &[Vec<u8>]) {
    let (i, f) = (r.below(p.len() as u64) as usize, r.pick_of(foreign).clone());
    let t = text(&p[i]);
    match r.below(16) {
        0 => { p.remove(i); }
        1 => { let again = p[i].clone(); p.push(again); }
        2 => p[i] = f,
        3 => p.push(f),
        4 => { let k = get(&text(&f), "k", 0).to_string(); p[i] = with(&t, "k", 0, &k).into_bytes(); }
        5 => { let v = get(&text(&f), "v3", 0).to_string(); p[i] = with(&t, "v3", 0, &v).into_bytes(); }
        6 => p[i] = with(&t, "id", 0, r.pick(&["0", "1", "2", "4", "5", "6", "9", "255", "256"])).into_bytes(),
        7 => p[i] = with(&t, "epoch", 0, r.pick(&["0", "1", "4294967295", "4294967296", "-1"])).into_bytes(),
        8 => { let name = r.pick(&["point", "a1", "a2", "s"]); let v = get(&text(&f), name, 0).to_string(); p[i] = with(&t, name, 0, &v).into_bytes(); }
        9 => p[i] = with(&t, "k", 0, &format!("\"{}\"", "0".repeat(64))).into_bytes(),
        10 => p.reverse(),
        // No point, the identity, and x past the prime.
        11 => p[i] = with(&t, "point", 0, r.pick(&["\"00\"", "\"\"", "null", "\"02FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF\""])).into_bytes(),
        _ => p[i] = other(r, &p[i].clone(), &PARTIAL),
    }
}

/// `restore_unlock` into places 80 to 83, compared and ended.
fn restore(r: &mut Rng, head: &[u8], a: (u8, &EmergencyKey), b: (u8, &EmergencyKey)) -> bool {
    fresh();
    let got = restore_unlock(head.to_vec(), a.1, b.1);
    case("restore_unlock", &[head], &[object(a.0), object(b.0)], match &got { Ok(_) => many(&[80, 81, 82, 83]), Err(e) => failed(e) });
    let Ok(p) = got else { return false };
    asked(80, &p.key); asked(81, &p.spare);
    vault_says(82, &p.vault);
    session_says(r, 83, &p.unlocked, true);
    for at in 80..84 { ends(at); }
    true
}

pub fn cases(r: &mut Rng, scale: u64) {
    // Objects that are not there, or of another kind.
    let s = set(2, b"x", 0);
    let k = finalize(0, &s.sessions[0], &s.dealings, &s.parts[0], 10).unwrap();
    create(10, &k, 30).unwrap();
    let e = F::default().entry(&entry(r)).0;
    for bad in [object(200), 0, r.next(), object(10), object(0)] {
        for of in ["vault_to_bytes", "vault_unlock_challenge"] { closed(of, &[], &[bad]); closed(of, &[], &[object(31)]); }
        closed("vault_seal_entry", &[&e], &[bad]);
        closed("vault_unlock", &[&k.public_shares().unwrap(), &list(&[])], &[bad]);
        closed("unlocked_vault_cosign_proof", &[b"x"], &[bad]);
        closed("unlocked_vault_cosign_proof", &[b"x"], &[object(30)]);
        closed("unlocked_vault_cosign_proof_ok", &[b"x", b"y"], &[bad]);
        closed("unlocked_vault_cosigner_pieces", &[&F::default().entries(&[]).0], &[bad, 6]);
        if bad != object(10) { closed("create_vault_unlocked", &[], &[bad]); }
    }
    for bad in [&b""[..], b"\x01", &e[..e.len() - 1]] { case("vault_seal_entry", &[bad], &[object(30)], None); }
    for bad in [&b""[..], &[1, 0, 0, 0], &[255; 9]] {
        case("vault_unlock", &[b"{}", bad], &[object(30)], None);
        case("unlocked_vault_cosigner_pieces", &[bad], &[object(31), 6], None);
    }
    case("unlocked_vault_cosigner_pieces", &[&F::default().entries(&[]).0], &[object(31), 256], None);
    for at in [0, 1, 2, 10, 30, 31] { ends(at); }

    // A picture that carries a key: made once, as it takes a while.
    let small = emergency_gallery_picture(1, 256, 256);
    let picture = picture_of(70, &r.next().to_le_bytes().repeat(2)).unwrap();
    let m = hide(70, &picture, &small, 256, 256).unwrap();
    let hidden = find(71, &m.rgba, m.width, m.height).unwrap();
    let mut last: Option<(Arc<Vault>, Vec<Vec<u8>>, Vec<u8>, Vec<u8>)> = None;

    for n in 0..24 * scale {
        let kind = n as usize % 3;
        let s = set(kind, b"a vault", 0);
        // The library's shares are its own setup's: device 1's knows the k it dealt.
        let k: Vec<_> = (0..3).map(|i| finalize(i as u8, &s.sessions[i], &s.dealings, &s.parts[i], 10 + i as u8).unwrap()).collect();
        for at in 0..3 { ends(at); }
        for i in 1..3 { assert!(create(10 + i as u8, &k[i], 40).is_none()); }
        let v = create(10, &k[0], 30).unwrap();
        vault_says(30, &v.vault);
        session_says(r, 31, &v.unlocked, false);
        // It is kept by what is made of the share, and not by its blob.
        let again = opened(13, &k[0].to_bytes().unwrap()).unwrap();
        assert!(create(13, &again, 40).is_none());
        ends(13);
        let sealed = k[0].with_sealed_key(vec![4; 9]);
        case("key_share_with_sealed_key", &[&[4; 9]], &[object(10)], makes(13));
        let helped = share_with_cosigner(&k[0], 6).unwrap();
        case("share_with_cosigner", &[], &[object(10), 6], makes(14));
        for (at, k) in [(13, &sealed), (14, &helped)] { let v = create(at, k, 40).unwrap(); vault_says(40, &v.vault); session_says(r, 41, &v.unlocked, true); for a in [at, 40, 41] { ends(a); } }

        for _ in 0..12 { seal_entry(30, &v.vault, entry(r)); }
        let mut big = entry(r); big.notes = "\"\\\n\u{1}é".repeat(1 + r.below(900) as usize); seal_entry(30, &v.vault, big);

        // Opened by any two.
        let (blob_v, public) = (v.vault.to_bytes().unwrap(), k[0].public_shares().unwrap());
        let copy = vault_of(32, &blob_v).unwrap();
        let ask = v.vault.unlock_challenge().unwrap();
        fresh();
        let parts: Vec<Vec<u8>> = (0..3).map(|i| {
            let p = k[i].partial_unlock(ask.clone());
            case("key_share_partial_unlock", &[&ask], &[object(10 + i as u8)], blob(&p));
            p.unwrap()
        }).collect();
        for (a, b) in [(0, 1), (0, 2), (1, 2), (2, 0)] { assert!(unlock(r, if a == 0 { 30 } else { 32 }, &copy, &public, &[parts[a].clone(), parts[b].clone()])); }
        unlock(r, 30, &v.vault, &public, &parts);
        unlock(r, 30, &v.vault, &public, &[]);
        unlock(r, 30, &v.vault, &public, &[parts[0].clone()]);
        assert!(!unlock(r, 30, &v.vault, &public, &[parts[0].clone(), parts[0].clone()]));
        let foreign: Vec<Vec<u8>> = match &last { Some((_, p, _, _)) => p.clone(), None => parts.clone() };
        for _ in 0..40 {
            let mut p = vec![parts[0].clone(), parts[1 + r.below(2) as usize].clone()];
            spoil(r, &mut p, &foreign);
            if r.chance(4) && !p.is_empty() { spoil(r, &mut p, &foreign); }
            unlock(r, 30, &v.vault, &public, &p);
        }
        // Public shares written otherwise, or another vault's; and another vault.
        for _ in 0..12 {
            let q = match r.below(4) { 0 => without(&text(&public), "sign").into_bytes(), 1 => with(&text(&public), r.pick(&["threshold", "epoch"]), 0, r.pick(&["0", "1", "3", "255"])).into_bytes(), _ => other(r, &public, &["v3", "sign"]) };
            unlock(r, 30, &v.vault, &q, &parts);
        }
        if let Some((w, p, q, _)) = &last {
            case("vault_from_bytes", &[&w.to_bytes().unwrap()], &[], makes(33));
            assert!(!unlock(r, 33, w, &public, &parts[..2]) && !unlock(r, 30, &v.vault, q, p) && unlock(r, 33, w, q, p));
            ends(33);
        }
        // The vault's public part damaged.
        for _ in 0..30 {
            let mut b = other(r, &blob_v, &VAULT);
            let name = *r.pick_of(&VAULT);
            match r.below(6) {
                0 => b = with(&text(&blob_v), name, 0, &get(&text(&blob_v), name, 0).to_lowercase()).into_bytes(),
                1 => if let Some((w, ..)) = &last { let w = text(&w.to_bytes().unwrap()); b = with(&text(&blob_v), name, 0, get(&w, name, 0)).into_bytes(); },
                2 => { let mut x = get(&text(&blob_v), name, 0).to_string().into_bytes(); let at = 1 + r.below(x.len() as u64 - 2) as usize; x[at] = b"0123456789ABCDEFabcdefg"[r.below(23) as usize]; b = with(&text(&blob_v), name, 0, std::str::from_utf8(&x).unwrap()).into_bytes(); }
                _ => {}
            }
            if let Some(d) = vault_of(34, &b) {
                seal_entry(34, &d, entry(r));
                unlock(r, 34, &d, &public, &parts[..2]);
                ends(34);
            }
        }
        // A share edited: what it gives may be refused.
        for _ in 0..6 {
            let i = r.below(3) as usize;
            let b = edited(r, &k[i]);
            let Some(e) = opened(15, &b) else { continue };
            create(15, &e, 40).map(|_| { ends(40); ends(41); });
            fresh();
            let p = e.partial_unlock(ask.clone());
            case("key_share_partial_unlock", &[&ask], &[object(15)], blob(&p));
            if let Ok(p) = p { unlock(r, 30, &v.vault, &public, &[p, parts[1].clone()]); }
            ends(15);
        }

        // A one-device vault from its backup, its code and its key.
        let head = v.unlocked.backup_header(&v.vault, &k[0], &VaultLog::new(), vec![], n % 2 == 0, 1_790_000_000).unwrap();
        fresh();
        if kind == 2 {
            let (four, five) = (&k[1], &k[2]);
            let with_spare = seal(70, &picture, 12, five).unwrap();
            let short = |r: &mut Rng, version: u8, b: &[u8]| code_text(r, version, 10, b, "a passphrase");
            let (t4, t5) = (short(r, 5, &body(four)), short(r, 5, &body(five)));
            let t6 = short(r, 6, &[&body(four)[..], &with_spare].concat());
            let t7 = short(r, 6, &[&body(four)[..], &vec![4; 145]].concat());
            let mut late = body(five); late[3] ^= 1;
            let t8 = short(r, 5, &late);
            let mut odd = body(five); odd[60] ^= 1;
            let t9 = short(r, 5, &odd);
            let c: Vec<(u8, Arc<EmergencyKey>)> = [t4, t5, t6, t7, t8, t9].iter().enumerate().map(|(i, t)| (50 + i as u8, open(50 + i as u8, t, "a passphrase").unwrap())).collect();
            let o = |i: usize| (c[i].0, &*c[i].1);
            let h = (71u8, &*hidden);
            assert!(restore(r, &head, o(0), o(1)) && restore(r, &head, o(1), o(0)) && restore(r, &head, o(2), h) && restore(r, &head, h, o(2)));
            for a in 0..6 { for b in 0..6 { restore(r, &head, o(a), o(b)); } restore(r, &head, o(a), h); restore(r, &head, h, o(a)); }
            assert!(!restore(r, &head, h, h));
            if let Some((_, _, _, other_head)) = &last { assert!(!restore(r, other_head, o(0), o(1))); }
            for _ in 0..30 {
                let mut x = head.clone();
                match r.below(6) {
                    0 => x.truncate(r.below(x.len() as u64 + 1) as usize),
                    1 => { let at = r.below(24) as usize; x[at] ^= 1 << r.below(8); }
                    2 => x.extend([0; 3]),
                    3 => { let at = 24 + r.below(400) as usize; x[at] = b"0123456789ABCDEF\"{}:,"[r.below(21) as usize]; }
                    _ => { let at = r.below(x.len() as u64) as usize; x[at] ^= 1 << r.below(8); }
                }
                restore(r, &x, o(0), o(1));
            }
            closed("restore_unlock", &[&head], &[object(50), object(200)]);
            closed("restore_unlock", &[&head], &[object(200), object(50)]);
            closed("restore_unlock", &[&head], &[object(10), object(50)]);
            for (at, _) in &c { ends(*at); }
        }
        for at in [10, 11, 12, 30, 31, 32] { ends(at); }
        closed("vault_to_bytes", &[], &[object(30)]);
        closed("unlocked_vault_cosign_proof", &[b"x"], &[object(31)]);
        last = Some((copy, parts[..2].to_vec(), public, head));
    }
    ends(70); ends(71);
}
