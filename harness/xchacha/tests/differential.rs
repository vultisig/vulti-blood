//! blood/xchacha against the Rust crates on random cases. Every case comes
//! from (VX_SEED, its number) alone, so a failure replays:
//!     VX_SEED=<seed> VX_FIRST=<case> VX_CASES=1 cargo test --offline --release --test differential
//!
//! Per case:
//!   seal      Blood seals; the bytes are Rust's bytes; Rust opens them.
//!   open      Rust seals; Blood opens to the plaintext.
//!   refuse    Rust-sealed with one random bit flipped (in the nonce, the
//!             ciphertext or the tag; every 4th case in the key or the aad
//!             instead): Blood answers DECRYPT and its room is all zero.
//!             Rust refuses the same bytes.
//!   hchacha   HChaCha20 of a random key and nonce.
//!   hkdf      HKDF-SHA256 of random salt (often none), ikm, info, length.

use vx_xchacha::{blood, rust, Rng, DECRYPT};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

const EDGES: [u64; 30] = [
    0, 1, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 191, 192, 193, 255, 256, 257, 511, 512, 513,
    1023, 1024, 1025, 4095, 4096, 4097, 5000,
];

#[derive(Default)]
struct Count {
    seal: u64,
    open: u64,
    refuse: u64,
    hchacha: u64,
    hkdf: u64,
    bytes: u64,
    flips_nonce: u64,
    flips_body: u64,
    flips_tag: u64,
    flips_key: u64,
    flips_aad: u64,
    empty_plain: u64,
    empty_aad: u64,
    no_salt: u64,
}

