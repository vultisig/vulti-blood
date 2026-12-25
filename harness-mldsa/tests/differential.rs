//! Blood ML-DSA against libcrux-ml-dsa, byte for byte, and its arithmetic
//! against FIPS 204 written with `%` and `/`.
//!
//! Counts are the report's minimums times VD_SCALE percent (default 100).
//! Each test draws from a fixed seed and each case from its own generator,
//! so a failure names a case that replays. A mismatch is recorded (case and
//! field, never the bytes) and the test goes on to the end, then fails with
//! the count and the first few.

use vd_mldsa::{
    blood, count, params, plain, rust, Params, Rng, Tally, CONTEXT, LENGTH, MALFORMED_HINT, MISMATCH, OK, Q,
    Z_BOUND,
};

fn keypair(p: &Params, seed: [u8; 32]) -> (Vec<u8>, Vec<u8>) {
    let (mut pk, mut sk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    rust::keygen(p, seed, &mut pk, &mut sk);
    (pk, sk)
}

// ---- arithmetic ------------------------------------------------------------

/// Each arithmetic function of field.blood against the plain definition.
#[test]
fn field_operations_agree_with_plain_arithmetic() {
    let p = params();
    let g2 = p.gamma2 as i64;
    let beta = p.beta() as i64;
    let n = count(150_000);
    let mut t = Tally::default();
    let mut rng = Rng::new(0x6d6c_6473_615f_0001);
    let r32 = 1i64 << 32;
    for i in 0..n {
        // 0: mont_reduce over its whole domain, the edges first.
        let lim = Q << 31;
        let a = match i {
            0 => -lim + 1,
            1 => lim - 1,
            2 => 0,
            _ => rng.range(-lim + 1, lim - 1),
        };
        let r = blood::field(0, a, 0);
        t.is(i, "mont_reduce", r.is_some_and(|r| r > -Q && r < Q && plain::md(r as i128 * r32 as i128) == plain::md(a as i128)));

        // 1: reduce32, 4: freeze.
        let top = (1i64 << 31) - (1 << 22) - 1;
        let a = match i {
            0 => i32::MIN as i64,
            1 => top,
            2 => 0,
            3 => (1 << 22) - 1,
            4 => 1 << 22,
            _ => rng.range(i32::MIN as i64, top),
        };
        let want = a - (a + (1 << 22)).div_euclid(1 << 23) * Q;
        t.is(i, "reduce32", blood::field(1, a, 0) == Some(want));
        t.is(i, "freeze", blood::field(4, a, 0) == Some(plain::md(a as i128)));

        // 2: caddq on (-q, q).
        let a = match i {
            0 => -Q + 1,
            1 => Q - 1,
            2 => -1,
            3 => 0,
            _ => rng.range(-Q + 1, Q - 1),
        };
        t.is(i, "caddq", blood::field(2, a, 0) == Some(if a < 0 { a + Q } else { a }));

        // 3: fqmul with the operand sizes the scheme has (an NTT output
        // below 9q times a reduced value) and with any two reduced values.
        let (a, b) = if i % 2 == 0 {
            (rng.range(-9 * Q, 9 * Q), rng.range(-Q + 1, Q - 1))
        } else {
            (rng.range(-Q + 1, Q - 1), rng.range(-Q + 1, Q - 1))
        };
        let r = blood::field(3, a, b);
        t.is(i, "fqmul", r.is_some_and(|r| r > -Q && r < Q && plain::md(r as i128 * r32 as i128) == plain::md(a as i128 * b as i128)));

        // 5, 6: Power2Round and Decompose, the neighbourhood of every kind
        // of boundary among the random residues.
        let a = match i % 8 {
            0 => (rng.upto(1023) as i64 * 8192 + 4096 + rng.range(-2, 2)).clamp(0, Q - 1),
            1 => (rng.upto(((Q - 1) / (2 * g2)) as u64) as i64 * 2 * g2 + rng.range(-2, 2)).clamp(0, Q - 1),
            2 => (rng.upto(((Q - 1) / (2 * g2)) as u64) as i64 * 2 * g2 + g2 + rng.range(-2, 2)).clamp(0, Q - 1),
            3 => Q - 1 - rng.upto(g2 as u64 + 2) as i64,
            _ => rng.upto(Q as u64 - 1) as i64,
        };
        let pack = |(hi, lo): (i64, i64)| Some((hi << 32) | (lo & 0xffff_ffff));
        t.is(i, "power2round", blood::field(5, a, 0) == pack(plain::power2round(a)));
        t.is(i, "decompose", blood::field(6, a, 0) == pack(plain::decompose(a, g2)));

        // 8: UseHint with both hint values.
        for h in 0..2 {
            t.is(i, "use_hint", blood::field(8, a, h) == Some(plain::use_hint(h, a, g2)));
        }

        // 7: MakeHint. As the signer has it: r = w - c*s2 with low bits
        // inside gamma2 - beta, e = c*t0 inside gamma2; the hint of
        // (r0 + e, r1) is FIPS 204's MakeHint(-e, r + e), and UseHint of it
        // on r + e gives r1 back.
        let (r1, r0) = plain::decompose(a, g2);
        if r0.abs() < g2 - beta {
            let e = match i % 5 {
                0 => g2,
                1 => -g2,
                _ => rng.range(-g2, g2),
            };
            let h = blood::field(7, r0 + e, r1);
            t.is(i, "make_hint", h == Some(plain::make_hint(-e, a + e, g2)));
            let v = plain::md((a + e) as i128);
            t.is(i, "use_hint(make_hint)", blood::field(8, v, h.unwrap_or(9)) == Some(r1));
        }
        // And as a function of any pair, the reference code's condition.
        let a0 = match i % 4 {
            0 => g2,
            1 => -g2,
            2 => rng.range(-g2 - 3, g2 + 3),
            _ => rng.range(-3 * g2, 3 * g2),
        };
        let a1 = if i % 3 == 0 { 0 } else { rng.range(0, 43) };
        let want = (a0 > g2 || a0 < -g2 || (a0 == -g2 && a1 != 0)) as i64;
        t.is(i, "make_hint (any pair)", blood::field(7, a0, a1) == Some(want));

        // 9: the norm check, one coefficient at any position, around the
        // scheme's three bounds.
        let bound = [(1i64 << p.gamma1_bits) - beta, g2 - beta, g2][i % 3];
        let x = match i % 6 {
            0 => bound,
            1 => -bound,
            2 => bound - 1,
            3 => 1 - bound,
            4 => rng.range(-6283008, 6283008),
            _ => rng.range(-2 * bound, 2 * bound),
        };
        let at = rng.upto(255) as i64;
        t.is(i, "norm_exceeds", blood::field(9, x, at | (bound << 8)) == Some((x.abs() >= bound) as i64));
    }
    assert!(t.checks >= 1_000_000 || count(100) < 100, "{} checks", t.checks);
    t.finish("field", n);
}

/// The transform against its definition (evaluation at the roots of unity),
/// and the inverse against the transform.
#[test]
fn transform_agrees_with_evaluation_at_the_roots() {
    let n = count(2_000);
    let mut t = Tally::default();
    let mut rng = Rng::new(0x6d6c_6473_615f_0002);
    let r32 = (1i128 << 32) as i128;
    for i in 0..n {
        // Coefficients in [0, q), in (-q, q), or small.
        let a: [i32; 256] = std::array::from_fn(|_| match i % 3 {
            0 => rng.upto(Q as u64 - 1) as i32,
            1 => rng.range(-Q + 1, Q - 1) as i32,
            _ => rng.range(-4, 4) as i32,
        });
        let f = blood::ntt(false, &a);
        let want = plain::ntt(&a);
        t.is(i, "ntt range", f.iter().all(|&x| (x as i64).abs() < 9 * Q));
        t.is(i, "ntt", (0..256).all(|j| plain::md(f[j] as i128) == want[j]));
        // inv_ntt(ntt(a)) = a * 2^32.
        let reduced: [i32; 256] = std::array::from_fn(|j| want[j] as i32);
        let back = blood::ntt(true, &reduced);
        t.is(i, "inv_ntt range", back.iter().all(|&x| (x as i64).abs() < Q));
        t.is(i, "inv_ntt", (0..256).all(|j| plain::md(back[j] as i128) == plain::md(a[j] as i128 * r32)));
    }
    t.finish("transform", n);
}

// ---- key generation ----------------------------------------------------------

#[test]
fn key_generation_agrees() {
    let p = params();
    let n = count(50_000);
    let mut t = Tally::default();
    let seed0 = 0x6d6c_6473_615f_0003;
    let (mut bpk, mut bsk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    let (mut rpk, mut rsk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    for i in 0..n {
        let seed: [u8; 32] = match i {
            0 => [0u8; 32],
            1 => [0xff; 32],
            2 => std::array::from_fn(|j| j as u8),
            _ => Rng::for_case(seed0, i as u64).arr32(),
        };
        bpk.fill(0xa5);
        bsk.fill(0xa5);
        t.is(i, "blood keygen result", blood::keygen(&seed, &mut bpk, &mut bsk) == OK);
        rust::keygen(&p, seed, &mut rpk, &mut rsk);
        t.same(i, "pk", &bpk, &rpk);
        t.same(i, "sk", &bsk, &rsk);
    }
    t.finish("keygen", n);
}

// ---- signing ---------------------------------------------------------------

/// Random keys, messages of 0..2000 bytes, contexts of 0..255 bytes, random
/// `rnd` (every eighth case the all-zero deterministic variant): signatures
/// byte-identical, and each side verifies the other's.
#[test]
fn signing_agrees_and_cross_verifies() {
    let p = params();
    let n = count(50_000);
    let mut t = Tally::default();
    let seed0 = 0x6d6c_6473_615f_0004;
    let (mut bsig, mut rsig) = (vec![0u8; p.sig_len], vec![0u8; p.sig_len]);
    let (mut deterministic, mut empty_msg, mut empty_ctx, mut full_ctx, mut internal) = (0, 0, 0, 0, 0);
    for i in 0..n {
        let mut rng = Rng::for_case(seed0, i as u64);
        let (pk, sk) = keypair(&p, rng.arr32());
        let ml = match i % 16 {
            0 => 0,
            1 => 2000,
            _ => rng.upto(2000) as usize,
        };
        let cl = match i % 12 {
            0 => 0,
            1 => 255,
            _ => rng.upto(255) as usize,
        };
        let msg = rng.bytes(ml);
        let ctx = rng.bytes(cl);
        let rnd = if i % 8 == 3 { [0u8; 32] } else { rng.arr32() };
        deterministic += (i % 8 == 3) as usize;
        empty_msg += (ml == 0) as usize;
        empty_ctx += (cl == 0) as usize;
        full_ctx += (cl == 255) as usize;

        bsig.fill(0xa5);
        t.is(i, "blood sign result", blood::sign(&sk, &msg, &ctx, &rnd, &mut bsig) == OK);
        t.is(i, "rust sign result", rust::sign(&p, &sk, &msg, &ctx, rnd, &mut rsig) == OK);
        t.same(i, "signature", &bsig, &rsig);
        // Both ways: Rust verifies Blood's bytes, Blood verifies Rust's.
        t.is(i, "rust verifies blood's", rust::verify(&p, &pk, &msg, &ctx, &bsig) == OK);
        t.is(i, "blood verifies rust's", blood::verify(&pk, &msg, &ctx, &rsig) == OK);

        // Every tenth case through the internal interface as well, where
        // the message is taken as it stands.
        if i % 10 == 0 {
            internal += 1;
            bsig.fill(0xa5);
            t.is(i, "blood sign_internal result", blood::sign_internal(&sk, &msg, &rnd, &mut bsig) == OK);
            t.is(i, "rust sign_internal result", rust::sign_internal(&p, &sk, &msg, rnd, &mut rsig) == OK);
            t.same(i, "internal signature", &bsig, &rsig);
            t.is(i, "rust verify_internal", rust::verify_internal(&p, &pk, &msg, &bsig) == OK);
            t.is(i, "blood verify_internal", blood::verify_internal(&pk, &msg, &rsig) == OK);
            // The external form is the internal one over 0 || len || ctx || M.
            let mut mp = vec![0u8, cl as u8];
            mp.extend_from_slice(&ctx);
            mp.extend_from_slice(&msg);
            t.is(i, "blood sign_internal(M')", blood::sign_internal(&sk, &mp, &rnd, &mut bsig) == OK);
            t.is(i, "rust sign(M, ctx)", rust::sign(&p, &sk, &msg, &ctx, rnd, &mut rsig) == OK);
            t.same(i, "prefix form", &bsig, &rsig);
        }
    }
    println!(
        "sign: deterministic={deterministic} empty_msg={empty_msg} empty_ctx={empty_ctx} ctx255={full_ctx} internal={internal}"
    );
    t.finish("sign", n);
}

// ---- verification of things that were not signed -------------------------------

/// Writes the `bits`-wide packed value `v` of coefficient `at` (FIPS 204
/// BitPack layout) into `poly`.
fn set_packed(poly: &mut [u8], bits: usize, at: usize, v: u32) {
    for b in 0..bits {
        let pos = at * bits + b;
        let bit = ((v >> b) & 1) as u8;
        poly[pos / 8] = (poly[pos / 8] & !(1 << (pos % 8))) | (bit << (pos % 8));
    }
}

fn flip(buf: &mut [u8], rng: &mut Rng) {
    let bit = rng.upto(buf.len() as u64 * 8 - 1) as usize;
    buf[bit / 8] ^= 1 << (bit % 8);
}

const KINDS: u64 = 26;

/// One changed (pk, msg, ctx, sig); the name of what was done.
fn mutate(
    p: &Params,
    kind: u64,
    rng: &mut Rng,
    pk: &mut Vec<u8>,
    msg: &mut Vec<u8>,
    ctx: &mut Vec<u8>,
    sig: &mut Vec<u8>,
    other_pk: &[u8],
) -> &'static str {
    let (z_at, h_at) = (p.ctilde_len, p.hint_at());
    let zb = p.z_bits();
    let omega = p.omega;
    let g1 = 1u32 << p.gamma1_bits;
    let beta = p.beta() as u32;
    // The count bytes of the hint, as a running total per row.
    let counts: Vec<usize> = (0..p.k).map(|i| sig[h_at + omega + i] as usize).collect();
    let total = counts[p.k - 1];
    // After an earlier change the counts may be anything: the changes that
    // read them need them well-formed.
    let sane = total <= omega && counts.windows(2).all(|w| w[0] <= w[1]);
    let kind = if (7..=15).contains(&kind) && !sane { 6 } else { kind };
    match kind {
        0 => "unchanged",
        1 => {
            flip(sig, rng);
            "one bit of the signature"
        }
        2 => {
            flip(&mut sig[..z_at], rng);
            "one bit of the commitment hash"
        }
        3 => {
            flip(&mut sig[z_at..h_at], rng);
            "one bit of z"
        }
        4 => {
            // One coefficient of z set to a value at or next to the bound:
            // the packed value v is gamma1 - z.
            let v = match rng.upto(7) {
                0 => 0,                    // z = gamma1
                1 => beta,                 // z = gamma1 - beta: refused
                2 => beta + 1,             // z = gamma1 - beta - 1: in range
                3 => 2 * g1 - beta,        // z = -(gamma1 - beta): refused
                4 => 2 * g1 - beta - 1,    // z = -(gamma1 - beta) + 1: in range
                5 => 2 * g1 - 1,           // z = -gamma1 + 1
                6 => rng.upto(beta as u64) as u32,
                _ => rng.upto(2 * g1 as u64 - 1) as u32,
            };
            let poly = rng.upto(p.l as u64 - 1) as usize;
            let at = rng.upto(255) as usize;
            set_packed(&mut sig[z_at + poly * 32 * zb..z_at + (poly + 1) * 32 * zb], zb, at, v);
            "a coefficient of z at the bound"
        }
        5 => {
            let poly = rng.upto(p.l as u64 - 1) as usize;
            rng.fill(&mut sig[z_at + poly * 32 * zb..z_at + (poly + 1) * 32 * zb]);
            "a random polynomial of z"
        }
        6 => {
            flip(&mut sig[h_at..], rng);
            "one bit of the hint"
        }
        7 => {
            // Two neighbouring indices of one row exchanged.
            let mut start = 0;
            for &end in &counts {
                if end >= start + 2 {
                    sig.swap(h_at + start, h_at + start + 1);
                    return "hint indices out of order";
                }
                start = end;
            }
            sig[h_at + omega + p.k - 1] = omega as u8 + 1;
            "hint count above omega"
        }
        8 => {
            let mut start = 0;
            for &end in &counts {
                if end >= start + 2 {
                    sig[h_at + start + 1] = sig[h_at + start];
                    return "a repeated hint index";
                }
                start = end;
            }
            sig[h_at + omega + p.k - 1] = 255;
            "hint count 255"
        }
        9 => {
            let row = rng.upto(p.k as u64 - 1) as usize;
            sig[h_at + omega + row] = (omega + 1 + rng.upto(255 - omega as u64 - 1) as usize) as u8;
            "a hint count above omega"
        }
        10 => {
            // A count below the one before it.
            let row = 1 + rng.upto(p.k as u64 - 2) as usize;
            let before = counts[row - 1];
            sig[h_at + omega + row] = if before > 0 { rng.upto(before as u64 - 1) as u8 } else { 0 };
            "hint counts that go down"
        }
        11 => {
            if total < omega {
                let at = total + rng.upto((omega - total - 1) as u64) as usize;
                sig[h_at + at] = 1 + rng.upto(254) as u8;
            } else {
                sig[h_at + omega + p.k - 1] = omega as u8 - 1;
            }
            "non-zero hint padding"
        }
        12 => {
            // One more index in the last row, canonically encoded: a
            // well-formed hint that was not the signer's.
            let last_start = counts[p.k - 2];
            let prev = if total > last_start { sig[h_at + total - 1] as usize } else { 0 };
            if total < omega && prev < 255 {
                let lo = if total > last_start { prev + 1 } else { 0 };
                sig[h_at + total] = (lo + rng.upto((255 - lo) as u64) as usize) as u8;
                sig[h_at + omega + p.k - 1] = total as u8 + 1;
            } else {
                flip(&mut sig[h_at..], rng);
            }
            "another well-formed hint"
        }
        13 => {
            sig[h_at..].fill(0);
            "an empty hint"
        }
        14 => {
            rng.fill(&mut sig[h_at..]);
            "a random hint"
        }
        15 => {
            // The last count moved down by one with its index left behind
            // (non-zero padding unless that index was 0).
            if total > 0 {
                for i in 0..p.k {
                    if counts[i] == total {
                        sig[h_at + omega + i] = total as u8 - 1;
                    }
                }
            }
            "a hint index left in the padding"
        }
        16 => {
            if msg.is_empty() {
                msg.push(0);
            } else {
                flip(msg, rng);
            }
            "one bit of the message"
        }
        17 => {
            if msg.is_empty() {
                msg.push(rng.u64() as u8);
            } else {
                msg.truncate(msg.len() - 1);
            }
            "a shorter message"
        }
        18 => {
            msg.push(rng.u64() as u8);
            "a longer message"
        }
        19 => {
            flip(&mut pk[..32], rng);
            "one bit of rho"
        }
        20 => {
            flip(&mut pk[32..], rng);
            "one bit of t1"
        }
        21 => {
            pk.copy_from_slice(other_pk);
            "another key"
        }
        22 => {
            if ctx.is_empty() {
                ctx.push(0);
            } else {
                flip(ctx, rng);
            }
            "one bit of the context"
        }
        23 => {
            if ctx.is_empty() || (ctx.len() < 255 && rng.upto(1) == 0) {
                ctx.push(rng.u64() as u8);
            } else {
                ctx.truncate(ctx.len() - 1);
            }
            "a context of another length"
        }
        24 => {
            let n = 256 + rng.upto(300) as usize;
            *ctx = rng.bytes(n);
            "a context longer than 255"
        }
        _ => {
            rng.fill(sig);
            "a random signature"
        }
    }
}

/// 100,000 verifications of changed signatures, messages, keys and
/// contexts: the same answer, down to which check refused, on both sides.
#[test]
fn verification_agrees_on_what_was_not_signed() {
    let p = params();
    let n = count(100_000);
    let mut t = Tally::default();
    let seed0 = 0x6d6c_6473_615f_0005;
    // result code -> count, and per kind how many were accepted.
    let mut by_code = std::collections::BTreeMap::<i32, usize>::new();
    let mut by_kind = std::collections::BTreeMap::<&'static str, [usize; 2]>::new();
    let mut base: Option<(Vec<u8>, Vec<u8>, Vec<u8>, Vec<u8>, Vec<u8>)> = None;
    for i in 0..n {
        let mut rng = Rng::for_case(seed0, i as u64);
        if i % 16 == 0 {
            // A new key, message, context and signature (from libcrux).
            let (pk, sk) = keypair(&p, rng.arr32());
            let (other, _) = keypair(&p, rng.arr32());
            let ml = rng.upto(300) as usize;
            let cl = if i % 64 == 0 { 255 } else { rng.upto(60) as usize };
            let (msg, ctx) = (rng.bytes(ml), rng.bytes(cl));
            let mut sig = vec![0u8; p.sig_len];
            assert_eq!(rust::sign(&p, &sk, &msg, &ctx, rng.arr32(), &mut sig), OK);
            base = Some((pk, other, msg, ctx, sig));
        }
        let (pk0, other, msg0, ctx0, sig0) = base.as_ref().unwrap();
        let (mut pk, mut msg, mut ctx, mut sig) = (pk0.clone(), msg0.clone(), ctx0.clone(), sig0.clone());
        let kind = if i < KINDS as usize { i as u64 } else { rng.upto(KINDS - 1) };
        let what = mutate(&p, kind, &mut rng, &mut pk, &mut msg, &mut ctx, &mut sig, other);
        // Sometimes a second change on top.
        let what = if rng.upto(9) == 0 {
            mutate(&p, rng.upto(KINDS - 1), &mut rng, &mut pk, &mut msg, &mut ctx, &mut sig, other);
            "two changes"
        } else {
            what
        };
        let b = blood::verify(&pk, &msg, &ctx, &sig);
        let r = rust::verify(&p, &pk, &msg, &ctx, &sig);
        t.is(i, what, b == r);
        *by_code.entry(r).or_default() += 1;
        by_kind.entry(what).or_default()[(r == OK) as usize] += 1;
    }
    println!("verify: libcrux's answers by code (1 accepted, 2 malformed hint, 3 z out of range, 4 hash mismatch, -2 context too long): {by_code:?}");
    println!("verify: by change, refused / accepted:");
    for (what, [no, yes]) in &by_kind {
        println!("  {what}: {no} / {yes}");
    }
    if n >= 100_000 {
        for code in [OK, MALFORMED_HINT, Z_BOUND, MISMATCH, CONTEXT] {
            assert!(by_code.get(&code).copied().unwrap_or(0) > 500, "too few cases with result {code}");
        }
    }
    t.finish("verify", n);
}

/// A context of more than 255 bytes is refused by signing and by
/// verification on both sides; 255 is taken.
#[test]
fn long_contexts_are_refused_by_both() {
    let p = params();
    let n = count(500);
    let mut t = Tally::default();
    let seed0 = 0x6d6c_6473_615f_0006;
    for i in 0..n {
        let mut rng = Rng::for_case(seed0, i as u64);
        let (pk, sk) = keypair(&p, rng.arr32());
        let ml = rng.upto(64) as usize;
        let msg = rng.bytes(ml);
        let len = match i % 4 {
            0 => 256,
            1 => 257,
            _ => 256 + rng.upto(5000) as usize,
        };
        let ctx = rng.bytes(len);
        let rnd = rng.arr32();
        let (mut bsig, mut rsig) = (vec![0x5au8; p.sig_len], vec![0x5au8; p.sig_len]);
        t.is(i, "blood sign refuses", blood::sign(&sk, &msg, &ctx, &rnd, &mut bsig) == CONTEXT);
        t.is(i, "rust sign refuses", rust::sign(&p, &sk, &msg, &ctx, rnd, &mut rsig) == CONTEXT);
        t.is(i, "nothing written", bsig.iter().all(|&b| b == 0x5a));
        // A good signature under the first 255 bytes, then asked for under
        // the long context.
        t.is(i, "blood sign 255", blood::sign(&sk, &msg, &ctx[..255], &rnd, &mut bsig) == OK);
        t.is(i, "rust sign 255", rust::sign(&p, &sk, &msg, &ctx[..255], rnd, &mut rsig) == OK);
        t.same(i, "signature 255", &bsig, &rsig);
        t.is(i, "blood verify 255", blood::verify(&pk, &msg, &ctx[..255], &bsig) == OK);
        t.is(i, "blood verify refuses", blood::verify(&pk, &msg, &ctx, &bsig) == CONTEXT);
        t.is(i, "rust verify refuses", rust::verify(&p, &pk, &msg, &ctx, &bsig) == CONTEXT);
    }
    t.finish("long context", n);
}

/// Buffers of the wrong length are refused by the Blood side (libcrux takes
/// arrays, so it has no such case), and nothing traps.
#[test]
fn wrong_lengths_are_refused() {
    let p = params();
    let mut rng = Rng::new(0x6d6c_6473_615f_0007);
    let (pk, sk) = keypair(&p, rng.arr32());
    let (msg, ctx, rnd) = (rng.bytes(40), rng.bytes(9), rng.arr32());
    let mut sig = vec![0u8; p.sig_len];
    assert_eq!(blood::sign(&sk, &msg, &ctx, &rnd, &mut sig), OK);
    let (mut bpk, mut bsk) = (vec![0u8; p.pk_len + 1], vec![0u8; p.sk_len + 1]);
    for d in [0usize, 31, 33, 64] {
        assert_eq!(blood::keygen(&rnd.repeat(3)[..d], &mut bpk[..p.pk_len], &mut bsk[..p.sk_len]), LENGTH);
    }
    assert_eq!(blood::keygen(&rnd, &mut bpk[..p.pk_len - 1], &mut bsk[..p.sk_len]), LENGTH);
    assert_eq!(blood::keygen(&rnd, &mut bpk, &mut bsk[..p.sk_len]), LENGTH);
    assert_eq!(blood::keygen(&rnd, &mut bpk[..p.pk_len], &mut bsk[..p.sk_len - 1]), LENGTH);
    assert_eq!(blood::keygen(&rnd, &mut bpk[..p.pk_len], &mut bsk), LENGTH);
    let mut out = vec![0u8; p.sig_len + 1];
    assert_eq!(blood::sign(&sk[..p.sk_len - 1], &msg, &ctx, &rnd, &mut out[..p.sig_len]), LENGTH);
    assert_eq!(blood::sign(&[], &msg, &ctx, &rnd, &mut out[..p.sig_len]), LENGTH);
    assert_eq!(blood::sign(&sk, &msg, &ctx, &rnd[..31], &mut out[..p.sig_len]), LENGTH);
    assert_eq!(blood::sign(&sk, &msg, &ctx, &[], &mut out[..p.sig_len]), LENGTH);
    assert_eq!(blood::sign(&sk, &msg, &ctx, &rnd, &mut out), LENGTH);
    assert_eq!(blood::sign(&sk, &msg, &ctx, &rnd, &mut out[..p.sig_len - 1]), LENGTH);
    assert_eq!(blood::sign_internal(&sk[1..], &msg, &rnd, &mut out[..p.sig_len]), LENGTH);
    assert_eq!(blood::verify(&pk[1..], &msg, &ctx, &sig), LENGTH);
    assert_eq!(blood::verify(&[], &msg, &ctx, &sig), LENGTH);
    assert_eq!(blood::verify(&pk, &msg, &ctx, &sig[1..]), LENGTH);
    assert_eq!(blood::verify(&pk, &msg, &ctx, &[]), LENGTH);
    assert_eq!(blood::verify_internal(&pk, &msg, &sig[1..]), LENGTH);
    assert_eq!(blood::verify(&pk, &msg, &ctx, &sig), OK);
    // Empty message and empty context.
    assert_eq!(blood::sign(&sk, &[], &[], &rnd, &mut sig), OK);
    assert_eq!(blood::verify(&pk, &[], &[], &sig), OK);
    assert_eq!(rust::verify(&p, &pk, &[], &[], &sig), OK);
}
