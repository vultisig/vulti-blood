//! blood/emergency against vulti-core's emergency.rs: the QR texts. What the
//! module seals always takes 2^20 rounds, so those cases are few; what it
//! opens may say 2^10, so the rest are made that way (lib.rs, `craft`).

#![allow(unused_must_use)] // `both` compares; its answer is only for more.

use vem_emergency::gen::*;
use vem_emergency::run::{run, Tally};
use vem_emergency::*;

fn both(t: &mut Tally, what: &str, op: i64, x: Args) -> Answer {
    let (b, r) = (blood::call(op, x), rust::call(op, x));
    t.count(&format!("{what}: {}", r.0.as_ref().map_or_else(|c| c.to_string(), |a| if a.0 { "ok".into() } else { "no".into() })));
    t.same(what, &b.0, &r.0);
    t.must(what, b.1 == r.1);
    r.0
}

/// Random bytes for a sealing call. One in four starts with draws that are no
/// scalar, which `Scalar::random` throws away.
fn random(r: &mut Rng) -> Vec<u8> {
    let mut b = r.bytes(700);
    if r.one_in(4) {
        b[..48].fill(0xff);
        if r.one_in(2) {
            b[96..128].fill(0xff);
        }
    }
    b
}

/// The four sealing calls, whole: the same text from the same random bytes.
/// Then a fifth is opened, by both.
#[test]
fn sealed() {
    run("sealed", 11, 400, families, |all, r, t| {
        let f = r.pick(all);
        let pass = passphrase(r, false);
        // White space may leave it too short.
        let id = 4 + r.below(2) as u8;
        let random = random(r);
        let mut spare = r.bytes(145);
        spare[0] = 4;
        let (four, m) = (f.member(4).text(), f.member(id).text());
        let base = Args { n: r.next() & 0xffff_ffff, b: pass.as_bytes(), random: &random, ..Args::default() };
        let (what, op, x) = match r.below(4) {
            0 => ("seal_emergency_key", SEAL_KEY, Args { a: &m, ..base }),
            1 => ("decoy_emergency_key", DECOY_KEY, base),
            2 => ("seal_emergency_code", SEAL_CODE, Args { a: &four, c: &spare, ..base }),
            _ => ("decoy_emergency_code", DECOY_CODE, base),
        };
        let a = both(t, what, op, x);
        if let (Ok((_, text)), true) = (a, r.one_in(5)) {
            let own = f.member(1).text();
            let o = both(t, "open", OPEN, Args { a: &text, b: pass.as_bytes(), c: &own, ..Args::default() });
            t.must("it opens", o.is_ok());
        }
    });
}

/// The sealing calls that are refused before the passphrase is stretched.
#[test]
fn not_sealed() {
    run("not sealed", 12, 60_000, families, |all, r, t| {
        let f = r.pick(all);
        let random = random(r);
        // (One with a character that only looks like white space can be long
        // enough, and would take its 2^20 rounds.)
        let mut short = passphrase(r, true);
        if short.trim().chars().count() > 7 {
            short = "7 chars".into();
        }
        let base = Args { n: r.next() & 0xffff_ffff, b: short.as_bytes(), random: &random, ..Args::default() };
        both(t, "decoy key, short", DECOY_KEY, base);
        both(t, "decoy code, short", DECOY_CODE, base);
        let i = 1 + r.below(5) as u8;
        let m = serde_json::to_vec(&changed(r, all, &f.member(i).json)).unwrap();
        both(t, "key, short", SEAL_KEY, Args { a: &m, ..base });
        let mut spare = r.bytes(145);
        spare[0] = if r.one_in(3) { r.below(6) as u8 } else { 4 };
        if r.one_in(4) {
            spare.truncate(r.below(146) as usize);
        }
        both(t, "code, short", SEAL_CODE, Args { a: &m, c: &spare, ..base });
        // A share that is refused though the passphrase is not.
        let mut bad = f.member(4).json.clone();
        if r.one_in(2) {
            bad["id"] = (*r.pick(&[0, 1, 2, 3, 6, 255])).into();
        } else {
            bad.as_object_mut().unwrap().remove("pq");
        }
        let bad = serde_json::to_vec(&bad).unwrap();
        let good = Args { a: &bad, b: b"long enough", c: &spare, random: &random, ..Args::default() };
        both(t, "key, bad share", SEAL_KEY, good);
        both(t, "code, bad share", SEAL_CODE, good);
    });
}

fn hexed(r: &mut Rng, b: &[u8]) -> String {
    match r.below(4) {
        0 => hex::encode(b),
        1 => hex::encode(b).chars().map(|c| if r.one_in(2) { c.to_ascii_uppercase() } else { c }).collect(),
        _ => hex::encode_upper(b),
    }
}

