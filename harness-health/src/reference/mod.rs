//! health.rs's `estimate_bits` and what it calls, copied from vulti-core at
//! the pin because it is private there: unchanged apart from visibility,
//! the imports, and `genpass::word_list` (also private), copied below.
#![allow(dead_code)]

use std::collections::HashSet;
use std::sync::OnceLock;
use vulti_core::vault::Entry;
use zeroize::Zeroizing;

pub mod before;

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

/// The first passwords, names and words any attacker tries (beyond the
/// BIP-39 list, which already holds many common English words). Counted as if
/// from a list of [`COMMON_SIZE`], so a password made of one is weak.
const COMMON: &str = include_str!("common.txt");
const COMMON_SIZE: u32 = 10_000;

fn common() -> &'static HashSet<&'static str> {
    static S: OnceLock<HashSet<&'static str>> = OnceLock::new();
    S.get_or_init(|| COMMON.lines().collect())
}

// The devices of a vault must agree on what is weak, and `f64::log2` and
// `powf` are the platform's own: their last place differs from one to the
// next, and from a debug build to a release one. So bits are counted in
// whole 2^-20ths, and only `+`, `*` and `/`, the same everywhere, turn them
// into seconds.

/// One bit.
pub const BIT: u64 = 1 << 20;

/// log2 of `n` (not 0), rounded up, so that what takes exactly a second
/// is not "under a second".
const fn log2(n: u32) -> u64 {
    let whole = n.ilog2();
    let mut bits = whole as u64;
    // What is left, from 1 to 2, in 2^-31ths: squared, it says the next bit.
    let mut x = (n as u64) << (31 - whole);
    let mut place = BIT;
    while place > 1 {
        place /= 2;
        x = (x * x) >> 31;
        bits *= 2;
        if x >> 32 == 1 {
            x /= 2;
            bits += 1;
        }
    }
    bits + !n.is_power_of_two() as u64
}

/// 2 to the power of `bits`.
pub fn exp2(bits: u64) -> f64 {
    // The series of e^x, x under 0.7: the 18th term is below the last place.
    let x = (bits % BIT) as f64 / BIT as f64 * std::f64::consts::LN_2;
    let (mut sum, mut term) = (1.0, 1.0);
    for k in 1..=18 {
        term = term * x / f64::from(k);
        sum += term;
    }
    // More than 2^1000 guesses are as good as that.
    for _ in 0..(bits / BIT).min(1000) {
        sum *= 2.0;
    }
    sum
}

fn class_bits(c: char) -> u64 {
    match c {
        'a'..='z' | 'A'..='Z' => log2(26),
        '0'..='9' => log2(10),
        c if c.is_ascii() => log2(33),
        _ => log2(100),
    }
}

/// A piece of a password, in ASCII: no longer than any word in the lists.
#[derive(Default)]
struct Word {
    bytes: Zeroizing<[u8; MAX_WORD]>,
    len: usize,
}

const MAX_WORD: usize = 14;

impl Word {
    fn push(&mut self, b: u8) -> Option<()> {
        *self.bytes.get_mut(self.len)? = b;
        self.len += 1;
        Some(())
    }

    fn text(&self) -> &str {
        std::str::from_utf8(&self.bytes[..self.len]).unwrap_or("")
    }

    fn backwards(&self) -> Word {
        let mut w = Word {
            bytes: self.bytes.clone(),
            len: self.len,
        };
        w.bytes[..self.len].reverse();
        w
    }

    /// Bits for picking it from the lists, if it is there.
    fn listed(&self) -> Option<u64> {
        if bip39().contains(self.text()) {
            Some(log2(2048))
        } else if common().contains(self.text()) {
            Some(log2(COMMON_SIZE))
        } else {
            None
        }
    }
}

/// The letter a digit or sign stands for in a word. `one`: what `1`, `!` and
/// `|` are, an `i` or an `l`. `c` is lowercase.
fn unleet(c: char, one: char) -> char {
    match c {
        '0' => 'o',
        '1' | '!' | '|' => one,
        '2' => 'z',
        '3' => 'e',
        '4' | '@' => 'a',
        '5' | '$' => 's',
        '6' | '9' => 'g',
        '7' | '+' => 't',
        '8' => 'b',
        '(' => 'c',
        c => c,
    }
}

