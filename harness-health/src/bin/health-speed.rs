//! Every public operation of `health` beside vulti-core's, on inputs read
//! once: see vb_kit::speed.
use std::hint::black_box;
use vb_health::{entries_of, gen, ranges_of, records_of, reference};
use vb_kit::speed::{blood, lib, many, row};
use vulti_core::{health, usage};

type Text = unsafe extern "C" fn(i64, u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> u64;
type Entries = unsafe extern "C" fn(i64, u64, *const u8, usize, u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> u64;

fn count_of(r: &health::Report) -> u64 {
    r.logins.len() as u64 + r.weak as u64 + r.checked as u64 + 1
}

fn main() {
    let l = lib("health");
    let (t, e): (Text, Entries) = unsafe { (l.sym("vbb_text").unwrap(), l.sym("vbb_entries").unwrap()) };
    let text = |op, a: &str, b: &str, n| blood(|ns, len| unsafe { t(op, n, a.as_ptr(), a.len(), b.as_ptr(), b.len(), ns, len) });

    for pw in ["BridgeOrbit4.", &"long password, no words ".repeat(20)] {
        row(&format!("breach_prefix, {} characters", pw.len()), &|n| text(1, pw, "", n), &|n| many(n, || health::breach_prefix(black_box(pw)).len() as u64));
    }
    let reply: String = (0..900).map(|i| format!("{:035X}:{}\r\n", i * 7919, i % 50)).collect();
    row("breach_count, a reply of 900 lines", &|n| text(2, "password", &reply, n), &|n| many(n, || health::breach_count(black_box("password"), black_box(&reply))));
    for host in ["accounts.example.co.uk", "192.168.0.1:8443", "[2001:db8::1]"] {
        row(&format!("change_password_url, {host}"), &|n| text(3, host, "", n), &|n| many(n, || health::change_password_url(black_box(host)).map_or(0, |u| u.len() as u64)));
    }
    let long = "qwertyuiop-Zx9".repeat(1429);
    for pw in ["", "a", "BridgeOrbit4.", "Tr0ub4dor&3xQ", "x7Kp9vQ2mTfe4#Lz81Wq", "correct horse battery staple", &long] {
        row(&format!("estimate_bits, {} characters: {:.20}", pw.len(), pw), &|n| text(4, pw, "", n), &|n| many(n, || reference::estimate_bits(black_box(pw), &[])));
    }

    let zero = vec![0u8; 4];
    for size in [0, 1, 50, 5_000] {
        let c = if size == 0 { None } else { Some(gen::realistic(size)) };
        let args = c.as_ref().map_or(vec![zero.clone(), zero.clone(), zero.clone()], |c| c.args.clone());
        let now = c.map_or(1_700_000_000, |c| c.now);
        let (entries, ranges) = (entries_of(&args[0]).unwrap(), ranges_of(&args[1]).unwrap());
        let summary = usage::summary(&records_of(&args[2]).unwrap(), now);
        let of = |op, n| blood(|ns, len| unsafe { e(op, n, args[0].as_ptr(), args[0].len(), now, args[1].as_ptr(), args[1].len(), args[2].as_ptr(), args[2].len(), ns, len) });
        row(&format!("breach_prefixes, {size} logins"), &|n| of(1, n), &|n| many(n, || health::breach_prefixes(black_box(&entries)).len() as u64));
        row(&format!("analyze, {size} logins"), &|n| of(2, n), &|n| many(n, || count_of(&health::analyze(black_box(&entries), now, &ranges))));
        row(&format!("analyze_with_usage, {size} logins"), &|n| of(3, n), &|n| many(n, || count_of(&health::analyze_with_usage(black_box(&entries), now, &ranges, &summary))));
    }
}
