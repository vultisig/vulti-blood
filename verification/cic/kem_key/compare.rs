use vb_mlkem::{blood, reference::{self, Flavor}, EK_LEN};

fn check(ek: &[u8; EK_LEN], expected: bool) {
    assert_eq!(reference::check_ek(Flavor::Portable, ek), expected);
    assert_eq!(blood::check_ek(ek), expected);
}
fn main() {
    assert_eq!(blood::sizes()[1] as usize, EK_LEN);
    let mut ek = [0u8; EK_LEN];
    let mut n = 0;
    for lane in 0..768 {
        let i = (lane / 2) * 3;
        for value in 0..4096u32 {
            let pair = (value << (12 * (lane % 2))) | (3328 << (12 * (1 - lane % 2)));
            ek[i..i+3].copy_from_slice(&pair.to_le_bytes()[..3]);
            check(&ek, value < 3329);
            n += 1;
        }
        ek[i..i+3].fill(0);
    }
    println!("Both native validators matched the expected result for {n} keys (4096 values at each of 768 lanes, partner 3328).");
    for j in 1152..1184 {
        for s in 0..=255 {
            ek[j] = s;
            check(&ek, true);
        }
    }
    ek[..1152].fill(255);
    check(&ek,false);
    for j in 1152..1184 {
        for s in 0..=255 {
            ek[j] = s;
            check(&ek,false);
        }
    }
    println!("Both matched for 16384 seed-byte cases with accepted and rejected prefixes, plus an all-ones prefix.");
    for n in 0..=2368 {
        assert_eq!(blood::check_ek(&vec![0u8;n]), n == 1184);
    }
    println!("Blood length check matched for 2369 all-zero lengths (0 through 2368).");
}
