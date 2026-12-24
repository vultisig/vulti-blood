//! health.rs's `estimate_bits` and what it calls, copied from vulti-core at
//! the pin because it is private there: unchanged apart from visibility,
//! the imports, and `genpass::word_list` (also private), copied below.

use std::collections::HashSet;
use std::sync::OnceLock;

mod genpass {
    const WORDS: &str = include_str!("bip39-english.txt");

    pub(crate) fn word_list() -> Vec<&'static str> {
        WORDS.lines().filter(|w| !w.is_empty()).collect()
    }
}

fn bip39() -> &'static HashSet<&'static str> {
    static S: OnceLock<HashSet<&'static str>> = OnceLock::new();
    S.get_or_init(|| genpass::word_list().into_iter().collect())
}

/// The very first passwords and words any attacker tries (beyond the BIP-39
/// list, which already holds many common English words). Counted as if from
/// a list of [`COMMON_SIZE`], so a password made of them is weak.
const COMMON: &[&str] = &[
    "password",
    "passwd",
    "pass",
    "qwerty",
    "qwertz",
    "azerty",
    "asdf",
    "asdfgh",
    "zxcvbn",
    "qazwsx",
    "letmein",
    "welcome",
    "admin",
    "administrator",
    "root",
    "login",
    "iloveyou",
    "love",
    "monkey",
    "dragon",
    "sunshine",
    "princess",
    "football",
    "baseball",
    "soccer",
    "hockey",
    "shadow",
    "master",
    "superman",
    "batman",
    "trustno",
    "starwars",
    "hello",
    "freedom",
    "whatever",
    "secret",
    "summer",
    "winter",
    "spring",
    "autumn",
    "michael",
    "jennifer",
    "jordan",
    "hunter",
    "ranger",
    "buster",
    "charlie",
    "thomas",
    "robert",
    "daniel",
    "jessica",
    "ashley",
    "michelle",
    "nicole",
    "matthew",
    "andrew",
    "joshua",
    "pepper",
    "ginger",
    "cookie",
    "cheese",
    "chocolate",
    "flower",
    "killer",
    "computer",
    "internet",
    "google",
    "apple",
    "facebook",
    "samsung",
    "changeme",
    "default",
    "guest",
    "test",
    "user",
    "temp",
    "abc",
    "qwe",
    "zaq",
    "mypass",
    "mypassword",
    "passpass",
    "access",
    "money",
    "bailey",
    "maggie",
    "tigger",
    "purple",
    "orange",
    "yankees",
    "lakers",
    "liverpool",
    "arsenal",
    "chelsea",
    "barcelona",
    "madrid",
    "london",
    "paris",
    "berlin",
    "january",
    "february",
    "march",
    "april",
    "june",
    "july",
    "august",
    "september",
    "october",
    "november",
    "december",
    "monday",
    "friday",
    "sunday",
    "angel",
    "baby",
    "family",
    "forever",
    "lovely",
    "babygirl",
    "pokemon",
    "minecraft",
    "fortnite",
    "matrix",
    "ninja",
    "mustang",
    "ferrari",
    "porsche",
    "harley",
];
const COMMON_SIZE: f64 = 10_000.0;

fn common() -> &'static HashSet<&'static str> {
    static S: OnceLock<HashSet<&'static str>> = OnceLock::new();
    S.get_or_init(|| COMMON.iter().copied().collect())
}

const KEYBOARD_ROWS: &[&str] = &[
    "1234567890",
    "qwertyuiop",
    "asdfghjkl",
    "zxcvbnm",
    "qwertzuiop",
    "azertyuiop",
];

fn class_bits(c: char) -> f64 {
    match c {
        'a'..='z' | 'A'..='Z' => 26f64.log2(),
        '0'..='9' => 10f64.log2(),
        c if c.is_ascii() => 33f64.log2(),
        _ => 100f64.log2(),
    }
}

fn unleet(c: char) -> char {
    match c {
        '0' => 'o',
        '1' | '!' => 'i',
        '3' => 'e',
        '4' | '@' => 'a',
        '5' | '$' => 's',
        '7' => 't',
        '8' => 'b',
        c => c.to_ascii_lowercase(),
    }
}