/// How a word can be written: as it is, or with digits for letters.
const WRITINGS: [(Option<char>, u64); 3] = [(None, 0), (Some('i'), 2 * BIT), (Some('l'), 2 * BIT)];

/// `c` (lowercase) in one of the [`WRITINGS`].
fn read(c: char, one: Option<char>) -> char {
    one.map_or(c, |one| unleet(c, one))
}

/// Bits for the capitals of a word: none, the first letter or all of them
/// are what anyone tries.
fn case_bits(word: &[char]) -> u64 {
    let upper = word.iter().filter(|c| c.is_ascii_uppercase()).count();
    let lower = word.iter().any(|c| c.is_ascii_lowercase());
    if upper == 0 {
        0
    } else if !lower || (upper == 1 && word[0].is_ascii_uppercase()) {
        BIT
    } else {
        word.len() as u64 * BIT
    }
}

/// The keys of a US, a German and a French keyboard, without and with shift:
/// four rows each. A key's neighbours are those beside it, and in the row
/// below the one at the same place and the one before.
const KEYBOARDS: [[&str; 4]; 6] = [
    ["1234567890-=", "qwertyuiop[]", "asdfghjkl;'", "zxcvbnm,./"],
    ["!@#$%^&*()_+", "qwertyuiop{}", "asdfghjkl:\"", "zxcvbnm<>?"],
    ["1234567890", "qwertzuiop", "asdfghjkl", "yxcvbnm,.-"],
    ["!\"\u{A7}$%&/()=", "qwertzuiop", "asdfghjkl", "yxcvbnm;:_"],
    ["1234567890", "azertyuiop", "qsdfghjklm", "wxcvbn?./"],
    [
        "&\u{E9}\"'(-\u{E8}_\u{E7}\u{E0}",
        "azertyuiop",
        "qsdfghjklm",
        "wxcvbn,;:!",
    ],
];

/// Row and place of `c` (lowercase) on a keyboard.
fn key(keyboard: usize, c: char) -> Option<(i32, i32)> {
    let find = |rows: &[&str; 4]| {
        rows.iter().enumerate().find_map(|(row, keys)| {
            let place = keys.chars().position(|k| k == c)?;
            Some((row as i32, place as i32))
        })
    };
    find(&KEYBOARDS[2 * keyboard]).or_else(|| find(&KEYBOARDS[2 * keyboard + 1]))
}

/// A walk from key to neighbouring key, from the start of `keys`, which are
/// those of `text`: `found` gets each length it can have, and its bits. A
/// zigzag (`1q2w3e`) turns once: a step like the one two before is none. A
/// short walk that turns is left out: too many words are one ("were").
fn walks(text: &[char], keys: &[Option<(i32, i32)>], mut found: impl FnMut(usize, u64)) {
    let (mut turns, mut digit, mut sign) = (0, false, false);
    let mut before = [None; 2];
    for (i, pair) in keys.windows(2).enumerate() {
        let [Some(a), Some(b)] = pair else { return };
        let step = (b.0 - a.0, b.1 - a.1);
        if !matches!(step, (0, 1 | -1) | (1, 0 | -1) | (-1, 0 | 1)) {
            return;
        }
        turns += (i > 0 && !before.contains(&Some(step))) as u64;
        before = [Some(step), before[0]];
        let len = i + 2;
        for c in if i == 0 {
            &text[..2]
        } else {
            &text[len - 1..len]
        } {
            digit |= c.is_ascii_digit();
            sign |= c.is_ascii_punctuation();
        }
        if len >= if turns == 0 { 3 } else { 5 } {
            // Where shift went down is one more thing to guess (`567*`).
            let shift = (digit && sign) as u64 * BIT;
            found(
                len,
                6 * BIT + log2(len as u32) + turns * 5 * BIT / 2 + shift,
            );
        }
    }
}

