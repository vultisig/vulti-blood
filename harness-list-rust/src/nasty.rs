//! Vaults with texts people do not type: every kind of character, texts that
//! look alike, digraphs, invisible characters, right to left, emoji
//! sequences, very long titles. Deterministic.

use std::rc::Rc;
use vb_kit::Rng;
use vb_list_model::gen::{self, Script};
use vb_list_model::model::*;

const TEXTS: &[&str] = &[
    // Alike.
    "é", "e\u{301}", "É", "E\u{301}", "Å", "\u{212B}", "A\u{30A}", "K", "\u{212A}", "Ω", "\u{2126}", "ﬁ", "fi", "ſ", "s", "а", "a", "ο", "o", "ı", "i", "İ",
    "i\u{307}", "ß", "ẞ", "SS", "ss", "ς", "σ", "Σ", "ι", "\u{1FBE}", "\u{345}", "µ", "μ", "한", "\u{1112}\u{1161}\u{11AB}", "\u{FACF}", "\u{2284A}", "\u{1D15E}",
    // Digraphs with a title case.
    "ǆ", "ǅ", "Ǆ", "ǉ", "ǈ", "Ǉ", "ǌ", "ǋ", "Ǌ", "ǳ", "ǲ", "Ǳ", "dž", "Dž", "DŽ", "ᾳ", "ᾼ", "ΑΙ",
    // Invisible.
    "\u{200B}", "\u{FEFF}", "\u{200C}", "\u{200D}", "\u{200E}", "\u{200F}", "\u{2060}", "\u{AD}", "\u{202E}", "\u{2066}", "\u{180E}", "\u{115F}", "\u{3164}", "\u{A0}",
    "\u{2003}", "\u{85}", "\u{1C}", "\t", "\n", "\r\n", "\u{2028}", "\0", "\u{7F}", "\u{FE0F}", "\u{E0061}", " ",
    // Right to left.
    "שלום", "مرحبا", "אבג abc", "‏עברית‎", "بنك",
    // Emoji.
    "👨‍👩‍👧‍👦", "👩🏽‍🚀", "🏴󠁧󠁢󠁳󠁣󠁴󠁿", "🇫🇷", "🇫", "1️⃣", "❤️", "❤", "👍🏽", "👍", "🫨",
    // Around U+FFFF, where UTF-16 and code points part.
    "\u{D7FF}", "\u{E000}", "\u{F8FF}", "\u{FFFD}", "\u{FFFF}", "\u{10000}", "\u{10400}", "\u{10428}", "\u{10FFFF}", "Ａ", "ａ", "Ｚ", "𝐀", "𝒜",
    // Letters of their own.
    "ª", "º", "①", "Ⓐ", "½", "²", "٣", "３", "𝟛", "Ⅷ", "ⅷ", "ŉ", "ǰ", "ΐ", "ﬃ", "ﬅ", "Ø", "Æ", "Đ", "ł", "Ð", "þ", "ʼ", "'", "a.b", ".", "..", "/", "a/b", "10", "9", "2", "0100",
];

/// A character of any general category: a block, then one in it, so that the
/// small categories come up as often as the letters of Chinese and Korean.
fn any(r: &mut Rng) -> char {
    loop {
        let c = match r.below(5) {
            0 => r.below(0x300),
            1 => 0x300 + r.below(0x2D00),
            2 => {
                let block = r.below(0x100) * 0x100;
                block + r.below(0x100)
            }
            3 => 0x10000 + r.below(0x10000),
            _ => r.below(0x110000),
        };
        if let Some(c) = char::from_u32(c as u32) {
            return c;
        }
    }
}

fn text(r: &mut Rng) -> String {
    let mut s = String::new();
    for _ in 0..1 + r.below(4) {
        match r.below(4) {
            0 => s.push(any(r)),
            1 => s.push(*r.pick(&['a', 'B', 'z', '1', ' ', '-', '_', 'é'])),
            _ => s.push_str(r.pick(TEXTS)),
        }
    }
    if r.chance(1, 400) {
        s = s.repeat(200 + r.below(2000) as usize);
    }
    s
}