#[test]
fn blood_matches_rust_on_random_cases() {
    let seed = env("VX_SEED", 0x5658_2d58_4368_6132);
    let first = env("VX_FIRST", 0);
    let cases = env("VX_CASES", 200_000);
    // The first 50 are listed; all are counted.
    let mut bad: Vec<String> = Vec::new();
    let mut mismatches = 0u64;
    let mut c = Count::default();
    let mut note = |i: u64, what: &str, detail: String| {
        mismatches += 1;
        if bad.len() < 50 {
            bad.push(format!("case {i} (VX_SEED={seed:#x} VX_FIRST={i} VX_CASES=1): {what}: {detail}"));
        }
    };
    // Sized for the longest case; reused, and refilled before each use.
    let mut sealed_b = vec![0u8; 5040];
    let mut sealed_r = vec![0u8; 5040];
    let mut room = vec![0u8; 5000];
    let mut room2 = vec![0u8; 5000];

    for i in first..first + cases {
        let mut rng = Rng::for_case(seed, i);
        let key: [u8; 32] = rng.bytes(32).try_into().unwrap();
        let nonce: [u8; 24] = rng.bytes(24).try_into().unwrap();
        let aad_len = if rng.upto(15) == 0 { [0, 1, 16, 300][rng.upto(3) as usize] } else { rng.upto(300) } as usize;
        let n = if rng.upto(7) == 0 { EDGES[rng.upto(29) as usize] } else { rng.upto(5000) } as usize;
        let aad = rng.bytes(aad_len);
        let plain = rng.bytes(n);
        c.bytes += n as u64;
        c.empty_plain += (n == 0) as u64;
        c.empty_aad += (aad_len == 0) as u64;

        // seal: Blood's bytes are Rust's, and Rust opens them.
        sealed_b[..n + 40].fill(0x5a);
        let got = blood::seal(&key, &nonce, &aad, &plain, &mut sealed_b[..n + 40]);
        rust::seal(&key, &nonce, &aad, &plain, &mut sealed_r);
        if got != (n + 40) as i64 {
            note(i, "seal", format!("blood answered {got} for {n} bytes (trap {})", blood::last_trap()));
        } else if sealed_b[..n + 40] != sealed_r[..n + 40] {
            let at = (0..n + 40).find(|&j| sealed_b[j] != sealed_r[j]).unwrap();
            note(i, "seal", format!("bytes differ first at {at} of {} (aad {aad_len})", n + 40));
        } else {
            room2[..n].fill(0xa5);
            if !rust::open(&key, &aad, &sealed_b[..n + 40], &mut room2) || room2[..n] != plain[..] {
                note(i, "seal", "rust does not open what blood sealed".into());
            }
        }
        c.seal += 1;

        // open: Blood opens what Rust sealed.
        room[..n].fill(0xa5);
        let got = blood::open(&key, &aad, &sealed_r[..n + 40], &mut room[..n]);
        if got != n as i64 {
            note(i, "open", format!("blood answered {got} for {n} bytes (trap {})", blood::last_trap()));
        } else if room[..n] != plain[..] {
            note(i, "open", "blood opened to other bytes".into());
        }
        c.open += 1;

        // refuse: one bit of what Rust sealed, or of the key or the aad.
        let mut key2 = key;
        let mut aad2 = aad.clone();
        let which = rng.upto(3);
        if which == 0 && (aad_len > 0 || rng.upto(1) == 0) {
            if aad_len > 0 && rng.upto(1) == 0 {
                let bit = rng.upto(aad_len as u64 * 8 - 1) as usize;
                aad2[bit / 8] ^= 1 << (bit % 8);
                c.flips_aad += 1;
            } else {
                let bit = rng.upto(255) as usize;
                key2[bit / 8] ^= 1 << (bit % 8);
                c.flips_key += 1;
            }
        } else {
            let bit = rng.upto((n as u64 + 40) * 8 - 1) as usize;
            sealed_r[bit / 8] ^= 1 << (bit % 8);
            match bit / 8 {
                b if b < 24 => c.flips_nonce += 1,
                b if b < 24 + n => c.flips_body += 1,
                _ => c.flips_tag += 1,
            }
        }
        room[..n].fill(0xa5);
        let got = blood::open(&key2, &aad2, &sealed_r[..n + 40], &mut room[..n]);
        if got != DECRYPT {
            note(i, "refuse", format!("blood answered {got} to a flipped bit (trap {})", blood::last_trap()));
        } else if room[..n].iter().any(|&x| x != 0) {
            note(i, "refuse", "blood refused but left bytes in the room".into());
        }
        if rust::open(&key2, &aad2, &sealed_r[..n + 40], &mut room2) {
            note(i, "refuse", "rust accepted the flipped bit: the case is wrong".into());
        }
        c.refuse += 1;

        // hchacha
        let hn: [u8; 16] = rng.bytes(16).try_into().unwrap();
        let (mut hr, mut hb) = ([0u8; 32], [0xa5u8; 32]);
        rust::hchacha20(&key, &hn, &mut hr);
        let got = blood::hchacha20(&key, &hn, &mut hb);
        if got != 32 || hr != hb {
            note(i, "hchacha", format!("blood answered {got}; equal: {}", hr == hb));
        }
        c.hchacha += 1;

        // hkdf
        let salt_len = if rng.upto(2) == 0 { 0 } else { rng.upto(80) } as usize;
        c.no_salt += (salt_len == 0) as u64;
        let salt = rng.bytes(salt_len);
        let ikm_len = rng.upto(200) as usize;
        let ikm = rng.bytes(ikm_len);
        let info_len = rng.upto(120) as usize;
        let info = rng.bytes(info_len);
        let out_len = match rng.upto(31) {
            0 => rng.upto(8160),
            1 => [0, 1, 31, 32, 33, 64, 8160][rng.upto(6) as usize],
            _ => rng.upto(100),
        } as usize;
        let (mut kr, mut kb) = (vec![0u8; out_len], vec![0xa5u8; out_len]);
        let ok = rust::hkdf(&salt, &ikm, &info, &mut kr);
        let got = blood::hkdf(&salt, &ikm, &info, &mut kb);
        if !ok || got != out_len as i64 || kr != kb {
            note(i, "hkdf", format!(
                "rust ok {ok}, blood answered {got}, equal {} (salt {salt_len}, ikm {ikm_len}, info {info_len}, out {out_len})",
                kr == kb));
        }
        c.hkdf += 1;
    }

    println!("seed {seed:#x}, cases {first}..{}", first + cases);
    println!("  seal    (blood seals, bytes equal rust's, rust opens)  {}", c.seal);
    println!("  open    (rust seals, blood opens)                       {}", c.open);
    println!("  refuse  (one bit flipped, blood refuses, room zero)    {}", c.refuse);
    println!("          bit in nonce {} / ciphertext {} / tag {} / key {} / aad {}",
             c.flips_nonce, c.flips_body, c.flips_tag, c.flips_key, c.flips_aad);
    println!("  hchacha {}", c.hchacha);
    println!("  hkdf    {} (no salt: {})", c.hkdf, c.no_salt);
    println!("  plaintext bytes {}, empty plaintexts {}, empty aads {}", c.bytes, c.empty_plain, c.empty_aad);
    println!("  comparisons {}, mismatches {}", c.seal + c.open + c.refuse + c.hchacha + c.hkdf, mismatches);
    for b in &bad {
        println!("  MISMATCH {b}");
    }
    assert!(mismatches == 0, "{mismatches} mismatches");
}