/// The dates that start `text`: day, month and year in the three usual
/// orders, the year 1900 to 2099 or its last two digits, with one separator
/// or none. `found` gets the length and the bits: a day of 200 or 100 years,
/// and two for the way it is written.
fn dates(text: &[char], mut found: impl FnMut(usize, u64)) {
    for order in ["dmy", "mdy", "ymd"] {
        for (year, days) in [(4, 366 * 200), (2, 366 * 100)] {
            if let Some(len) = date(text, order, year) {
                found(len, log2(days) + 2 * BIT);
            }
        }
    }
}

fn date(text: &[char], order: &str, year: usize) -> Option<usize> {
    let mut at = 0;
    let mut separator = None;
    for (i, part) in order.chars().enumerate() {
        if i == 1 {
            separator = text.get(at).filter(|c| "./- _".contains(**c));
        }
        if i > 0 && separator.is_some() {
            if text.get(at) != separator {
                return None;
            }
            at += 1;
        }
        let max = if part == 'y' { year } else { 2 };
        let digits = text[at..].iter().take(max);
        let digits = digits.map_while(|c| c.to_digit(10));
        let (len, n) = digits.fold((0, 0), |(len, n), d| (len + 1, n * 10 + d));
        let ok = match part {
            'y' => len == year && (year == 2 || (1900..2100).contains(&n)),
            'm' => (1..=12).contains(&n),
            _ => (1..=31).contains(&n),
        };
        // One digit alone only where a separator shows it is one.
        if !ok || (i > 0 && len == 1 && separator.is_none()) {
            return None;
        }
        at += len;
    }
    Some(at)
}

/// Only this many characters are scored: the work grows with the square of
/// the length, and a login someone else shares can have a password of any.
/// What is weak this far is called weak, whatever follows.
const MAX_SCORED: usize = 256;

/// A login's own words: the parts of its site and username that are in its
/// password, lowercase. The first thing tried against a login.
fn own_words(e: &Entry) -> Vec<String> {
    let host = e.host.split(':').next().unwrap_or("");
    // Not the last label: `com` says nothing. A bare word is all there is.
    let site = host.rsplit_once('.').map_or(host, |(site, _)| site);
    let mut words: Vec<String> = Vec::new();
    let short = |s: &str| s.chars().take(MAX_SCORED).collect::<String>();
    let password: Zeroizing<Vec<char>> = lower(&e.password);
    for text in [short(site), short(&e.username)] {
        for part in text.split(|c: char| c.is_ascii() && !c.is_ascii_alphanumeric()) {
            let part = part.to_ascii_lowercase();
            // `anna1987` is `anna` as well.
            let name = part.trim_end_matches(|c: char| c.is_ascii_digit());
            for word in [part.as_str(), name] {
                let len = word.chars().count();
                if len >= 3
                    && word != "www"
                    && words.len() < 16
                    && !words.iter().any(|w| w == word)
                    && password.windows(len).any(|p| written(p, word).is_some())
                {
                    words.push(word.to_owned());
                }
            }
        }
    }
    words
}

/// The characters scored, ASCII letters lowercase. No other letter's case
/// counts: every device must agree, and Unicode's tables grow.
fn lower(password: &str) -> Zeroizing<Vec<char>> {
    // Its full size at once, so no part is left behind by growing.
    let mut chars = Zeroizing::new(Vec::with_capacity(MAX_SCORED));
    chars.extend(password.chars().take(MAX_SCORED));
    chars.iter_mut().for_each(|c| c.make_ascii_lowercase());
    chars
}

/// Whether `piece` (lowercase) is `word`, perhaps with digits for letters:
/// the bits for that. As long as each other.
fn written(piece: &[char], word: &str) -> Option<u64> {
    WRITINGS
        .iter()
        .find(|(one, _)| {
            piece
                .iter()
                .zip(word.chars())
                .all(|(c, w)| *c == w || read(*c, *one) == w)
        })
        .map(|(_, bits)| *bits)
}