/// Texts of versions 3 to 6 and others, opened with the right passphrase and
/// wrong ones, for devices of every sort; and the spare of a one-device code.
#[test]
fn opened() {
    run("opened", 13, 40_000, families, |all, r, t| {
        let f = r.pick(all);
        let k: [u8; 16] = r.array();
        let version = if r.one_in(16) { r.below(8) as u8 } else { 3 + r.below(4) as u8 };
        let old = version == 3 || version == 4;
        let m = f.member(if r.one_in(6) { 1 + r.below(5) as u8 } else { 4 });
        let mut b = body(r, m, f.epoch);
        if old {
            b.truncate(84);
        }
        if version == 4 || version == 6 {
            let mut five = body(r, f.member(5), f.epoch);
            five.truncate(if old { 84 } else { 116 });
            let (key, id) = (if r.one_in(8) { r.array() } else { k }, if r.one_in(8) { 3 } else { 5 });
            b.extend(craft::sealed(&key, if old { 3 } else { 4 }, id, &five, &r.array()));
        }
        let short = r.one_in(10);
        let pass = passphrase(r, short);
        let log2 = if r.one_in(8) { 11 + r.below(2) as u8 } else { 10 };
        let mut bytes = craft::text(version, log2, &b, &pass, &r.array());
        if r.one_in(8) {
            // Not the byte of the rounds: 2^24 of them take a second.
            let at = 2 + r.below(bytes.len() as u64 - 2) as usize;
            bytes[at] ^= 1 << r.below(8);
        } else if r.one_in(16) {
            bytes[0] = r.below(8) as u8;
        }
        let text = format!("{}VULTIK1:{}{}", space(r), hexed(r, &bytes), space(r));
        let with = match r.below(10) {
            0 => format!("{pass}x"),
            1 => passphrase(r, false),
            2 => pass.trim().to_owned(),
            _ => pass,
        };
        let own = serde_json::to_vec(&changed(r, all, &f.member(1).json)).unwrap();
        let x = Args { a: text.as_bytes(), b: with.as_bytes(), c: &own, ..Args::default() };
        both(t, "open", OPEN, x);
        both(t, "spare_from", SPARE_FROM, Args { a: &k, b: text.as_bytes(), c: &own, d: with.as_bytes(), ..Args::default() });
    });
}

/// is_emergency_key of texts whole and damaged, the rounds' byte included.
#[test]
fn parsed() {
    run("parsed", 14, 300_000, |_| (), |_, r, t| {
        let sizes = [(3u8, 130usize), (4, 130 + 113), (5, 162), (6, 162 + 145)];
        let (version, n) = *r.pick(&sizes);
        let mut b = r.bytes(n);
        b[0] = version;
        b[1] = 8 + r.below(19) as u8;
        match r.below(8) {
            0 => b[0] = r.below(9) as u8,
            1 => b.truncate(r.below(n as u64 + 1) as usize),
            2 => b.push(0),
            3 => b = b.into_iter().chain(r.bytes(33)).take(r.pick(&sizes).1).collect(),
            _ => {}
        }
        let mut text = format!("{}VULTIK1:{}{}", space(r), hexed(r, &b), space(r));
        if r.one_in(4) {
            let at = r.below(text.len() as u64 + 1) as usize;
            if text.is_char_boundary(at) {
                match r.below(3) {
                    0 => text.insert(at, *r.pick(&['0', 'g', 'G', ' ', 'é', ':', '\0'])),
                    1 => text.truncate(at),
                    _ => {
                        if let Some(c) = text[at..].chars().next() {
                            text.replace_range(at..at + c.len_utf8(), r.pick(&["0", "v", "/", "@", "`", "🄰"]));
                        }
                    }
                }
            }
        }
        both(t, "is_emergency_key", IS_KEY, Args { a: text.as_bytes(), ..Args::default() });
    });
}

/// `trim`, for every character there is, on each side of a text; and what is
/// counted of a passphrase.
#[test]
fn every_character() {
    let good = format!("VULTIK1:050A{}", "00".repeat(160));
    run("every character", 15, 0x11_0000, |_| (), |_, r, t| {
        let Some(c) = char::from_u32(t.case as u32) else { return };
        let (a, b) = (format!("{c}{good}"), format!("{good}{c}"));
        both(t, "before", IS_KEY, Args { a: a.as_bytes(), ..Args::default() });
        both(t, "after", IS_KEY, Args { a: b.as_bytes(), ..Args::default() });
        if r.one_in(16) {
            let p = format!("{}{c}123456", if c == ' ' { "" } else { " " });
            both(t, "seven", DECOY_KEY, Args { b: p.as_bytes(), random: &[7; 300], ..Args::default() });
        }
    });
}
