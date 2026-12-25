//! The Blood reader against serde_json on the same bytes: accepted and
//! refused alike, and equal where accepted. `VB_DIFF_CASES` documents
//! (default 1,000,000) from seed `VB_DIFF_SEED` (1).

use serde_json::Value;
use vb_item::ItemOps;
use vb_kit::Rng;
use vb_merge::Merge;
use vb_sjson::{gen, serde_shape, serde_shape_text, serde_value, Blood};
use vb_totp::Ops;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |s| s.parse().expect("a number"))
}

/// Counts one comparison, and says the first few that differ.
#[derive(Default)]
struct Count {
    accepted: u64,
    refused: u64,
    differ: u64,
}

impl Count {
    fn add<T: PartialEq + std::fmt::Debug>(&mut self, what: &str, doc: &[u8], want: Option<T>, got: Option<T>) {
        if want.is_some() {
            self.accepted += 1;
        } else {
            self.refused += 1;
        }
        if want != got {
            self.differ += 1;
            if self.differ <= 5 {
                println!("{what}: {}\n  serde {want:?}\n  Blood {got:?}", String::from_utf8_lossy(doc));
            }
        }
    }

    fn done(&self, what: &str) {
        println!("{what}: {} accepted, {} refused, {} differ", self.accepted, self.refused, self.differ);
        assert_eq!(self.differ, 0, "{what}");
        assert!(self.accepted > self.refused / 20 && self.refused > self.accepted / 20, "{what}: the documents are too much alike");
    }
}

#[test]
fn the_reader_agrees_with_serde_json() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1));
    let n = env("VB_DIFF_CASES", 1_000_000);
    let (mut values, mut shapes, mut texts) = (Count::default(), Count::default(), Count::default());
    let (mut pairs, mut halves, mut wide, mut deep, mut twice) = (0u64, 0u64, 0u64, 0u64, 0u64);
    for _ in 0..n {
        let doc = gen::document(&mut r, 5);
        let has = |s: &str| doc.windows(s.len()).any(|w| w.eq_ignore_ascii_case(s.as_bytes()));
        pairs += has("\\ud83d\\ude00") as u64;
        halves += (has("\\ud800") || has("\\udfff\"") && !has("\\udbff")) as u64;
        wide += (has("e30") || has("e40") || has("e214")) as u64;
        deep += (has(&"[".repeat(100)) || has(&"{\"a\":".repeat(100))) as u64;
        twice += (doc.windows(4).filter(|w| w == b"\"a\":").count() > 1) as u64;
        values.add("value", &doc, serde_value(&doc), blood.value(&doc));
        shapes.add("struct", &doc, serde_shape(&doc), blood.shape(&doc));
        texts.add("struct, from text", &doc, serde_shape_text(&doc), blood.shape_text(&doc));
    }
    println!("{n} documents: {pairs} with a pair escaped, {halves} with half of one, {wide} with a very large exponent, {deep} over 100 deep, {twice} with a name more than once");
    values.done("as a Value");
    shapes.done("as a struct");
    texts.done("as a struct, from text");
}

/// Texts that are no UTF-8, mostly in a member that is passed over: read from
/// bytes, refused from text, and never a value.
#[test]
fn texts_that_are_not_utf8_agree() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) + 3000);
    let n = env("VB_DIFF_CASES", 1_000_000) / 2;
    let (mut values, mut shapes, mut texts, mut only_bytes) = (Count::default(), Count::default(), Count::default(), 0u64);
    for _ in 0..n {
        let mut doc = gen::document(&mut r, u64::MAX);
        if r.chance(1, 2) {
            vb_kit::ill_formed(&mut r, &mut doc);
        }
        let (bytes, text) = (serde_shape(&doc), serde_shape_text(&doc));
        only_bytes += (bytes.is_some() && text.is_none()) as u64;
        values.add("value", &doc, serde_value(&doc), blood.value(&doc));
        shapes.add("struct", &doc, bytes, blood.shape(&doc));
        texts.add("struct, from text", &doc, text, blood.shape_text(&doc));
    }
    println!("{n} documents: {only_bytes} are read from bytes and not from text");
    assert!(only_bytes > n / 40);
    values.done("as a Value");
    shapes.done("as a struct");
    texts.done("as a struct, from text");
}

