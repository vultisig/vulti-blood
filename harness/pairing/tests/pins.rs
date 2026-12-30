//! The core's own pins of a handshake (tests/hash_pins.rs `pairing`): the
//! same made-up random numbers, the same outputs, by Blood.

use vpr_pairing::*;

/// SplitMix64, as hash_pins.rs has it; every step here asks for whole words.
fn fixed(seed: u64, n: usize) -> Vec<u8> {
    let mut s = seed;
    (0..n.div_ceil(8)).flat_map(|_| {
        s = s.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = s;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        (z ^ (z >> 31)).to_le_bytes()
    }).collect()
}

fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b));
    format!("{} bytes, {h:032x}", bytes.len())
}

/// The pin of `name` as the core's test file has it.
fn pinned(name: &str) -> String {
    let src = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let body = &src[src.find("fn pairing() {").unwrap()..];
    let at = body.find(&format!("\"{name}\"")).unwrap();
    let call = &body[at + name.len() + 2..];
    let end = call.find(");").unwrap();
    call[..end].rsplit('"').nth(1).unwrap().to_owned()
}

#[test]
fn a_handshake_gives_the_bytes_the_core_pins() {
    let random = fixed(4, 4096);
    let mut at = 0;
    let mut take = |x: (Out, u64)| {
        at += x.1 as usize;
        (x.0.unwrap(), at)
    };
    let who = |k: &[u8]| Who { ec: k[..32].try_into().unwrap(), seed: k[32..].try_into().unwrap(), fail: 0, claim: None };
    let (a, n) = take(blood::generate(&random));
    let (b, n) = take(blood::generate(&random[n..]));
    let (a, b) = (who(&a), who(&b));
    let none = allowed(None);
    let (init, n) = take(blood::new(1, &a, &random[n..]));
    let (r, n) = take(blood::respond(&init[..OFFER], &b, &none, &random[n..]));
    let (response, pending) = two(&r);
    assert_eq!(fnv(&response), pinned("response"));
    let (f, _) = take(blood::finish(&init, &a, &response, &none, &random[n..]));
    let (finish, mut sa) = two(&f);
    assert_eq!(fnv(&finish), pinned("finish"));
    let mut sb = blood::complete(&pending, &finish).unwrap();
    for s in [&sa, &sb] {
        assert_eq!(std::str::from_utf8(&s[SESSION - 86..SESSION - 80]).unwrap(), pinned("code"));
    }
    let there = blood::seal(&mut sa, b"there").unwrap();
    assert_eq!(hex::encode(&there), pinned("sent there"));
    let back = blood::seal(&mut sb, b"back").unwrap();
    assert_eq!(hex::encode(&back), pinned("sent back"));
    assert_eq!(blood::open(&mut sb, &there).unwrap(), b"there");
    assert_eq!(blood::open(&mut sa, &back).unwrap(), b"back");

    // The vault key of the roster's pin is dealt by sharing.rs, another
    // module: the Rust does that, as in the core's test.
    let mut rng = Given { bytes: &fixed(3, 4096), at: 0 };
    let dealt: Vec<_> = [1u8, 2, 3].iter().map(|&m| vulti_core::sharing::dkg_deal(m, 2, b"hash-pins", &mut rng).unwrap()).collect();
    let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
    let got = dealt.iter().zip([1u8, 2, 3]).map(|((s, _), d)| (d, s.share_for(1).unwrap())).collect();
    let share = vulti_core::sharing::dkg_finalize(1, 2, &[1, 2, 3], b"hash-pins", &dealings, &got).unwrap();
    use p384::elliptic_curve::sec1::ToSec1Point;
    let vault = share.public.group_public.to_sec1_point(true);
    let roster = [&[1u8][..], &a.pin(), &[2], &b.pin()].concat();
    assert_eq!(blood::roster(3, &roster, vault.as_bytes()).unwrap(), pinned("roster").into_bytes());
    println!("response, finish, code, sent there, sent back, roster: 6 pins reproduced by Blood");
}
