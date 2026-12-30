//! blood/keys against the Rust crates, and against crypto-seam itself, on
//! random cases. Every case comes from (VK_SEED, its number) alone, so a
//! failure replays:
//!     VK_SEED=<seed> VK_FIRST=<case> VK_CASES=1 cargo test --offline --release --test differential <test>
//!
//! Random bytes are the stream of a seed on every side (Blood's test mode,
//! harness/keys/src/lib.rs's copy of crypto-seam's `Stream`, and crypto-seam's
//! own vc_test_seed), so the nonces a seal draws and the keys a call makes
//! are compared too, not only what follows from them.
//!
//! "seam" below is crypto-seam's built library. When it is not there those
//! comparisons are skipped, with a line that says so.

use vk_keys::seam::Seam;
use vk_keys::{blood, env, rust, Rng, Tally, DECRYPT, MALFORMED, WRONG_KIND};

const EDGES: [u64; 30] = [
    0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 191, 192, 193, 255, 256, 257, 511, 512, 513,
    1023, 1024, 1025, 4095, 4096, 4097, 5000,
];

fn span() -> (u64, u64, u64) {
    (env("VK_SEED", 0x564b_2d4b_6579_7331), env("VK_FIRST", 0), env("VK_CASES", 200_000))
}

/// The stream of `seed` from byte `at`, on the seam's side: seed it, then
/// read `at` bytes away.
fn seam_stream(s: &Seam, seed: &[u8], at: u64) {
    s.seed(seed);
    let mut skip = vec![0u8; at as usize];
    assert_eq!(s.random(&mut skip), at as i64);
}