/// The modules whose Rust reads text still refuse what is no UTF-8 anywhere.
#[test]
fn the_modules_that_read_text_refuse_what_is_not_utf8() {
    let n = env("VB_DIFF_CASES", 1_000_000) / 20;
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) + 4000);
    let Some(merge) = vb_merge::blood::Blood::load_or_skip() else { return };
    let Some(item) = vb_item::blood::BloodSeam::load_or_skip() else { return };
    let totp = vb_totp::CSeam::blood().expect("the totp library is built");
    let (mut entries, mut items, mut codes) = (Count::default(), Count::default(), Count::default());
    for _ in 0..n {
        let e = serde_json::to_value(vb_merge::gen::entry(&mut r, "a")).unwrap();
        let mut doc = |v: &Value| {
            let mut b = serde_json::to_vec(v).unwrap();
            if r.chance(2, 3) {
                vb_kit::ill_formed(&mut r, &mut b);
            }
            b
        };
        let d = doc(&e);
        entries.add("Entry", &d, vb_merge::reference::RustRef.entry(&d), merge.entry(&d));
        assert!(merge.take_trap().is_none());
        if !e["item"].is_null() {
            let d = doc(&e["item"]);
            items.add("Item", &d, vb_item::reference::RustRef.run("json", &[&d]), item.run("json", &[&d]));
            assert!(item.lib.take_trap().is_none());
        }
        if !e["totp"].is_null() {
            let d = doc(&e["totp"]);
            codes.add("Totp", &d, vb_totp::RustRef.piece_for(&d, 1, &[7; 32]), totp.piece_for(&d, 1, &[7; 32]));
            assert!(totp.take_trap().is_none());
        }
    }
    entries.done("Entry, by merge");
    items.done("Item, by item");
    codes.done("Totp, by totp");
}

#[test]
fn every_truncation_agrees() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) + 1000);
    let (mut docs, mut cuts, mut accepted) = (0, 0u64, 0u64);
    while docs < 200 {
        let doc = gen::document(&mut r, u64::MAX);
        if doc.len() < 40 || doc.len() > 4000 || (serde_value(&doc).is_none() && serde_shape(&doc).is_none()) {
            continue;
        }
        docs += 1;
        for n in 0..=doc.len() {
            let want = serde_value(&doc[..n]);
            accepted += want.is_some() as u64;
            assert_eq!(blood.value(&doc[..n]), want, "{}", String::from_utf8_lossy(&doc[..n]));
            assert_eq!(blood.shape(&doc[..n]), serde_shape(&doc[..n]), "{}", String::from_utf8_lossy(&doc[..n]));
            assert_eq!(blood.shape_text(&doc[..n]), serde_shape_text(&doc[..n]), "{}", String::from_utf8_lossy(&doc[..n]));
            cuts += 1;
        }
    }
    println!("{docs} documents cut at every byte: {cuts} cuts, {accepted} of them still a Value, 0 differ");
}

/// The modules' own structs through the modules themselves: a login, a typed
/// item and a one-time code, as other writers might put them and damaged.
#[test]
fn the_modules_structs_agree() {
    let n = env("VB_DIFF_CASES", 1_000_000) / 5;
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) + 2000);
    let Some(merge) = vb_merge::blood::Blood::load_or_skip() else { return };
    let Some(item) = vb_item::blood::BloodSeam::load_or_skip() else { return };
    let totp = vb_totp::CSeam::blood();
    let totp = totp.expect("the totp library is built");
    let (mut entries, mut items, mut codes) = (Count::default(), Count::default(), Count::default());
    for _ in 0..n {
        let e = serde_json::to_value(vb_merge::gen::entry(&mut r, "a")).unwrap();
        let mut doc = |v: &Value| {
            let mut s = String::new();
            gen::mess(&mut r, v, &mut s);
            let mut b = s.into_bytes();
            if r.chance(1, 6) {
                gen::damage(&mut r, &mut b);
            }
            b
        };
        let d = doc(&e);
        entries.add("Entry", &d, vb_merge::reference::RustRef.entry(&d), merge.entry(&d));
        assert!(merge.take_trap().is_none());
        if !e["item"].is_null() {
            let d = doc(&e["item"]);
            items.add("Item", &d, vb_item::reference::RustRef.run("json", &[&d]), item.run("json", &[&d]));
            assert!(item.lib.take_trap().is_none());
        }
        if !e["totp"].is_null() {
            let d = doc(&e["totp"]);
            let (want, got) = (vb_totp::RustRef.piece_for(&d, 1, &[7; 32]), totp.piece_for(&d, 1, &[7; 32]));
            codes.add("Totp", &d, want, got);
            assert!(totp.take_trap().is_none());
        }
    }
    entries.done("Entry, by merge");
    items.done("Item, by item");
    codes.done("Totp, by totp");
}