/// A capital first letter and no other: "Password", "Ölkanne". By
/// character, not by byte: the first letter may be longer than one byte.
fn capitalised(piece: &[char]) -> bool {
    let rest: String = piece[1..].iter().collect();
    piece[0].is_uppercase() && rest == rest.to_lowercase()
}

/// Longer than any row in `KEYBOARD_ROWS`.
const KEYBOARD_ROW_MAX: usize = 32;

/// Bits of the cheapest way to build `pw` from the pieces above.
pub fn estimate_bits(pw: &str) -> f64 {
    let chars: Vec<char> = pw.chars().collect();
    let n = chars.len();
    if n == 0 {
        return 0.0;
    }
    let mut best = vec![f64::INFINITY; n + 1];
    best[0] = 0.0;
    for i in 0..n {
        let here = best[i];
        if !here.is_finite() {
            continue;
        }
        let mut relax = |j: usize, bits: f64| {
            if here + bits < best[j] {
                best[j] = here + bits;
            }
        };
        // One character on its own.
        relax(i + 1, class_bits(chars[i]));
        // A word: lowercase, capitalised, all capitals, or with digits for letters.
        for j in (i + 3)..=n.min(i + 14) {
            let piece: String = chars[i..j].iter().collect();
            let lower = piece.to_lowercase();
            let plain: String = chars[i..j].iter().map(|&c| unleet(c)).collect();
            let case_bits = if piece == lower {
                0.0
            } else if capitalised(&chars[i..j]) || piece == piece.to_uppercase() {
                1.0
            } else {
                (j - i) as f64
            };
            let leet_bits = if plain != lower { 2.0 } else { 0.0 };
            let list_bits = if bip39().contains(lower.as_str()) {
                Some(2048f64.log2())
            } else if common().contains(lower.as_str()) {
                Some(COMMON_SIZE.log2())
            } else if bip39().contains(plain.as_str()) {
                Some(2048f64.log2() + leet_bits)
            } else if common().contains(plain.as_str()) {
                Some(COMMON_SIZE.log2() + leet_bits)
            } else {
                None
            };
            if let Some(b) = list_bits {
                relax(j, b + case_bits);
            }
            // A year, 1900 to 2099.
            if j - i == 4
                && (lower.starts_with("19") || lower.starts_with("20"))
                && lower.bytes().all(|c| c.is_ascii_digit())
            {
                relax(j, 200f64.log2());
            }
        }
        // A run of one character, or a sequence up or down (abcd, 4321), or
        // a stretch of a keyboard row.
        let mut j = i + 1;
        while j < n && chars[j] == chars[i] {
            j += 1;
        }
        for k in (i + 3)..=j {
            relax(k, class_bits(chars[i]) + ((k - i) as f64).log2());
        }
        for step in [1i32, -1] {
            let mut j = i + 1;
            while j < n
                && chars[j].is_ascii_alphanumeric()
                && chars[j - 1].is_ascii_alphanumeric()
                && chars[j].to_ascii_lowercase() as i32 - chars[j - 1].to_ascii_lowercase() as i32
                    == step
            {
                j += 1;
            }
            for k in (i + 3)..=j {
                relax(k, class_bits(chars[i]) + 1.0 + ((k - i) as f64).log2());
            }
        }
        // No longer than a keyboard row: all a run can match.
        let lower_rest: String = chars[i..n.min(i + KEYBOARD_ROW_MAX)]
            .iter()
            .collect::<String>()
            .to_lowercase();
        for row in KEYBOARD_ROWS {
            for (a, _) in row.char_indices() {
                let mut len = 0;
                for (x, y) in row[a..].chars().zip(lower_rest.chars()) {
                    if x != y {
                        break;
                    }
                    len += 1;
                }
                for k in 3..=len {
                    relax(i + k, 6.0 + (k as f64).log2());
                }
            }
        }
    }
    best[n]
}