#[test]
fn seal_open() {
    let (seed, first, cases) = span();
    let seam = Seam::load();
    let mut t = Tally::new("seal_open", seed);
    let (mut sealed_b, mut sealed_r, mut sealed_s) = (vec![0u8; 5040], vec![0u8; 5040], vec![0u8; 5040]);
    let (mut room, mut room2) = (vec![0u8; 5000], vec![0u8; 5000]);
    let (mut bytes, mut seals, mut opens, mut refusals, mut new_keys, mut seam_cmp) = (0u64, 0u64, 0u64, 0u64, 0u64, 0u64);
    let (mut flips_nonce, mut flips_body, mut flips_tag, mut flips_key, mut flips_aad) = (0u64, 0u64, 0u64, 0u64, 0u64);
    let (mut empty_plain, mut short_seed, mut offset) = (0u64, 0u64, 0u64);

    for i in first..first + cases {
        let mut rng = Rng::for_case(seed, i);
        let key_hex = rng.key_hex();
        let key = rust::key_of(&key_hex);
        // The stream: a seed of 1 to 48 bytes (shorter than a nonce half the
        // time, so the nonce is partly or wholly SHA-256's), read from an
        // offset half the time.
        let stream_seed = rng.some(1, 48);
        let at = if rng.upto(1) == 0 { 0 } else { rng.upto(70) };
        short_seed += (stream_seed.len() < 24) as u64;
        offset += (at != 0) as u64;
        let aad_len = if rng.upto(15) == 0 { [0, 1, 16, 300][rng.upto(3) as usize] } else { rng.upto(300) } as usize;
        let n = if rng.upto(7) == 0 { EDGES[rng.upto(29) as usize] } else { rng.upto(5000) } as usize;
        let aad = rng.bytes(aad_len);
        let plain = rng.bytes(n);
        bytes += n as u64;
        empty_plain += (n == 0) as u64;

        // seal: Blood's bytes, nonce and all, are Rust's.
        sealed_b.fill(0xa5);
        let rb = blood::t_seal(&stream_seed, at, &key_hex, &aad, &plain, &mut sealed_b[..n + 40]);
        let nr = rust::seal(&key, &mut rust::Stream::from(&stream_seed, at), &aad, &plain, &mut sealed_r);
        t.code(i, "seal: blood's count", rb, nr as i64);
        t.same(i, "seal: blood and rust", &sealed_b[..n + 40], &sealed_r[..nr]);
        seals += 1;
        if let Some(s) = &seam {
            seam_stream(s, &stream_seed, at);
            let rs = s.seal(&key_hex, &aad, &plain, &mut sealed_s[..n + 40]);
            t.code(i, "seal: seam's count", rs, rb);
            t.same(i, "seal: blood and seam", &sealed_b[..n + 40], &sealed_s[..n + 40]);
            seam_cmp += 1;
        }

        // open: Blood opens what Rust sealed, and Rust what Blood sealed.
        room.fill(0xa5);
        let ro = blood::open(&key_hex, &aad, &sealed_r[..nr], &mut room[..n]);
        t.code(i, "open: blood's count", ro, n as i64);
        t.same(i, "open: blood's plaintext", &room[..n], &plain);
        room2.fill(0xa5);
        t.code(i, "open: rust opens blood's", rust::open(&key, &aad, &sealed_b[..n + 40], &mut room2[..n]), n as i64);
        t.same(i, "open: rust's plaintext of blood's", &room2[..n], &plain);
        opens += 1;

        // refuse: one bit wrong, somewhere.
        let (mut key2, mut aad2) = (key_hex.clone(), aad.clone());
        let which = rng.upto(3);
        if which == 0 && rng.upto(1) == 0 {
            // A key that differs in one bit: one hex digit, changed to another digit.
            let at = rng.upto(63) as usize;
            let v = (key2[at] as char).to_digit(16).unwrap() ^ (1 << rng.upto(3));
            key2[at] = char::from_digit(v, 16).unwrap() as u8;
            flips_key += 1;
        } else if which == 0 && !aad2.is_empty() {
            let at = rng.upto(aad2.len() as u64 - 1) as usize;
            aad2[at] ^= 1 << rng.upto(7);
            flips_aad += 1;
        } else {
            let bit = rng.upto(8 * (n as u64 + 40) - 1) as usize;
            sealed_r[bit / 8] ^= 1 << (bit % 8);
            match bit / 8 {
                b if b < 24 => flips_nonce += 1,
                b if b < 24 + n => flips_body += 1,
                _ => flips_tag += 1,
            }
        }
        room.fill(0xa5);
        let ro = blood::open(&key2, &aad2, &sealed_r[..nr], &mut room[..n]);
        t.code(i, "refuse: blood", ro, DECRYPT);
        if room[..n].iter().any(|b| *b != 0) {
            t.note(i, "refuse: blood", "left something in the room".into());
        }
        room2.fill(0xa5);
        t.code(i, "refuse: rust", rust::open(&rust::key_of(&key2), &aad2, &sealed_r[..nr], &mut room2[..n]), DECRYPT);
        if let Some(s) = &seam {
            room2.fill(0xa5);
            t.code(i, "refuse: seam", s.open(&key2, &aad2, &sealed_r[..nr], &mut room2[..n]), ro);
        }
        refusals += 1;

        // Every 8th case: a NEW key and a seal under it from one stream.
        if i % 8 == 0 {
            let mut kb = [0u8; 64];
            sealed_b.fill(0xa5);
            let rb = blood::t_new_key_seal(&stream_seed, &aad, &plain, &mut kb, &mut sealed_b[..n + 40]);
            let mut st = rust::Stream::new(&stream_seed);
            let kr = rust::file_key_hex(&mut st);
            let nr = rust::seal(&rust::key_of(&kr), &mut st, &aad, &plain, &mut sealed_r);
            t.code(i, "new key: blood's count", rb, nr as i64);
            t.same(i, "new key: the key", &kb, &kr);
            t.same(i, "new key: the sealed bytes", &sealed_b[..n + 40], &sealed_r[..nr]);
            if let Some(s) = &seam {
                let mut ks = [0u8; 64];
                s.seed(&stream_seed);
                t.code(i, "new key: seam's key", s.file_key_hex(&mut ks), 64);
                t.same(i, "new key: blood's key and seam's", &kb, &ks);
                t.code(i, "new key: seam's seal", s.seal(&ks, &aad, &plain, &mut sealed_s[..n + 40]), rb);
                t.same(i, "new key: blood's sealed bytes and seam's", &sealed_b[..n + 40], &sealed_s[..n + 40]);
            }
            new_keys += 1;
        }
    }
    if let Some(s) = &seam {
        s.seed(&[]);
    }
    println!(
        "seal_open: seed {seed:#x}, cases {first}..{}: seal {seals}, open {opens}, refuse {refusals} \
         (bit in nonce {flips_nonce}, ciphertext {flips_body}, tag {flips_tag}, key {flips_key}, aad {flips_aad}), \
         new key + seal {new_keys}; also against crypto-seam: {seam_cmp}; {bytes} plaintext bytes, \
         {empty_plain} empty, seed shorter than a nonce {short_seed}, stream read from an offset {offset}; \
         mismatches {}",
        first + cases,
        t.mismatches
    );
    t.finish();
}

