//! The pins of blood/vault3/vault3_tests.blood, from the core's vault3.rs:
//! `VK3_PRINT=1` prints them; without it they are looked for in that file.
use vk3_vault3::*;

fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| {
        (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b)
    });
    format!("0x{:016x}, 0x{:016x}", (h >> 64) as u64, h as u64)
}

fn fixed(seed: u64, n: usize) -> Vec<u8> {
    let mut s = seed;
    let mut next = || {
        s = s.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = s;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    };
    (0..n / 8).flat_map(|_| next().to_le_bytes()).collect()
}

#[test]
fn the_blood_tests_pin_what_the_core_gives() {
    let m = [0x17u8; 32];
    let mut k = [0u8; 32];
    k[31] = 9;
    let d = rust::keys(Some(&m), &[], &[], 0).0.unwrap();
    let decoy = rust::keys(Some(&m), &[], &k, 1).0.unwrap();
    let random = rust::keys(None, &fixed(3, 32), &[], 0).0.unwrap();
    let wrapped = rust::wrap(&m, &rust::base(&[0x42; 48]), &k, &fixed(4, 48 * 4)).0.unwrap();
    let pins = [
        ("AUTHOR", &d[80..112]), ("CODES", &d[112..144]), ("RETIRE_EC", &d[..48]), ("RETIRE_PQ", &d[48..80]),
        ("ENTRY", &d[209..1442]), ("PUBLIC_EC", &d[1442..1491]), ("PUBLIC_PQ", &d[1491..]), ("DECOY", &decoy[144..176]),
        ("RANDOM", &random[144..176]), ("WRAPPED", &wrapped[..]),
    ];
    if std::env::var_os("VK3_PRINT").is_some() {
        for (n, b) in &pins {
            println!("PIN {n} {}", fnv(b));
        }
        return;
    }
    let text = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../../blood/vault3/vault3_tests.blood")).unwrap();
    for (n, b) in &pins {
        assert!(text.contains(&fnv(b)), "{n}");
    }
}
