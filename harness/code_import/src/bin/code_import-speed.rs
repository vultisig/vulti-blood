//! Every operation of `code_import` beside vulti-core's, on inputs read once:
//! see vb_kit::speed. What is made is wiped on both sides.
use std::{hint::black_box, time::Instant};
use vb_code_import::{gen, reference::read_totps, Case};
use vb_kit::speed::{blood, lib, many, row};
use vulti_core::code_import::{parse_export, parse_migration, plan, Codes, Placement};
use vulti_core::{sites::{normalize_host, site_of_login}, totp::Totp, vault::Entry};
use zeroize::Zeroize;

type Codes1 = unsafe extern "C" fn(i64, u64, *const u8, usize, *mut u8, usize) -> u64;
type Plan = unsafe extern "C" fn(u64, *const u8, usize, *const u8, usize, *const u8, usize, *mut u8, usize) -> u64;

fn done(mut c: Codes) -> u64 {
    let n = c.codes.len() * 1000 + c.skipped.len() + 1;
    c.codes.iter_mut().for_each(|t| t.secret.zeroize());
    n as u64
}

fn main() {
    let l = lib("code_import");
    let (f, p): (Codes1, Plan) = unsafe { (l.sym("vbb_codes").unwrap(), l.sym("vbb_plan").unwrap()) };
    let codes = |op, a: &[u8], n| blood(|ns, len| unsafe { f(op, n, a.as_ptr(), a.len(), ns, len) });
    let placed = |entries: &[Entry], codes: &[Totp]| -> u64 {
        plan(entries, codes)
            .iter()
            .map(|p| match p {
                Placement::Attach(_) => 1,
                Placement::AlreadyThere(_) => 1_000,
                Placement::NewLogin(_) => 1_000_000,
                Placement::Place(ids) => 1_000_000_000 + ids.len() as u64,
            })
            .sum()
    };
    for (name, case) in gen::large().into_iter().chain(gen::small()) {
        match &case {
            Case::Migration(a) => {
                let link = std::str::from_utf8(a).unwrap();
                row(name, &|n| codes(1, a, n), &|n| many(n, || done(parse_migration(black_box(link)).unwrap())));
            }
            Case::Export(a) => row(name, &|n| codes(2, a, n), &|n| many(n, || done(parse_export(black_box(a)).unwrap()))),
            Case::Plan(e, r, c) => {
                let entries: Vec<Entry> = serde_json::from_slice(e).unwrap();
                let totps = read_totps(c).unwrap();
                // Rust's `plan` asks for each site's registrable domain itself;
                // Blood's gets them from its caller, so what the caller does is
                // added to Blood's time.
                let roots = || {
                    let hosts = entries.iter().map(|e| site_of_login(black_box(&e.host)));
                    let live = entries.iter().map(|e| !e.deleted && e.file.is_none() && e.item.is_none() && !e.host.is_empty());
                    let hosts = hosts.zip(live).filter(|(_, l)| *l).filter(|(h, _)| h.is_some()).count();
                    let site = |t: &&Totp| t.issuer.contains('.') && !t.issuer.contains(' ');
                    black_box(hosts + totps.iter().filter(site).filter(|t| normalize_host(black_box(&t.issuer)).is_ok()).count())
                };
                row(
                    name,
                    &|n| {
                        let (count, ns) = blood(|ns, len| unsafe { p(n, e.as_ptr(), e.len(), r.as_ptr(), r.len(), c.as_ptr(), c.len(), ns, len) });
                        let t = Instant::now();
                        for _ in 0..n {
                            roots();
                        }
                        (count, ns + t.elapsed().as_nanos() as u64)
                    },
                    &|n| many(n, || placed(black_box(&entries), &totps)),
                );
            }
        }
    }
}
