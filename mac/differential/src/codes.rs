//! Codes from an authenticator app, and the CSV of all logins.

use crate::common::*;
use crate::entries::{entry, some_text, TEXTS};
use crate::slice::{totp, HOSTS};
use vulti_ffi::*;

fn codes(r: Result<ImportedCodes, VultiError>) -> Answer {
    or_error(r, |f, c| {
        let f = c.codes.iter().fold(f.u32(c.codes.len() as u32), |f, t| f.totp(t));
        let why = |r: &CodeSkipReason| match r { CodeSkipReason::Counter => 0, CodeSkipReason::OtherKind => 1, CodeSkipReason::Unreadable => 2 };
        c.skipped.iter().fold(f.u32(c.skipped.len() as u32), |f, s| f.s(&s.issuer).s(&s.account).u8(why(&s.reason))).u32(c.batch_index).u32(c.batch_size).u32(c.batch_id)
    })
}

fn transfer(s: &str) {
    case("is_code_transfer", &[s.as_bytes()], &[], Some(vec![is_code_transfer(s.into()) as u8]));
    case("parse_code_transfer", &[s.as_bytes()], &[], codes(parse_code_transfer(s.into())));
}
fn export(b: &[u8]) { case("parse_code_export", &[b], &[], codes(parse_code_export(b.to_vec()))); }

/// vectors/code_import.jsonl: its inputs, not its answers.
fn kept() -> Vec<(String, Vec<u8>)> {
    let text = std::fs::read_to_string(concat!(env!("CARGO_MANIFEST_DIR"), "/../../vectors/code_import.jsonl")).expect("the vectors");
    let hex = |h: &str| -> Vec<u8> { (0..h.len() / 2).map(|i| u8::from_str_radix(&h[2 * i..2 * i + 2], 16).unwrap()).collect() };
    text.lines().filter_map(|l| {
        let part = |from: &str| l.find(from).map(|a| l[a + from.len()..].split('"').next().unwrap());
        let op = part("\"op\":\"")?;
        (op != "plan").then(|| (op.into(), hex(part("\"in\":[\"").unwrap())))
    }).collect()
}

fn plan(entries: Vec<Entry>, all: Vec<Totp>) {
    let (e, c) = (F::default().entries(&entries).0, all.iter().fold(F::default().u32(all.len() as u32), |f, t| f.totp(t)).0);
    let p = plan_code_import(entries, all);
    let f = p.iter().fold(F::default().u32(p.len() as u32), |f, p| match p {
        CodePlacement::Attach { entry_id } => f.u8(0).s(entry_id),
        CodePlacement::AlreadyThere { entry_id } => f.u8(1).s(entry_id),
        CodePlacement::NewLogin { site } => f.u8(2).s(site),
        CodePlacement::Place { candidates } => f.u8(3).texts(candidates),
    });
    case("plan_code_import", &[&e, &c], &[], Some(f.0));
}

fn csv(all: Vec<Entry>) {
    let f = F::default().entries(&all).0;
    case("logins_csv", &[&f], &[], Some(F::default().s(&logins_csv(all)).0));
}

/// More logins than the library takes at a time (32), and frames that go wrong after the first of them.
fn long_csv(r: &mut Rng) {
    for n in [0u64, 1, 31, 32, 33, 63, 64, 65, 66, 97, 200] {
        let all: Vec<Entry> = (0..n).map(|_| entry(r)).collect();
        let f = F::default().entries(&all).0;
        csv(all);
        case("logins_csv", &[&[&f[..], &[0]].concat()], &[], None);
        if n > 0 { case("logins_csv", &[&f[..f.len() - 1]], &[], None); }
    }
}

pub fn cases(r: &mut Rng, scale: u64) {
    let kept = kept();
    assert!(kept.len() > 1000, "{} vectors", kept.len());
    for s in TEXTS.iter().chain(&["otpauth-migration://", " OTPAUTH-Migration://offline?data=", "\u{a0}otpauth-migration://x", "otpauth-migration:/", "otpauth-migratioN://é"]) { transfer(s); export(s.as_bytes()); }
    for (op, b) in &kept {
        if op == "migration" { if let Ok(s) = std::str::from_utf8(b) { transfer(s); } }
        export(b);
    }
    export(&vec![b' '; 16 * 1024 * 1024 + 1]);
    for _ in 0..8_000 * scale {
        // One that was kept, damaged: a byte, a cut, two together.
        let (op, b) = r.pick_of(&kept).clone();
        if b.len() < 100_000 && !b.is_empty() {
            let mut b = b;
            let at = r.below(b.len() as u64) as usize;
            match r.below(4) { 0 => b.truncate(at), 1 => b[at] = r.next() as u8, 2 => b[at] = b"{}[]\":,0a=&%/"[r.below(13) as usize], _ => { let c = r.pick_of(&kept).1.clone(); if c.len() < 100_000 { b.push(b'\n'); b.extend(c); } } }
            export(&b);
            if op == "migration" { if let Ok(s) = std::str::from_utf8(&b) { transfer(s); } }
        }
        let mut all: Vec<Entry> = (0..r.below(6)).map(|_| entry(r)).collect();
        let mut some: Vec<Totp> = (0..r.below(5)).map(|_| totp(r)).collect();
        // Codes that belong to a login by its site and name, and one that is there already.
        for t in &mut some {
            if r.chance(2) { t.issuer = r.pick(&HOSTS).into(); }
            if !all.is_empty() && r.chance(2) {
                let e = r.pick_of(&all);
                t.issuer = match r.below(3) { 0 => e.host.clone(), 1 => e.host.split('.').next().unwrap().to_uppercase(), _ => format!("www.{}", e.host) };
                if r.chance(2) { t.account = e.username.clone(); }
            }
        }
        if let (Some(e), Some(t)) = (all.last_mut(), some.first()) { if r.chance(4) { e.totp = Some(t.clone()); e.item = None; e.file = None; e.deleted = false; } }
        plan(all.clone(), some);
        for e in &mut all { if r.chance(2) { e.item = None; e.file = None; e.deleted = false; } if r.chance(5) { e.notes = some_text(r).repeat(3); } }
        csv(all);
    }
    long_csv(r);
}
