//! The Blood port of pq_identity.rs against the Rust module itself, byte for
//! byte and error for error.
//!
//! Counts are the report's minimums times VQ_SCALE percent (default 100).
//! Each test draws from a fixed seed and each case from its own generator,
//! so a failure names a case that replays. A mismatch is recorded (case and
//! field, never the bytes) and the test goes on to the end, then fails with
//! the count and the first few.

use vq_pqid::{
    blood, count, rust, Rng, Tally, BAD_RETIREMENT, DEVICE_KEY, DIFFERENT, HANDSHAKE_FAILED, ID_CONTEXT,
    LENGTH, MALFORMED, OK, PUBLIC_LEN, RETIRE_CONTEXT, SIG_LEN,
};

const HINT_AT: usize = 48 + 5 * 640;

fn zero(b: &[u8]) -> bool {
    b.iter().all(|&x| x == 0)
}

/// 20,000 random seeds: `public()` gives the same key on both sides. With
/// it, on every case: `generate` from the same random bytes holds the same
/// seed (and leaves the bytes zero); on some: a clone outlives its original,
/// the debug text and equality agree.
#[test]
fn public_keys_from_random_seeds_are_identical() {
    let n = count(20_000);
    let mut t = Tally::default();
    let mut prev = vec![0u8; PUBLIC_LEN];
    for i in 0..n {
        let mut rng = Rng::for_case(0x7071_6964_0000_0001, i as u64);
        let random = match i {
            0 => [0u8; 32],
            1 => [0xff; 32],
            _ => rng.arr32(),
        };
        let (mut bs, mut rs) = ([0u8; 32], [0u8; 32]);
        let mut left = random;
        t.is(i, "generate code", blood::generate(&mut left, &mut bs) == OK);
        t.is(i, "generate draws 32", rust::generate(&random, &mut rs) == 32);
        t.same(i, "generate seed", &bs, &rs);
        t.same(i, "generate seed is the random bytes", &bs, &random);
        t.is(i, "generate wipes its input", zero(&left));

        let (mut bp, mut rp) = (vec![0u8; PUBLIC_LEN], vec![0u8; PUBLIC_LEN]);
        t.is(i, "public code", blood::public(&bs, &mut bp) == OK && rust::public(&rs, &mut rp) == OK);
        t.same(i, "public key", &bp, &rp);

        if i % 16 == 0 {
            let (mut bc, mut rc) = ([0u8; 32], [0u8; 32]);
            t.is(i, "copy code", blood::copy(&bs, &mut bc) == OK && rust::copy(&rs, &mut rc) == OK);
            t.same(i, "copy seed", &bc, &rc);
            let mut text = [0u8; 26];
            t.is(i, "show code", blood::show(&bp, &mut text) == OK);
            t.is(i, "show text", rust::show(&rp).is_ok_and(|s| s.as_bytes() == text));
            t.is(i, "same", blood::same(&bp, &rp) == OK && rust::same(&bp, &rp) == OK);
            t.is(i, "different", blood::same(&bp, &prev) == DIFFERENT && rust::same(&bp, &prev) == DIFFERENT);
            let mut one = bp.clone();
            one[rng.upto(PUBLIC_LEN as u64 - 1) as usize] ^= 1 << rng.upto(7);
            t.is(i, "one bit differs", blood::same(&bp, &one) == DIFFERENT && rust::same(&bp, &one) == DIFFERENT);
        }
        prev = bp;
    }
    t.finish("public keys", n);
}

