//! blood/actlog against vulti-core's activity.rs: the box of a locked
//! device. The seals are seal3's own on both sides (Blood leaves them to its
//! caller), from the same random bytes, so whole boxes are compared.

use va_actlog::gen::*;
use va_actlog::run::run;
use va_actlog::*;
use vulti_core::activity::{ActivityBox, Event, BOX_CELLS, BOX_SIZE};
use vulti_core::seal3::{self, HybridPublic, HybridSecret, EC_LEN, EK_LEN, OVERHEAD};

const AAD: &[u8] = b"vulti/activity/v1";
const PLAIN: usize = 256;
const HALF: usize = OVERHEAD + PLAIN;
const KEY: usize = EC_LEN + EK_LEN;
const AT_MARKS: usize = 4 + KEY + 16;
const AT_CELLS: usize = AT_MARKS + 64 * 32;

fn vaults(r: &mut Rng) -> (Vault, Vault, Vec<u8>) {
    let v = Vault::new(r);
    let d = v.decoy(r);
    // Cells need not open for these tests: the box is bytes to them.
    let mut b = b"VAB3".to_vec();
    b.extend(d.to.to_bytes());
    b.extend(r.bytes(BOX_SIZE - 4 - KEY));
    (v, d, b)
}

/// ActivityBox::new, whole: Blood's `assemble` of the same random bytes and
/// of the seals made in Rust's order.
#[test]
fn new_boxes() {
    run("new boxes", 11, 200, |_| (), |_, r, t| {
        let b = ActivityBox::new(&mut r.clone()).to_bytes();
        let random = [r.bytes(16), (0..64).flat_map(|_| r.bytes(32)).collect()].concat();
        let filler = HybridSecret::random(r).public();
        let cells: Vec<u8> = (0..2 * BOX_CELLS).flat_map(|_| seal3::seal(&filler, &[0; PLAIN], AAD, r).unwrap()).collect();
        let decoy = HybridSecret::random(r).public().to_bytes();
        t.same("new", &blood::call(12, 0, 0, &random, &cells, &decoy, &[]), &Ok((true, b)));
    });
}

/// from_bytes and to_bytes of whole, cut, longer and altered boxes.
#[test]
fn box_bytes() {
    run("box bytes", 12, 20_000, |r| vaults(r).2, |b, r, t| {
        let mut x = b.clone();
        match r.below(6) {
            0 => x.truncate(r.below(BOX_SIZE as u64) as usize),
            1 => {
                let n = 1 + r.below(9) as usize;
                x.extend(r.bytes(n));
            }
            2 => { let at = r.below(4) as usize; x[at] ^= 1 + r.below(255) as u8 },
            3 => x.truncate(r.below(5) as usize),
            4 => {
                let at = r.below(BOX_SIZE as u64) as usize;
                x[at] = r.next() as u8;
            }
            _ => {}
        }
        let rust = ActivityBox::from_bytes(&x).map(|b| (true, b.to_bytes())).map_err(|e| code(&e));
        t.count(if rust.is_ok() { "taken" } else { "refused" });
        t.same("from_bytes", &blood::call(11, 0, 0, &x, &[], &[], &[]), &rust);
    });
}

/// ActivityBox::set_decoy with a real vault and its decoy vault, twice, then
/// ActivityBox::record of an event for logins the decoy may hold. The whole
/// box is compared after each.
#[test]
fn set_decoy_and_record() {
    run("set_decoy and record", 13, 40_000, vaults, |(v, d, b), r, t| {
        let b = &mut b.clone();
        // Another salt; a decoy key that is one, or bytes that are none.
        let salt = r.bytes(16);
        b[AT_MARKS - 16..AT_MARKS].copy_from_slice(&salt);
        let held = some_logins(r, 90);
        let given = va_actlog::logins(&held);
        let seed = v.derived_key(b"vulti/activity/fill/v1");
        let key = d.to.to_bytes();
        let mut rust = ActivityBox::from_bytes(b).unwrap();
        for _ in 0..2 {
            let changed = rust.set_decoy(&v.session, &d.public, &held).unwrap();
            t.count(if changed { "changed" } else { "unchanged" });
            let after = rust.to_bytes();
            t.same("set_decoy", &blood::call(15, 0, 0, b, &seed, &key, &given), &Ok((changed, after.clone())));
            *b = after;
        }
        if r.one_in(5) {
            let bad = r.bytes(KEY);
            b[4..4 + KEY].copy_from_slice(&bad);
            t.count("decoy key is none");
            rust = ActivityBox::from_bytes(b).unwrap();
        }

        let mut found = some_logins(r, 8);
        if !held.is_empty() && !r.one_in(3) {
            let mut l = r.pick(&held).clone();
            match r.below(6) {
                0 => l.2.push('x'),
                1 => l.0 = format!("www.{}", l.0),
                2 => l.0 = l.0.to_uppercase(),
                _ => {}
            }
            found.push(l);
        }
        let mut e = event(r, 1 << 40);
        if r.one_in(3) {
            // Texts too long for a cell together: `box_plain` shortens them.
            let mut long = |least: u64| -> String {
                let n = least + r.below(80);
                (0..n).map(|_| *r.pick(&['a', 'b', '"', '\\', 'é', '€', '😀', '\u{7f}'])).collect()
            };
            (e.site, e.name) = (long(20), long(20));
            if long(20).len() % 2 == 0 {
                (e.id, e.kind) = (long(10), if e.kind == "get" { e.kind } else { long(10) });
            }
        }
        let mut same = r.clone();
        rust.record(&v.public, &e, &found, r).unwrap();
        let plain = blood::call(13, 0, 0, b, &rows(std::slice::from_ref(&e)), &va_actlog::logins(&found), &[]);
        let Ok((true, plain)) = plain else {
            t.fail("record_plan", format!("{:?}", plain.map(|p| p.1.len())));
            return;
        };
        if e.kind == "get" || e.kind == "fill" {
            t.count(if plain[PLAIN..PLAIN + 4] == [0; 4] { "get hidden from the decoy" } else { "get shown to the decoy" });
        }
        // Whole, the row would have been longer than a cell takes.
        let whole = |s: &str, most: usize| s.chars().filter(|c| !c.is_control()).scan(0, |n, c| { *n += c.len_utf8(); (*n <= most).then_some(c) }).collect::<String>();
        let clipped = Event { id: whole(&e.id, 32), kind: whole(&e.kind, 32), site: whole(&e.site, 96), name: whole(&e.name, 96), ..e.clone() };
        t.count(if rows(&[clipped]).len() - 2 > PLAIN - 4 { "event shortened" } else { "event fits" });
        // The caller's part, in Rust's order.
        let to = HybridPublic::from_bytes(&b[4..4 + KEY]).unwrap_or_else(|_| HybridSecret::random(&mut same).public());
        let mut cell = seal3::seal(&v.to, &plain[..PLAIN], AAD, &mut same).unwrap();
        cell.extend(seal3::seal(&to, &plain[PLAIN..], AAD, &mut same).unwrap());
        let after = rust.to_bytes();
        t.same("record", &blood::call(14, 0, 0, b, &cell, &[], &[]), &Ok((true, after)));
    });
}