/// Bits of the cheapest way to build `pw` (its first [`MAX_SCORED`]
/// characters) from the pieces the module's documentation lists, in 2^-20ths
/// ([`BIT`]). `own` is what [`own_words`] gives for its login.
pub fn estimate_bits(pw: &str, own: &[String]) -> u64 {
    let low = lower(pw);
    let mut chars = Zeroizing::new(Vec::with_capacity(MAX_SCORED));
    chars.extend(pw.chars().take(MAX_SCORED));
    let n = chars.len();
    let own: Vec<(usize, &str)> = own
        .iter()
        .map(|w| (w.chars().count(), w.as_str()))
        .collect();
    let mut keys = Zeroizing::new(Vec::with_capacity(3 * n));
    for keyboard in 0..3 {
        keys.extend(low.iter().map(|c| key(keyboard, *c)));
    }
    // The least for the characters from each on; filled from the end.
    let mut best = vec![0; n + 1];
    // How far the text from each place on goes on like that from `i` on, as
    // written and with case aside.
    let mut same = vec![0usize; n + 1];
    let mut alike = vec![0usize; n + 1];
    for i in (0..n).rev() {
        let rest = &low[i..];
        // One character on its own.
        let mut least = class_bits(chars[i]) + best[i + 1];
        let mut piece = |len: usize, bits: u64| least = least.min(bits + best[i + len]);

        // A word from the lists; or one backwards, with no digits for letters
        // (`Trap4` is not `apart`).
        for (one, bits) in WRITINGS {
            let mut word = Word::default();
            for (k, c) in rest.iter().enumerate() {
                let c = read(*c, one);
                if !c.is_ascii_lowercase() || word.push(c as u8).is_none() {
                    break;
                }
                if word.len < 3 {
                    continue;
                }
                let bits = bits + case_bits(&chars[i..=i + k]);
                if let Some(b) = word.listed() {
                    piece(k + 1, bits + b);
                } else if one.is_none() {
                    if let Some(b) = word.backwards().listed() {
                        piece(k + 1, bits + b + BIT);
                    }
                }
            }
        }
        // One of the login's own, as if from a list of 32.
        for (len, word) in &own {
            if let Some(bits) = rest.get(..*len).and_then(|p| written(p, word)) {
                piece(*len, 5 * BIT + bits + case_bits(&chars[i..i + len]));
            }
        }

        // A year, 1900 to 2099, or a date.
        if let [a, b, c, d, ..] = rest {
            if matches!((a, b), ('1', '9') | ('2', '0')) && c.is_ascii_digit() && d.is_ascii_digit()
            {
                piece(4, log2(200));
            }
        }
        dates(rest, &mut piece);

        // A run of one character.
        let run = chars[i..].iter().take_while(|c| **c == chars[i]).count();
        for len in 3..=run {
            piece(len, class_bits(chars[i]) + log2(len as u32));
        }
        // A sequence up or down, of single characters (abcd, 4321) or of
        // as many of each (aabbcc, 333222).
        let run = rest.iter().take_while(|c| **c == rest[0]).count();
        for step in [1, -1] {
            let mut next = rest[0] as i32;
            let mut len = 0;
            for group in rest.chunks_exact(run) {
                if !group
                    .iter()
                    .all(|c| *c as i32 == next && c.is_ascii_alphanumeric())
                {
                    break;
                }
                next += step;
                len += run;
                if len >= 3 && len > run {
                    let each = if run > 1 { 2 * BIT } else { BIT };
                    piece(len, class_bits(chars[i]) + each + log2(len as u32));
                }
            }
        }
        // A walk over a keyboard.
        for keys in keys.chunks_exact(n) {
            walks(rest, &keys[i..], &mut piece);
        }

        // What came before, again: all of the last few characters, once or
        // more (BridgeBridge), or any part of it.
        for from in 0..i {
            let next = |ends: usize, eq: bool| if eq { ends + 1 } else { 0 };
            same[from] = next(same[from + 1], chars[from] == chars[i]);
            alike[from] = next(alike[from + 1], low[from] == low[i]);
            let unit = i - from;
            if unit >= 3 {
                for times in 1..=same[from] / unit {
                    piece(times * unit, BIT + log2(times as u32 + 1));
                }
            }
        }
        let place = 4 * BIT + log2(i.max(1) as u32);
        for (ends, case) in [(&same, 0), (&alike, BIT)] {
            for len in 3..=ends[..i].iter().copied().max().unwrap_or(0) {
                piece(len, place + case + log2(len as u32));
            }
        }
        best[i] = least;
    }
    best[0]
}