/// One signing case on both sides: identical bytes, the randomness drawn
/// and wiped, then each side verifies the other's signature, and refuses it
/// under the other context.
fn sign_case(t: &mut Tally, i: usize, rng: &mut Rng, ctx: Option<&[u8]>) {
    let seed = rng.arr32();
    let rnd = if i % 8 == 3 { [0u8; 32] } else { rng.arr32() };
    let msg = rng.msg();
    let (mut bsig, mut rsig) = (vec![0u8; SIG_LEN], vec![0u8; SIG_LEN]);
    let mut left = rnd;
    let b = match ctx {
        None => blood::sign(&seed, &msg, &mut left, &mut bsig),
        Some(c) => blood::sign_in(&seed, c, &msg, &mut left, &mut bsig),
    };
    let (r, _, taken) = rust::sign_full(&seed, ctx, &msg, &rnd, &mut rsig);
    t.is(i, "sign code", b == OK && r == OK);
    t.is(i, "rust draws 32", taken == 32);
    t.is(i, "blood wipes the randomness", zero(&left));
    t.same(i, "signature", &bsig, &rsig);

    let mut pk = vec![0u8; PUBLIC_LEN];
    t.is(i, "public", rust::public(&seed, &mut pk) == OK);
    let c = ctx.unwrap_or(ID_CONTEXT);
    let other = if c == ID_CONTEXT { RETIRE_CONTEXT } else { ID_CONTEXT };
    // Both ways: Blood's verifier on Rust's signature, Rust's on Blood's.
    t.is(i, "blood verify_in(rust sig)", blood::verify_in(&pk, c, &msg, &rsig) == OK);
    t.is(i, "rust verify_in(blood sig)", rust::verify_in(&pk, c, &msg, &bsig) == OK);
    let want = if c == ID_CONTEXT { OK } else { HANDSHAKE_FAILED };
    t.is(i, "blood verify(rust sig)", blood::verify(&pk, &msg, &rsig) == want);
    t.is(i, "rust verify(blood sig)", rust::verify(&pk, &msg, &bsig) == want);
    if c != other {
        t.is(i, "blood other context", blood::verify_in(&pk, other, &msg, &rsig) == BAD_RETIREMENT);
        t.is(i, "rust other context", rust::verify_in(&pk, other, &msg, &bsig) == BAD_RETIREMENT);
    }
}

/// 20,000 signatures under `vulti/id/v3` through `sign`.
#[test]
fn identity_signatures_are_identical_and_cross_verify() {
    let n = count(20_000);
    let mut t = Tally::default();
    for i in 0..n {
        let mut rng = Rng::for_case(0x7071_6964_0000_0002, i as u64);
        sign_case(&mut t, i, &mut rng, None);
    }
    t.finish("sign (vulti/id/v3)", n);
}

/// 20,000 signatures under `vulti/retire/v3` through `sign_in`.
#[test]
fn retirement_signatures_are_identical_and_cross_verify() {
    let n = count(20_000);
    let mut t = Tally::default();
    for i in 0..n {
        let mut rng = Rng::for_case(0x7071_6964_0000_0003, i as u64);
        sign_case(&mut t, i, &mut rng, Some(RETIRE_CONTEXT));
    }
    t.finish("sign_in (vulti/retire/v3)", n);
}

