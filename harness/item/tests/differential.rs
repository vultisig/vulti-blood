//! The Blood library against the reference on fresh random cases
//! (`VB_DIFF_CASES`, default 5,000; `VB_DIFF_SEED`, default 1), and on
//! every Unicode character where Rust's text functions tell them apart.

use vb_item::{blood::BloodSeam, gen, reference::RustRef, tally::Tally, ItemOps};
use vb_kit::Rng;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect("a number"))
}

fn compare(t: &mut Tally, blood: &BloodSeam, label: &str, op: &str, i: usize, args: &[&[u8]]) -> bool {
    let (want, got) = (RustRef.run(op, args), blood.run(op, args));
    t.case(label, i, want.as_deref(), got.as_deref(), blood.lib.take_trap().as_ref());
    want.is_some()
}

#[test]
fn blood_agrees_on_random_cases() {
    let Some(blood) = BloodSeam::load_or_skip() else { return };
    let (n, seed) = (env("VB_DIFF_CASES", 5_000), env("VB_DIFF_SEED", 1));
    let mut rng = Rng::new(seed);
    let (mut t, mut some) = (Tally::new(), 0);
    for i in 0..n as usize {
        let c = gen::random_case(&mut rng);
        let a: Vec<&[u8]> = c.args.iter().map(Vec::as_slice).collect();
        some += compare(&mut t, &blood, c.op, c.op, i, &a) as usize;
    }
    println!("{n} random cases, seed {seed}, {some} with a result:\n{}", t.report());
    t.assert_clean();
}

/// Lower-casing, alone and beside a "Σ" (whose lower case depends on its
/// neighbours), and trimming, for all 1,112,064 characters.
#[test]
fn blood_agrees_on_every_character() {
    let Some(blood) = BloodSeam::load_or_skip() else { return };
    let mut t = Tally::new();
    let all: Vec<char> = (0..=0x10_FFFFu32).filter_map(char::from_u32).collect();
    assert_eq!(all.len(), 1_112_064);
    for (i, chunk) in all.chunks(512).enumerate() {
        let mut title = String::new();
        for c in chunk {
            // The space is neither cased nor ignorable: each group is alone.
            title += &format!("{c} aΣ{c}b aΣ{c} a{c}Σ {c}Σ ");
        }
        let j = gen::plain("x", &title, &[]);
        compare(&mut t, &blood, "lower-case, 512 characters each", "search_text", i, &[j.as_bytes()]);
    }
    for (i, c) in all.iter().enumerate() {
        // One title is trimmed at both ends, one name is split in words.
        let j = gen::plain("identity", &format!("{c}{c}"), &[("name", &format!("a{c}b"))]);
        compare(&mut t, &blood, "trim and split", "display_title", i, &[j.as_bytes()]);
        compare(&mut t, &blood, "words", "id_name", i, &[j.as_bytes()]);
    }
    println!("every character:\n{}", t.report());
    t.assert_clean();
}

/// A field asked for among many (over 16, where Blood halves) whose keys are
/// alike: the same first bytes, lengths about eight, zeros in them.
#[test]
fn blood_finds_a_key_among_many_like_it() {
    let Some(blood) = BloodSeam::load_or_skip() else { return };
    let mut rng = Rng::new(env("VB_DIFF_SEED", 1));
    let mut t = Tally::new();
    let key = |rng: &mut Rng| -> String {
        let n = rng.bytes(1)[0] % 12;
        let same = rng.bytes(1)[0] % 6;
        (0..n).map(|i| if i < same { 'a' } else { ['a', 'b', '\0', 'é', 'p'][rng.bytes(1)[0] as usize % 5] }).collect()
    };
    for i in 0..(env("VB_DIFF_CASES", 5_000) / 10) as usize {
        let count = 10 + rng.bytes(1)[0] as usize % 50;
        let fields: Vec<(String, String)> = (0..count).map(|k| (key(&mut rng), k.to_string())).collect();
        let fields: Vec<(&str, &str)> = fields.iter().map(|(a, b)| (a.as_str(), b.as_str())).collect();
        let j = gen::plain("identity", "", &fields);
        for (k, _) in &fields {
            compare(&mut t, &blood, "a key that is there", "field", i, &[j.as_bytes(), k.as_bytes()]);
        }
        for _ in 0..5 {
            compare(&mut t, &blood, "any key", "field", i, &[j.as_bytes(), key(&mut rng).as_bytes()]);
        }
        let mut ids = vb_kit::Frame::new();
        ids.count(1).str("p1");
        compare(&mut t, &blood, "photos put among them", "with_photos", i, &[j.as_bytes(), &ids.into_vec()]);
    }
    println!("{}", t.report());
    t.assert_clean();
}