/// What a cell's half may hold: an event, as `record` pads it, or anything a
/// device that is not honest sealed.
fn plaintext(r: &mut Rng) -> Vec<u8> {
    let mut row = rows(&[event(r, 1 << 40)]);
    row = row[1..row.len() - 1].to_vec();
    if r.one_in(3) {
        row = damage(r, &row);
    }
    row.truncate(PLAIN - 4);
    let mut p = vec![0; PLAIN];
    p[4..4 + row.len()].copy_from_slice(&row);
    let len = match r.below(16) {
        0 => r.next() as u32,
        1 => 0,
        2 => PLAIN as u32 - 5 + r.below(4) as u32,
        3 => u32::MAX,
        4 => row.len() as u32 + 1,
        _ => row.len() as u32,
    };
    p[..4].copy_from_slice(&len.to_be_bytes());
    p
}

/// ActivityBox::open by the real session and by the decoy's: 400 boxes of
/// 128 cells, halves sealed to either key or to none.
#[test]
fn opened_boxes() {
    run("opened boxes", 14, 400, vaults, |(v, d, b), r, t| {
        let mut x = b.clone();
        let nobody = HybridSecret::random(r).public();
        for i in 0..2 * BOX_CELLS {
            let p = plaintext(r);
            // The decoy's key in the first half now and then: `open` tries
            // both halves whoever asks.
            let to = match r.below(8) {
                0 => &nobody,
                1 => {
                    if i % 2 == 0 {
                        &d.to
                    } else {
                        &v.to
                    }
                }
                _ => {
                    if i % 2 == 0 {
                        &v.to
                    } else {
                        &d.to
                    }
                }
            };
            let at = AT_CELLS + i * HALF;
            x[at..at + HALF].copy_from_slice(&seal3::seal(to, &p, AAD, r).unwrap());
        }
        let who = if r.one_in(2) { v } else { d };
        let device = r.next() as u8;
        let rust = ActivityBox::from_bytes(&x).unwrap().open(&who.session, device);
        // The caller's part: the first half that opens.
        let mut got: Vec<Vec<u8>> = Vec::new();
        for cell in x[AT_CELLS..].chunks(2 * HALF) {
            let Some(p) = cell.chunks(HALF).find_map(|h| who.open_sealed(h, AAD).ok()) else {
                t.count("neither half opens");
                continue;
            };
            match blood::call(16, device.into(), 0, &p, &[], &[], &[]) {
                Ok((true, row)) => got.push(row),
                Ok((false, _)) => t.count("no event in it"),
                Err(c) => t.fail("opened", format!("code {c}")),
            }
        }
        t.add("events", got.len() as u64);
        t.must("as many", got.len() == rust.len());
        for (b, e) in got.iter().zip(&rust) {
            t.same("opened", &Ok((true, b.clone())), &Ok((true, rows(std::slice::from_ref(e)))));
        }
    });
}

/// One box through up to 300 `record`s, so that every cell is pushed out more
/// than twice: Rust's box against Blood's, which took the same cells without
/// being read or written between them.
#[test]
fn many_records() {
    run("many records", 15, 40, vaults, |(v, _, b), r, t| {
        let mut rust = ActivityBox::from_bytes(b).unwrap();
        let mut cells = vec![];
        let n = r.below(301);
        for _ in 0..n {
            rust.record(&v.public, &event(r, 1 << 40), &[], r).unwrap();
            cells.extend_from_slice(&rust.to_bytes()[BOX_SIZE - 2 * HALF..]);
        }
        t.add("records", n);
        let after = rust.to_bytes();
        let want = [&after[..], &after[AT_CELLS..]].concat();
        t.same("the box", &blood::call(18, 0, 0, b, &cells, &[], &[]), &Ok((true, want)));
    });
}
