//! Writes ../words.blood and ../common.blood: the word lists of vulti-core's
//! genpass.rs and health.rs, and ../table.blood: every word of both as a
//! number, in a hash table without collisions. Data only.
//!
//!   rustc --edition 2021 -O -o /tmp/health-data data.rs
//!   /tmp/health-data <vulti-core/src/words> <blood/health>

fn main() {
    let args: Vec<String> = std::env::args().collect();
    for (from, to, name, doc) in [
        ("bip39-english.txt", "words.blood", "health.genpass\n\nconst WORDS", "BIP-39 English list"),
        ("common.txt", "common.blood", "health\n\nconst COMMON", "common passwords, names and words"),
    ] {
        let words = std::fs::read_to_string(format!("{}/{from}", args[1])).unwrap();
        let words: Vec<&str> = words.lines().filter(|w| !w.is_empty()).collect();
        let out = format!(
            "// The {doc}, from vulti-core's words/{from}.\n\
             // Written by tools/data.rs. Data only.\nnamespace {name}: str = r#\"{}\"#\n",
            words.join("\n")
        );
        std::fs::write(format!("{}/{to}", args[2]), out).unwrap();
    }
    table(&args[1], &args[2]);
}

/// A word as a number: its letters the digits of base 27, `a` 1 to `z` 26.
/// The longest word has 13 letters, and 27^13 is under 2^62.
fn number(word: &str) -> u64 {
    assert!(word.len() <= 13 && word.bytes().all(|b| b.is_ascii_lowercase()));
    word.bytes().fold(0, |n, b| n * 27 + (b - b'a' + 1) as u64)
}

/// The slot of a number, as health.blood's `listed` finds it: the shift of its
/// bucket (the top 10 bits of `h`) added to 12 bits of `h`.
fn slot(h: u64, shift: u16) -> usize {
    ((h >> 24) as usize + shift as usize) & 4095
}

/// The slots and the shifts for `mix`, unless some bucket finds no shift.
/// Buckets with the most words first, each gets the first that puts its words
/// into empty slots.
fn place(all: &[(u64, u64)], mix: u64) -> Option<(Vec<u64>, Vec<u16>)> {
    let mut buckets: Vec<(usize, Vec<(u64, u64)>)> = (0..1024).map(|b| (b, vec![])).collect();
    for w in all {
        buckets[(w.0.wrapping_mul(mix) >> 54) as usize].1.push(*w);
    }
    buckets.sort_by_key(|(b, words)| (std::cmp::Reverse(words.len()), *b));
    let (mut slots, mut shifts) = (vec![0u64; 4096], vec![0u16; 1024]);
    for (b, words) in buckets {
        let at = |s: u16| words.iter().map(move |w| slot(w.0.wrapping_mul(mix), s));
        let shift = (0..4096).find(|s| {
            let mut at: Vec<usize> = at(*s).collect();
            let n = at.len();
            at.sort_unstable();
            at.dedup();
            at.len() == n && at.iter().all(|i| slots[*i] == 0)
        })?;
        for (i, w) in words.iter().map(|w| (slot(w.0.wrapping_mul(mix), shift), w)) {
            slots[i] = w.0 * 2 + w.1;
        }
        shifts[b] = shift;
    }
    Some((slots, shifts))
}

fn table(from: &str, to: &str) {
    let read = |f: &str| std::fs::read_to_string(format!("{from}/{f}")).unwrap();
    let mut all: Vec<(u64, u64)> = Vec::new();
    for (list, f) in [(0, "bip39-english.txt"), (1, "common.txt")] {
        for w in read(f).lines().filter(|w| !w.is_empty()) {
            // A word of both lists is one of the first.
            if !all.iter().any(|(n, _)| *n == number(w)) {
                all.push((number(w), list));
            }
        }
    }
    let (mix, (slots, shifts)) = (0u64..)
        .map(|k| 0x9e37_79b9_7f4a_7c15u64.wrapping_mul(2 * k + 1))
        .find_map(|mix| Some((mix, place(&all, mix)?)))
        .unwrap();
    let mut out = String::from(
        "// The words of words.blood and common.blood as numbers, for `listed` in\n\
         // health.blood. Written by tools/data.rs. Data only.\nnamespace health\n\n\
         /// Twice a word's number, and 1 more for one of `COMMON` alone. 0: none.\n",
    );
    let lines = |v: Vec<String>, n: usize| -> String {
        v.chunks(n).map(|c| format!("    {},\n", c.join(", "))).collect()
    };
    out += &format!("const WORD_SLOTS: [u64; 4096] = [\n{}]\n\n", lines(slots.iter().map(u64::to_string).collect(), 6));
    out += &format!("/// A number times this gives its bucket and its place.\nconst WORD_MIX: u64 = {mix}\n\n");
    out += "/// What each bucket adds to its words' places.\n";
    out += &format!("const WORD_SHIFTS: [u16; 1024] = [\n{}]\n", lines(shifts.iter().map(u16::to_string).collect(), 16));
    std::fs::write(format!("{to}/table.blood"), out).unwrap();
}