#[test]
fn hmac_hkdf() {
    let (seed, first, cases) = span();
    let seam = Seam::load();
    let mut t = Tally::new("hmac_hkdf", seed);
    let (mut hmacs, mut verifies, mut bad_tags, mut tags, mut derived, mut opened, mut refused_hex, mut seam_cmp) =
        (0u64, 0u64, 0u64, 0u64, 0u64, 0u64, 0u64, 0u64);
    let mut odd_shared = 0u64;
    let mut sealed = vec![0u8; 700];
    let mut room = vec![0u8; 660];

    for i in first..first + cases {
        let mut rng = Rng::for_case(seed ^ 0x1111, i);
        let key_hex = rng.key_hex();
        let key = rust::key_of(&key_hex);
        let data_len = if rng.upto(7) == 0 { [0, 1, 55, 56, 63, 64, 65, 119, 120, 128][rng.upto(9) as usize] } else { rng.upto(600) };
        let data = rng.bytes(data_len as usize);

        // HMAC: the tag, and that it verifies.
        let want = rust::hmac(&key, &data);
        let mut tag = [0xa5u8; 32];
        t.code(i, "hmac: blood's count", blood::hmac(&key_hex, &data, &mut tag), 32);
        t.same(i, "hmac: blood and rust", &tag, &want);
        t.code(i, "verify: blood, the right tag", blood::hmac_verify(&key_hex, &data, &want), 0);
        hmacs += 1;
        verifies += 1;
        // A tag that is wrong: a bit, or its length.
        let mut wrong = want.to_vec();
        match rng.upto(5) {
            0 => wrong.truncate(rng.upto(31) as usize),
            1 => wrong.extend(rng.some(1, 32)),
            _ => {
                let bit = rng.upto(255) as usize;
                wrong[bit / 8] ^= 1 << (bit % 8);
            }
        }
        let rv = if rust::hmac_verify(&key, &data, &wrong) { 0 } else { DECRYPT };
        let bv = blood::hmac_verify(&key_hex, &data, &wrong);
        t.code(i, "verify: blood, a wrong tag", bv, rv);
        t.code(i, "verify: a wrong tag is refused", bv, DECRYPT);
        bad_tags += 1;

        // HKDF: the tag, and the key by what it does.
        let shared_len = if rng.upto(7) == 0 { rng.upto(80) } else { 32 } as usize;
        odd_shared += (shared_len != 32) as u64;
        let shared = rng.bytes(shared_len);
        let info = rng.some(0, 120);
        let okm = rust::hkdf32(&shared, &info);
        let mut out = [0xa5u8; 32];
        t.code(i, "hkdf tag: blood's count", blood::hkdf_tag(&shared, &info, &mut out), 32);
        t.same(i, "hkdf tag: blood and rust", &out, &okm);
        tags += 1;
        let want_mac = rust::hmac(&okm, &data);
        let mut mac = [0xa5u8; 32];
        t.code(i, "hkdf key: blood's count", blood::hkdf_key_hmac(&shared, &info, &data, &mut mac), 32);
        t.same(i, "hkdf key: its hmac, blood and rust", &mac, &want_mac);
        derived += 1;

        if let Some(s) = &seam {
            let mut o = [0u8; 32];
            t.code(i, "hmac: seam's count", s.hmac(&key_hex, &data, &mut o), 32);
            t.same(i, "hmac: blood and seam", &tag, &o);
            t.code(i, "verify: seam, a wrong tag", s.hmac_verify(&key_hex, &data, &wrong), bv);
            t.code(i, "hkdf tag: seam's count", s.hkdf_tag(&shared, &info, &mut o), 32);
            t.same(i, "hkdf tag: blood and seam", &out, &o);
            t.code(i, "hkdf key: seam's count", s.hkdf_key_hmac(&shared, &info, &data, &mut o), 32);
            t.same(i, "hkdf key: its hmac, blood and seam", &mac, &o);
            seam_cmp += 1;
        }

        // Every 8th: Rust seals under the derived key, Blood's derived key opens.
        if i % 8 == 0 {
            let n = data.len();
            let nonce_seed = rng.bytes(24);
            let m = rust::seal(&okm, &mut rust::Stream::new(&nonce_seed), &info, &data, &mut sealed);
            room.fill(0xa5);
            t.code(i, "hkdf key: opens rust's seal", blood::hkdf_key_open(&shared, &info, &info, &sealed[..m], &mut room[..n]), n as i64);
            t.same(i, "hkdf key: the plaintext", &room[..n], &data);
            opened += 1;
        }
        // Every 64th: a derived key is not to be had as hex.
        if i % 64 == 0 {
            let mut digits = [0xa5u8; 64];
            let b = blood::hkdf_key_hex(&shared, &info, &mut digits);
            t.code(i, "hkdf key: as hex", b, WRONG_KIND);
            if digits.iter().any(|d| *d != 0xa5) {
                t.note(i, "hkdf key: as hex", "wrote digits".into());
            }
            if let Some(s) = &seam {
                t.code(i, "hkdf key: as hex, seam", s.hkdf_key_hex(&shared, &info, &mut digits), b);
            }
            refused_hex += 1;
        }
    }
    println!(
        "hmac_hkdf: seed {seed:#x}, cases {first}..{}: hmac {hmacs}, verify of the right tag {verifies}, \
         of a wrong tag {bad_tags}, hkdf tag {tags}, hkdf key (by its hmac) {derived}, hkdf key opens rust's seal {opened}, \
         derived key refused as hex {refused_hex}; shared secrets not of 32 bytes {odd_shared}; \
         also against crypto-seam: {seam_cmp}; mismatches {}",
        first + cases,
        t.mismatches
    );
    t.finish();
}