/// `sign_in` under any context: 0..255 bytes sign identically, longer ones
/// are a DeviceKey error with the same text on both sides, and the
/// randomness is drawn (Rust) and wiped (Blood) all the same.
#[test]
fn any_context_signs_identically_or_fails_the_same_way() {
    let n = count(5_000);
    let mut t = Tally::default();
    let text = blood::error_text();
    for i in 0..n {
        let mut rng = Rng::for_case(0x7071_6964_0000_0004, i as u64);
        let long = i % 5 == 4;
        let cl = match i {
            0 => 0,
            1 => 255,
            2 => 254,
            4 => 256,
            _ if long => 256 + rng.upto(600) as usize,
            _ => rng.upto(255) as usize,
        };
        let ctx = rng.bytes(cl);
        if !long {
            sign_case(&mut t, i, &mut rng, Some(&ctx));
            continue;
        }
        let (seed, rnd) = (rng.arr32(), rng.arr32());
        let msg = rng.msg();
        let (mut bsig, mut rsig) = (vec![0u8; SIG_LEN], vec![0u8; SIG_LEN]);
        let mut left = rnd;
        let b = blood::sign_in(&seed, &ctx, &msg, &mut left, &mut bsig);
        let (r, rtext, taken) = rust::sign_full(&seed, Some(&ctx), &msg, &rnd, &mut rsig);
        t.is(i, "long context: DeviceKey on both", b == DEVICE_KEY && r == DEVICE_KEY);
        t.is(i, "long context: same text", rtext.is_some() && rtext == text);
        t.is(i, "long context: rust draws 32", taken == 32);
        t.is(i, "long context: blood wipes the randomness", zero(&left));
        t.is(i, "long context: no signature written", zero(&bsig) && zero(&rsig));
        // And no signature verifies under it.
        let mut pk = vec![0u8; PUBLIC_LEN];
        rust::public(&seed, &mut pk);
        let sig = rng.bytes(SIG_LEN);
        t.is(i, "long context: verify_in", blood::verify_in(&pk, &ctx, &msg, &sig) == BAD_RETIREMENT
            && rust::verify_in(&pk, &ctx, &msg, &sig) == BAD_RETIREMENT);
    }
    t.finish("sign_in (any context)", n);
}

/// Writes coefficient `at` (0..1280) of z as the packed value `v` (20 bits:
/// the coefficient is 2^19 - v).
fn set_z(sig: &mut [u8], at: usize, v: u32) {
    let bit = 48 * 8 + 20 * at;
    for k in 0..20 {
        let (byte, sh) = ((bit + k) / 8, (bit + k) % 8);
        sig[byte] = (sig[byte] & !(1 << sh)) | ((((v >> k) & 1) as u8) << sh);
    }
}