/// Numbers of every length to 340 digits, with fractions and exponents, at the
/// edges of a u64 and of an f64, each at the document's end and before more of
/// it (the reader goes through digits eight at once).
#[test]
fn numbers_agree() {
    let blood = Blood::load_or_skip().unwrap();
    let r = &mut Rng::new(env("VB_DIFF_SEED", 1) + 7000);
    let mut n = Count::default();
    let digits = |r: &mut Rng, most: u64| -> String {
        let one = *r.pick(b"0123456789999") as char;
        let same = r.chance(1, 6);
        (0..r.below(most + 1)).map(|_| if same { one } else { *r.pick(b"0123456789") as char }).collect()
    };
    let edges = ["18446744073709551615", "18446744073709551616", "1844674407370955161", "18446744073709551609", "9007199254740993", "0", "00", "1e308", "1e309", "17976931348623157e292", "5e-324", "2e-325"];
    for i in 0..env("VB_DIFF_CASES", 1_000_000) {
        let mut x = String::new();
        if r.chance(1, 5) {
            x.push('-');
        }
        let most = *r.pick(&[3, 9, 18, 22, 22, 40, 340]);
        x += &if r.chance(1, 8) { r.pick(&edges).to_string() } else { digits(r, most) };
        if r.chance(1, 3) {
            x.push('.');
            x += &digits(r, most);
        }
        if r.chance(1, 4) {
            x += *r.pick(&["e", "E", "e+", "e-", "E-"]);
            x += &digits(r, 4);
        }
        if r.chance(1, 30) {
            let at = r.below(x.len() as u64 + 1) as usize;
            x.insert(at, *r.pick(b"x :/;e.-+\x01") as char);
        }
        let doc = if i % 2 == 0 { x } else { format!("[{x},{x}]") };
        n.add("a number", doc.as_bytes(), serde_value(doc.as_bytes()), blood.value(doc.as_bytes()));
    }
    n.done("numbers");
    assert_eq!(n.differ, 0);
}

/// Every byte at every place of texts of 0 to 40 bytes, as it is and after a
/// backslash, and every byte at each place of a `\\u` escape: the reader looks at
/// sixteen at once, and at what is left one by one.
#[test]
fn every_byte_in_a_text_agrees() {
    let blood = Blood::load_or_skip().unwrap();
    let (mut n, mut texts) = (Count::default(), Count::default());
    let mut one = |text: &[u8], after: &[u8]| {
        let doc = [b"[\"", text, b"\"", after, b"]"].concat();
        n.add("a text", &doc, serde_value(&doc), blood.value(&doc));
        let passed = [b"{\"a\":\"\",\"x\":\"", text, b"\"", after, b"}"].concat();
        texts.add("passed over", &passed, serde_shape_text(&passed), blood.shape_text(&passed));
        texts.add("passed over, bytes", &passed, serde_shape(&passed), blood.shape(&passed));
    };
    let plain = b"The quick brown fox jumps over a lazy dog";
    for len in 0..=40usize {
        for at in 0..=len {
            for b in 0..=255u8 {
                let raw = [&plain[..at], &[b], &plain[at..len]].concat();
                one(&raw, b"");
                let escaped = [&plain[..at], &[b'\\', b], &plain[at..len]].concat();
                one(&escaped, b"");
            }
        }
    }
    for lead in [0usize, 3, 11, 15] {
        for k in 0..4 {
            for b in 0..=255u8 {
                let mut hex = *b"0061";
                hex[k] = b;
                one(&[&plain[..lead], b"\\u", &hex, b"z"].concat(), b"");
            }
        }
    }
    n.done("every byte, used");
    texts.done("every byte, passed over");
    assert_eq!(n.differ + texts.differ, 0);
}

/// Every kind of escape, sound or not, after 0 to 135 other bytes and before 0 to
/// 200: the reader takes 16, 32 and 64 bytes at a time. What is around them is ASCII,
/// letters of two bytes, or escapes.
#[test]
fn every_escape_at_every_place_agrees() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut count = Count::default();
    let mut kinds: Vec<Vec<u8>> = (0..=255u8).map(|b| vec![b'\\', b]).collect();
    for k in [
        r"\u0041", r"\u00e9", r"\u4E2d", r"\ud83d\ude00", r"\ud800", r"\udc00", r"\ud800\ud800", r"\ud800x", r"\ud800\n", r"\ud83d\u0041", r"\udbff\udfff",
        r"\u", r"\u1", r"\u123", r"\u12g4", r"\U0041", r"\\u0041", r#"\\""#, r"\n\n\t", r"\/\/", r"\u0000", "\u{1f}", "\u{7f}", "\"", "é",
    ] {
        kinds.push(k.as_bytes().to_vec());
    }
    kinds.push(b"\xff".to_vec());
    kinds.push(b"\\n\xc3".to_vec());
    for kind in &kinds {
        for before in 0..=135 {
            for after in [0, 1, 2, 5, 13, 14, 15, 16, 17, 29, 30, 31, 32, 33, 40, 63, 64, 65, 71, 127, 128, 129, 200] {
                for around in [&b"x"[..], "é".as_bytes(), b"\\n", b"\\\\"] {
                    let mut doc = b"[\"".to_vec();
                    doc.extend(around.iter().cycle().take(before / around.len() * around.len()));
                    doc.extend(kind);
                    doc.extend(around.iter().cycle().take(after / around.len() * around.len()));
                    doc.extend(b"\"]");
                    count.add("an escape", &doc, serde_value(&doc), blood.value(&doc));
                }
            }
        }
    }
    count.done("every escape at every place");
}