/// One text for `Key.from_hex`, of a kind the case number picks.
fn hex_case(rng: &mut Rng) -> (Vec<u8>, &'static str) {
    let good = rng.key_hex();
    match rng.upto(11) {
        0 => (good, "lower"),
        1 => (good.to_ascii_uppercase(), "upper"),
        2 => (good.iter().map(|c| if rng.upto(1) == 0 { c.to_ascii_uppercase() } else { *c }).collect(), "mixed"),
        3 => {
            // One character replaced by any byte (which may be a digit).
            let mut t = good;
            let at = rng.upto(63) as usize;
            t[at] = rng.upto(255) as u8;
            (t, "one byte replaced")
        }
        4 => {
            // One character replaced by a neighbour of the digits' ranges.
            let mut t = good;
            let at = rng.upto(63) as usize;
            t[at] = b"/:@G`g FfAa09\0\x7f\x80\xff"[rng.upto(16) as usize];
            (t, "a neighbour of the digits")
        }
        5 => {
            let n = 2 * rng.upto(64) as usize + 1;
            (hex::encode(rng.bytes(n / 2 + 1))[..n].as_bytes().to_vec(), "odd length")
        }
        6 => {
            let n = rng.upto(65) as usize;
            (hex::encode(rng.bytes(n)).into_bytes(), "another size")
        }
        7 => (rng.bytes(64), "64 random bytes"),
        8 => {
            let n = rng.upto(130) as usize;
            (rng.bytes(n), "random bytes of any length")
        }
        9 => {
            let mut t = good;
            t.truncate(63 - rng.upto(2) as usize);
            (t, "a little short")
        }
        10 => {
            let mut t = good;
            let more = 1 + rng.upto(1) as usize;
            t.extend(hex::encode(rng.bytes(1)).as_bytes()[..more].iter());
            (t, "a little long")
        }
        _ => {
            let mut t = good;
            let at = rng.upto(63) as usize;
            t[at] = b" \t\n-_xX"[rng.upto(6) as usize];
            (t, "a separator")
        }
    }
}

#[test]
fn hex() {
    let (seed, first, cases) = span();
    let seam = Seam::load();
    let mut t = Tally::new("hex", seed);
    let (mut accepted, mut refused, mut seam_cmp) = (0u64, 0u64, 0u64);
    let mut kinds = std::collections::BTreeMap::<&str, (u64, u64)>::new();
    let mut one = |t: &mut Tally, i: u64, text: &[u8], kind: &'static str| {
        let want = rust::hex_round(text);
        let mut out = [0xa5u8; 64];
        let b = blood::hex_round(text, &mut out);
        let k = kinds.entry(kind).or_default();
        match want {
            Some(w) => {
                t.code(i, "hex: blood accepts what rust accepts", b, 64);
                t.same(i, "hex: the digits back", &out, &w);
                accepted += 1;
                k.0 += 1;
            }
            None => {
                t.code(i, "hex: blood refuses what rust refuses", b, MALFORMED);
                if out.iter().any(|d| *d != 0xa5) {
                    t.note(i, "hex: refused", "wrote digits".into());
                }
                refused += 1;
                k.1 += 1;
            }
        }
        if let Some(s) = &seam {
            let mut o = [0xa5u8; 64];
            t.code(i, "hex: seam's answer", s.hex_round(text, &mut o), b);
            t.same(i, "hex: blood's digits and seam's", &out, &o);
            seam_cmp += 1;
        }
    };
    for i in first..first + cases {
        let mut rng = Rng::for_case(seed ^ 0x2222, i);
        let (text, kind) = hex_case(&mut rng);
        one(&mut t, i, &text, kind);
    }
    // Every byte value at every place of a good key: 64 * 256 texts.
    let mut exhaustive = 0u64;
    if first == 0 {
        let good = Rng::new(seed).key_hex();
        for at in 0..64 {
            for v in 0..=255u8 {
                let mut text = good.clone();
                text[at] = v;
                one(&mut t, 1_000_000_000 + (at as u64) * 256 + v as u64, &text, "every byte at every place");
                exhaustive += 1;
            }
        }
    }
    println!(
        "hex: seed {seed:#x}, cases {first}..{} and {exhaustive} more (every byte value at every place): \
         accepted {accepted}, refused {refused}; also against crypto-seam: {seam_cmp}; mismatches {}",
        first + cases,
        t.mismatches
    );
    for (kind, (a, r)) in &kinds {
        println!("    {kind}: accepted {a}, refused {r}");
    }
    t.finish();
}