/// 50,000 cases: a signature by the Rust module, then one or two of 30
/// changes to the signature, the message, the key or the context, checked
/// through both `verify` and `verify_in` on both sides: the same answer and
/// the same kind of error.
#[test]
fn changed_inputs_get_the_same_answer_and_error() {
    let n = count(50_000);
    let mut t = Tally::default();
    // [verify, verify_in] x [accepted, Malformed, HandshakeFailed, BadRetirement, other]
    let mut seen = [[0u64; 5]; 2];
    let mut by_kind = [0u64; 30];
    for i in 0..n {
        let mut rng = Rng::for_case(0x7071_6964_0000_0005, i as u64);
        let seed = rng.arr32();
        let mut pk = vec![0u8; PUBLIC_LEN];
        assert_eq!(rust::public(&seed, &mut pk), OK);
        let mut msg = rng.msg();
        // The context it was signed under, and the one it is checked under.
        let signed: Vec<u8> = match rng.upto(3) {
            0 | 1 => ID_CONTEXT.to_vec(),
            2 => RETIRE_CONTEXT.to_vec(),
            _ => { let l = rng.upto(255) as usize; rng.bytes(l) }
        };
        let mut ctx = signed.clone();
        let mut sig = vec![0u8; SIG_LEN];
        assert_eq!(rust::sign_in(&seed, &signed, &msg, &rng.arr32(), &mut sig), OK);

        let changes = if rng.upto(9) == 0 { 2 } else { 1 };
        for _ in 0..changes {
            let kind = if i < 30 { i } else { rng.upto(29) as usize };
            by_kind[kind] += 1;
            let bit = 1u8 << rng.upto(7);
            match kind {
                0 => {}
                1 => { let l = sig.len(); if l > 0 { sig[rng.upto(l as u64 - 1) as usize] ^= bit } }
                2 => { if sig.len() >= 48 { sig[rng.upto(47) as usize] ^= bit } }
                3 => { if sig.len() >= HINT_AT { sig[48 + rng.upto(3199) as usize] ^= bit } }
                4 => { if sig.len() == SIG_LEN { sig[HINT_AT + rng.upto(60) as usize] ^= bit } }
                5 => { if !msg.is_empty() { let l = msg.len(); msg[rng.upto(l as u64 - 1) as usize] ^= bit } }
                6 => { let l = msg.len(); msg.truncate(rng.upto(l as u64) as usize) }
                7 => { let more = rng.some(40); msg.extend_from_slice(&more) }
                8 => { if pk.len() >= 32 { pk[rng.upto(31) as usize] ^= bit } }
                9 => { if pk.len() == PUBLIC_LEN { pk[32 + rng.upto(1919) as usize] ^= bit } }
                10 => { let s2 = rng.arr32(); pk = vec![0u8; PUBLIC_LEN]; rust::public(&s2, &mut pk); }
                11 => ctx = if ctx == ID_CONTEXT { RETIRE_CONTEXT.to_vec() } else { ID_CONTEXT.to_vec() },
                12 => { let l = rng.upto(255) as usize; ctx = rng.bytes(l) }
                13 => { let l = 256 + rng.upto(500) as usize; ctx = rng.bytes(l) }
                14 => { if !ctx.is_empty() { let l = ctx.len(); ctx[rng.upto(l as u64 - 1) as usize] ^= bit } else { ctx.push(bit) } }
                15 => { let l = ctx.len(); ctx.truncate(rng.upto(l as u64) as usize) }
                // Wrong lengths: a signature, a key.
                16 => { let l = sig.len(); sig.truncate(rng.upto(l as u64) as usize) }
                17 => { let more = rng.some(64); sig.extend_from_slice(&more) }
                18 => { let l = pk.len(); pk.truncate(rng.upto(l as u64) as usize) }
                19 => { let more = rng.some(64); pk.extend_from_slice(&more) }
                20 => sig = Vec::new(),
                // z at and around the bound gamma1 - beta = 2^19 - 196.
                21 | 22 | 23 => {
                    if sig.len() == SIG_LEN {
                        let z: i64 = match kind {
                            21 => (1 << 19) - 196,
                            22 => (1 << 19) - 197,
                            _ => [1i64 << 19, -(1 << 19) + 1, 0][rng.upto(2) as usize],
                        };
                        let z = if rng.upto(1) == 0 && kind != 23 { -z } else { z };
                        set_z(&mut sig, rng.upto(1279) as usize, ((1i64 << 19) - z) as u32);
                    }
                }
                // The hint: a repeated index, a count over omega, counts that
                // go down, non-zero padding, an empty hint, a random one.
                24 => { if sig.len() == SIG_LEN { sig[HINT_AT + 1] = sig[HINT_AT] } }
                25 => { if sig.len() == SIG_LEN { sig[HINT_AT + 55 + rng.upto(5) as usize] = 56 + rng.upto(199) as u8 } }
                26 => { if sig.len() == SIG_LEN { let a = HINT_AT + 56 + rng.upto(4) as usize; sig[a] = sig[a - 1].wrapping_sub(1) } }
                27 => { if sig.len() == SIG_LEN { sig[HINT_AT + 54] |= bit } }
                28 => { if sig.len() == SIG_LEN { sig[HINT_AT..].fill(0) } }
                _ => { let l = sig.len(); sig = rng.bytes(l) }
            }
        }

        let (b1, r1) = (blood::verify(&pk, &msg, &sig), rust::verify(&pk, &msg, &sig));
        let (b2, r2) = (blood::verify_in(&pk, &ctx, &msg, &sig), rust::verify_in(&pk, &ctx, &msg, &sig));
        t.is(i, "verify", b1 == r1);
        t.is(i, "verify_in", b2 == r2);
        for (k, r) in [r1, r2].into_iter().enumerate() {
            let slot = match r {
                OK => 0,
                MALFORMED => 1,
                HANDSHAKE_FAILED => 2,
                BAD_RETIREMENT => 3,
                _ => 4,
            };
            seen[k][slot] += 1;
        }
    }
    println!("changed inputs, Rust's answers [accepted, Malformed, HandshakeFailed, BadRetirement, other]:");
    println!("  verify    {:?}", seen[0]);
    println!("  verify_in {:?}", seen[1]);
    println!("  changes by kind {by_kind:?}");
    // The table is worth something only if every answer the module can give
    // was seen, and none it cannot.
    assert!(seen[0][0] > 0 && seen[0][1] > 0 && seen[0][2] > 0 && seen[0][3] == 0 && seen[0][4] == 0);
    assert!(seen[1][0] > 0 && seen[1][1] > 0 && seen[1][2] == 0 && seen[1][3] > 0 && seen[1][4] == 0);
    t.finish("changed inputs", n);
}