/// Texts of up to some 600 bytes made of pieces: plain ones of any length,
/// runs of escapes, runs of backslashes; a third with one byte changed. The
/// reader looks at 64 bytes at a time, so what matters is where they fall.
#[test]
fn texts_of_many_escapes_agree() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) + 5000);
    let mut count = Count::default();
    for _ in 0..env("VB_DIFF_CASES", 1_000_000) {
        let mut doc = b"{\"a\":\"".to_vec();
        for _ in 0..r.below(12) {
            match r.below(6) {
                0 | 1 => (0..r.below(90)).for_each(|_| doc.push(b"abcdefgh /u"[r.below(11) as usize])),
                2 => (0..r.below(70)).for_each(|_| doc.extend(b"\\\\")),
                3 => (0..r.below(20)).for_each(|_| { doc.push(b'\\'); doc.push(b"nrtbf/\"\\"[r.below(8) as usize]) }),
                4 => doc.extend(r.pick(&[r"\u0041", r"\u00e9", r"\u4E2d", r"\ud83d\ude00", r"\\\u0009"]).as_bytes()),
                _ => (0..r.below(20)).for_each(|_| doc.extend("é".as_bytes())),
            }
        }
        doc.extend(b"\",\"b\":\"x\\ny\"}");
        if r.below(3) == 0 {
            let at = r.below(doc.len() as u64) as usize;
            doc[at] = b"\\\"u\x1f\x00n\xc3d"[r.below(8) as usize];
        }
        count.add("texts of escapes", &doc, serde_value(&doc), blood.value(&doc));
    }
    count.done("texts of many escapes");
}

/// Documents over 256 KB, whose UTF-8 is looked at text by text and not at
/// once: small ones with blanks before or after them, and texts of 0 to 200 bytes
/// with any one byte anywhere.
#[test]
fn documents_too_long_to_check_at_once_agree() {
    let Some(blood) = Blood::load_or_skip() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) + 6000);
    let (mut values, mut shapes, mut texts) = (Count::default(), Count::default(), Count::default());
    let mut long = vec![b' '; 270_000];
    for i in 0..env("VB_DIFF_CASES", 1_000_000) / 20 {
        let mut doc = if i % 2 == 0 {
            gen::document(&mut r, u64::MAX)
        } else {
            let mut doc = b"{\"a\":\"".to_vec();
            (0..r.below(200)).for_each(|_| doc.push(b"abcdefgh !#[]~\x7f"[r.below(15) as usize]));
            if r.chance(1, 3) {
                doc.extend(r.pick(&["é", "密", "😀", "\\n", "\\u00e9"]).as_bytes());
                (0..r.below(80)).for_each(|_| doc.push(b'x'));
            }
            if r.chance(2, 3) {
                let at = 6 + r.below(doc.len() as u64 - 5) as usize;
                doc.insert(at, r.below(256) as u8);
            }
            doc.extend(b"\"}");
            doc
        };
        if r.chance(1, 3) {
            vb_kit::ill_formed(&mut r, &mut doc);
        }
        let before = *r.pick(&[270_000usize, 0, 1, 135_000]);
        long.truncate(before);
        long.extend(&doc);
        long.resize(270_000 + doc.len(), b' ');
        values.add("value", &long, serde_value(&long), blood.value(&long));
        shapes.add("struct", &long, serde_shape(&long), blood.shape(&long));
        texts.add("struct, from text", &long, serde_shape_text(&long), blood.shape_text(&long));
        long.iter_mut().for_each(|b| *b = b' ');
        long.resize(270_000, b' ');
    }
    values.done("a long document, as a Value");
    shapes.done("a long document, as a struct");
    texts.done("a long document, as a struct, from text");
}