#[test]
fn stream_file_key_sha_same() {
    let (seed, first, cases) = span();
    let cases = cases / 4;
    let seam = Seam::load();
    let mut t = Tally::new("stream_file_key_sha_same", seed);
    let mut out_b = vec![0u8; 1600];
    let mut out_r = vec![0u8; 1600];
    let (mut draws, mut file_keys, mut hashes, mut sames, mut seam_cmp) = (0u64, 0u64, 0u64, 0u64, 0u64);
    for i in first..first + cases {
        let mut rng = Rng::for_case(seed ^ 0x3333, i);
        let stream_seed = rng.some(1, 71);
        let at = if rng.upto(1) == 0 { 0 } else { rng.upto(200) };
        // The stream itself: any length, so every 256-byte step and its edge.
        let n = if rng.upto(3) == 0 { [0, 1, 255, 256, 257, 511, 512, 513, 1024, 1600][rng.upto(9) as usize] } else { rng.upto(1600) } as usize;
        out_b.fill(0xa5);
        t.code(i, "stream: blood's count", blood::t_random(&stream_seed, at, &mut out_b[..n]), n as i64);
        rust::Stream::from(&stream_seed, at).fill(&mut out_r[..n]);
        t.same(i, "stream: blood and rust", &out_b[..n], &out_r[..n]);
        draws += 1;
        // A new file key from it.
        let mut kb = [0xa5u8; 64];
        t.code(i, "file key: blood's count", blood::t_file_key_hex(&stream_seed, at, &mut kb), 64);
        let kr = rust::file_key_hex(&mut rust::Stream::from(&stream_seed, at));
        t.same(i, "file key: blood and rust", &kb, &kr);
        file_keys += 1;
        if let Some(s) = &seam {
            let mut o = vec![0u8; n];
            seam_stream(s, &stream_seed, at);
            assert_eq!(s.random(&mut o), n as i64);
            t.same(i, "stream: blood and seam", &out_b[..n], &o);
            let mut ks = [0u8; 64];
            seam_stream(s, &stream_seed, at);
            t.code(i, "file key: seam's count", s.file_key_hex(&mut ks), 64);
            t.same(i, "file key: blood and seam", &kb, &ks);
            seam_cmp += 1;
        }
        // SHA-256, whole or in two parts.
        let data_len = if rng.upto(7) == 0 { EDGES[rng.upto(29) as usize] } else { rng.upto(2000) } as usize;
        let data = rng.bytes(data_len);
        let cut = if rng.upto(1) == 0 { u64::MAX } else { rng.upto(data.len() as u64) };
        let mut h = [0xa5u8; 32];
        t.code(i, "sha256: blood's count", blood::sha256(&data, cut, &mut h), 32);
        t.same(i, "sha256: blood and rust", &h, &rust::sha256(&data));
        hashes += 1;
        // Two keys compared: the same, or one bit apart.
        let a = rng.key_hex();
        let mut b = a.clone();
        let equal = rng.upto(1) == 0;
        if !equal {
            let at = rng.upto(63) as usize;
            let v = (b[at] as char).to_digit(16).unwrap() ^ (1 << rng.upto(3));
            b[at] = char::from_digit(v, 16).unwrap() as u8;
        } else if rng.upto(1) == 0 {
            b.make_ascii_uppercase();
        }
        t.code(i, "same: blood", blood::same(&a, &b), equal as i64);
        sames += 1;
    }
    if let Some(s) = &seam {
        s.seed(&[]);
    }
    println!(
        "stream_file_key_sha_same: seed {seed:#x}, cases {first}..{}: stream draws {draws}, new file keys {file_keys}, \
         sha-256 {hashes}, keys compared {sames}; stream and file key also against crypto-seam: {seam_cmp}; mismatches {}",
        first + cases,
        t.mismatches
    );
    t.finish();
}