/// Inputs of the wrong length, every length in a range: a seed (Malformed
/// from `public`, `sign` and `sign_in`, the randomness untouched by Rust), a
/// public key (Malformed, before the signature is looked at), a signature
/// (HandshakeFailed or BadRetirement).
#[test]
fn wrong_lengths_are_refused_the_same_way() {
    let mut t = Tally::default();
    let mut rng = Rng::new(0x7071_6964_0000_0006);
    let mut cases = 0;
    let seed = rng.arr32();
    let mut pk = vec![0u8; PUBLIC_LEN];
    assert_eq!(rust::public(&seed, &mut pk), OK);
    let msg = rng.bytes(50);
    let mut sig = vec![0u8; SIG_LEN];
    assert_eq!(rust::sign(&seed, &msg, &rng.arr32(), &mut sig), OK);
    let mut rsig = vec![0u8; SIG_LEN];
    assert_eq!(rust::sign_in(&seed, RETIRE_CONTEXT, &msg, &rng.arr32(), &mut rsig), OK);

    // Seeds of 0..=200 bytes, and a few long ones.
    let long = rng.bytes(70_000);
    for l in (0..=200).chain([1952, 4032, 65_536, 70_000]) {
        cases += 1;
        let s = &long[..l];
        let want = if l == 32 { OK } else { MALFORMED };
        let (mut bp, mut rp) = (vec![0u8; PUBLIC_LEN], vec![0u8; PUBLIC_LEN]);
        t.is(l, "seed: public", blood::public(s, &mut bp) == want && rust::public(s, &mut rp) == want);
        t.same(l, "seed: public bytes", &bp, &rp);
        let (mut bs, mut rs) = (vec![0u8; SIG_LEN], vec![0u8; SIG_LEN]);
        let rnd = rng.arr32();
        let mut left = rnd;
        let (r, _, taken) = rust::sign_full(s, None, &msg, &rnd, &mut rs);
        t.is(l, "seed: sign", blood::sign(s, &msg, &mut left, &mut bs) == want && r == want);
        t.is(l, "seed: sign draws", taken == if l == 32 { 32 } else { 0 });
        t.same(l, "seed: sign bytes", &bs, &rs);
        let mut left = rnd;
        let (r, _, _) = rust::sign_full(s, Some(RETIRE_CONTEXT), &msg, &rnd, &mut rs);
        t.is(l, "seed: sign_in", blood::sign_in(s, RETIRE_CONTEXT, &msg, &mut left, &mut bs) == want && r == want);
        t.same(l, "seed: sign_in bytes", &bs, &rs);
        let (mut bc, mut rc) = ([0u8; 32], [0u8; 32]);
        t.is(l, "seed: copy", blood::copy(s, &mut bc) == want && rust::copy(s, &mut rc) == want);
    }

    // Public keys: every length near the right one, a spread of the others.
    let mut big = pk.clone();
    big.extend_from_slice(&rng.bytes(3000));
    let lens: Vec<usize> = (0..=40).chain(1900..=2000).chain([32, 1312, 2592, 3309, 4032, 4952]).collect();
    for &l in &lens {
        cases += 1;
        let p = &big[..l];
        let ok = l == PUBLIC_LEN;
        let want = if ok { OK } else { MALFORMED };
        t.is(l, "key: verify", blood::verify(p, &msg, &sig) == want && rust::verify(p, &msg, &sig) == want);
        t.is(l, "key: verify_in", blood::verify_in(p, RETIRE_CONTEXT, &msg, &rsig) == want
            && rust::verify_in(p, RETIRE_CONTEXT, &msg, &rsig) == want);
        // A bad key is reported before a bad signature.
        t.is(l, "key and signature: verify", {
            let want = if ok { HANDSHAKE_FAILED } else { MALFORMED };
            blood::verify(p, &msg, &sig[..100]) == want && rust::verify(p, &msg, &sig[..100]) == want
        });
        t.is(l, "key and signature: verify_in", {
            let want = if ok { BAD_RETIREMENT } else { MALFORMED };
            blood::verify_in(p, RETIRE_CONTEXT, &msg, &sig[..100]) == want
                && rust::verify_in(p, RETIRE_CONTEXT, &msg, &sig[..100]) == want
        });
        let mut text = [0u8; 26];
        let b = blood::show(p, &mut text);
        t.is(l, "key: show", match rust::show(p) {
            Ok(s) => b == OK && s.as_bytes() == text,
            Err(c) => b == c && c == MALFORMED,
        });
        t.is(l, "key: same", blood::same(p, &pk) == want && rust::same(p, &pk) == want
            && blood::same(&pk, p) == want && rust::same(&pk, p) == want);
    }

    // Signatures: every length 0..=3500, and a few long ones.
    let mut big = sig.clone();
    big.extend_from_slice(&rng.bytes(70_000));
    let mut rbig = rsig.clone();
    rbig.extend_from_slice(&rng.bytes(70_000));
    for l in (0..=3500).chain([4627, 65_536, 73_309]) {
        cases += 1;
        let ok = l == SIG_LEN;
        let want = if ok { OK } else { HANDSHAKE_FAILED };
        t.is(l, "signature: verify", blood::verify(&pk, &msg, &big[..l]) == want && rust::verify(&pk, &msg, &big[..l]) == want);
        let want = if ok { OK } else { BAD_RETIREMENT };
        t.is(l, "signature: verify_in", blood::verify_in(&pk, RETIRE_CONTEXT, &msg, &rbig[..l]) == want
            && rust::verify_in(&pk, RETIRE_CONTEXT, &msg, &rbig[..l]) == want);
    }

    // The seam's own buffers (no counterpart in the Rust, whose types fix
    // them): refused with the seam's code, nothing written, nothing trapped.
    for l in [0usize, 31, 33, 64] {
        cases += 1;
        let mut r = rng.bytes(l);
        let mut out = vec![0u8; SIG_LEN];
        t.is(l, "seam: randomness", blood::sign(&seed, &msg, &mut r, &mut out) == LENGTH && zero(&out));
        let mut r = rng.arr32();
        let mut short = vec![0u8; SIG_LEN - 1 + l % 3 * 2];
        t.is(l, "seam: signature room", blood::sign_in(&seed, ID_CONTEXT, &msg, &mut r, &mut short) == LENGTH && zero(&short));
        let mut p = vec![0u8; PUBLIC_LEN + 1 - l % 3 * 2];
        t.is(l, "seam: key room", blood::public(&seed, &mut p) == LENGTH && zero(&p));
    }
    t.finish("wrong lengths", cases);
}

/// The text of the one error that carries text.
#[test]
fn the_device_key_error_says_the_same() {
    let mut sig = vec![0u8; SIG_LEN];
    let (code, text, _) = rust::sign_full(&[1; 32], Some(&[0u8; 256]), b"m", &[2; 32], &mut sig);
    assert_eq!(code, DEVICE_KEY);
    assert_eq!(text, blood::error_text());
    assert_eq!(text.as_deref(), Some("ML-DSA signing failed"));
}