/// Puts such texts in some of an entry's fields.
fn spoil(r: &mut Rng, e: &mut Entry) {
    let put = |s: &mut String, r: &mut Rng| {
        if r.chance(1, 2) {
            *s = match r.below(4) {
                0 => format!("{s}{}", text(r)),
                1 => format!("{}{s}", text(r)),
                _ => text(r),
            }
        }
    };
    if let Some(f) = &mut e.file {
        put(&mut f.label, r);
        put(&mut f.name, r);
        if r.chance(1, 3) {
            put(&mut f.folder, r);
        }
    } else if let Some(i) = &mut e.item {
        put(&mut i.title, r);
        put(&mut e.notes, r);
        if i.kind == "note" && r.chance(1, 3) {
            put(&mut i.folder, r);
        }
    } else {
        if r.chance(1, 3) {
            put(&mut e.host, r);
        }
        put(&mut e.username, r);
        if r.chance(1, 3) {
            put(&mut e.label, r);
        }
        if let Some(s) = &mut e.second {
            if r.chance(1, 3) {
                put(&mut s.1, r);
            }
        }
    }
}

/// Every text of an entry that a search can be cut from.
fn texts(e: &Entry) -> Vec<&str> {
    let mut v = vec![e.host.as_str(), &e.username, &e.notes, &e.label];
    if let Some(s) = &e.second {
        v.push(&s.1);
    }
    if let Some(f) = &e.file {
        v.extend([f.label.as_str(), &f.name, &f.folder]);
    }
    if let Some(i) = &e.item {
        v.extend([i.title.as_str(), &i.folder]);
        v.extend(i.fields.values().map(String::as_str));
    }
    v
}

fn part(r: &mut Rng, v: &[Entry]) -> String {
    if v.is_empty() || r.chance(1, 6) {
        return text(r);
    }
    let e = r.pick(v);
    let s: Vec<char> = r.pick(&texts(e)).chars().collect();
    let a = r.below(s.len() as u64 + 1) as usize;
    let b = (a + r.below(8) as usize).min(s.len());
    s[a..b].iter().collect()
}

/// `asks` cases on each of `vaults` vaults; the size of each from `size`.
pub fn cases(seed: u64, vaults: usize, asks: usize, size: impl Fn(&mut Rng, usize) -> usize) -> Vec<Case> {
    let mut r = Rng::new(seed);
    let mut out = vec![];
    for no in 0..vaults {
        let s = gen::SCRIPTS[no % 4];
        let n = size(&mut r, no);
        let mut v = gen::vault(&mut r, n, s);
        // A quarter of the vaults are as the older generator has them.
        let spoiled = !r.chance(1, 4);
        if spoiled {
            v.iter_mut().for_each(|e| spoil(&mut r, e));
        }
        let v = Rc::new(v);
        for _ in 0..asks {
            let mut ask = gen::ask(&mut r, &v, if spoiled { Script::Hard } else { s });
            if spoiled {
                match &mut ask {
                    Ask::View { query, .. } if !query.is_empty() && r.chance(2, 3) => *query = part(&mut r, &v),
                    Ask::Files { folder, query, extra, from, .. } => {
                        if r.chance(1, 2) {
                            *query = part(&mut r, &v);
                        }
                        let held = |r: &mut Rng| {
                            let f: Vec<&str> = v.iter().filter_map(|e| e.file.as_ref().map(|f| f.folder.as_str())).collect();
                            if f.is_empty() { String::new() } else { r.pick(&f).to_string() }
                        };
                        if r.chance(1, 2) {
                            *folder = held(&mut r);
                        }
                        if r.chance(1, 2) {
                            *from = held(&mut r);
                        }
                        if r.chance(1, 2) {
                            extra.push(text(&mut r));
                        }
                    }
                    Ask::Text { title, file, .. } => {
                        *title = text(&mut r);
                        *file = format!("{}{}", text(&mut r), r.pick(&["", ".", ".pdf", ".ß", ".tar.gz"]));
                    }
                    _ => {}
                }
            }
            out.push(Case { vault_no: no, vault: v.clone(), ask });
        }
    }
    out
}
