//! list_model.rs's functions about the names of folders and files.

use crate::common::*;
use crate::entries::{some_text, TEXTS};
use vulti_ffi::*;

const NAMES: [&str; 22] = [
    "Taxes", "taxes", "TAXES", "2025", "10", "9", "Ärzte", "ärzte", "Straße", "STRASSE", "İ", "i", "ΟΔΟΣ", "οδος", "οδοσ", "", " ", ".", "..", "\u{200b}",
    "a-b", "Fotos 📷",
];
const FILES: [&str; 20] = [
    "README", ".profile", "a.pdf", "a.b.TXT", "a.", "..", ".", "", "x.ß", "x.ŉ", "x.ﬁ", "archive.tar.gz", "x. y", "x.éà", "no/dir.pdf", "x.\u{1f4c4}", "x.ǆ", "a..b", "x.\n", "ä.ö",
];

fn path(r: &mut Rng) -> String {
    let n = r.below(4);
    (0..n).map(|_| if r.chance(9) { some_text(r) } else { r.pick(&NAMES).to_string() }).collect::<Vec<_>>().join(r.pick(&["/", "/", "/", "//", " / "]))
}

fn sizes() -> Vec<u64> {
    let mut all = vec![0, u64::MAX, u64::MAX - 49_999];
    for at in [1_000u64, 1_500, 10_000, 499_500, 999_499, 999_500, 1_000_000, 1_049_999, 1_050_000, 9_950_000, 10_000_000, 16_777_216, 1_000_000_000] { all.extend(at - 2..=at + 2); }
    all
}

pub fn cases(r: &mut Rng, scale: u64) {
    let one = |s: String| Some(F::default().s(&s).0);
    let size = |n: u64, p: &str| case("file_size", &[p.as_bytes()], &[n], Some(F::default().s(&file_size(n, p.into())).0));
    for n in sizes() { for p in [".", ",", "", "٫"] { size(n, p); } }
    for s in FILES.iter().chain(&NAMES).chain(&TEXTS) {
        case("file_type", &[s.as_bytes()], &[], one(file_type(s.to_string())));
        case("title_letter", &[s.as_bytes()], &[], one(title_letter(s.to_string())));
    }
    for _ in 0..10_000 * scale {
        let paths: Vec<String> = (0..r.below(12)).map(|_| path(r)).collect();
        let frame = F::default().texts(&paths).0;
        case("folders_in_order", &[&frame], &[], Some(F::default().texts(&folders_in_order(paths.clone())).0));

        let some = |r: &mut Rng| match paths.len() { n if n > 0 && r.chance(2) => paths[r.below(n as u64) as usize].clone(), _ => path(r) };
        let parent = |p: String, r: &mut Rng| if r.chance(2) { p.rsplit_once('/').map_or(String::new(), |c| c.0.into()) } else { p };
        let inside = some(r);
        let inside = parent(inside, r);
        case("folders_inside", &[inside.as_bytes(), &frame], &[], Some(F::default().texts(&folders_inside(inside.clone(), paths.clone())).0));

        let (was, to) = (some(r), path(r));
        let from = if r.chance(3) { path(r) } else { parent(was.clone(), r) };
        case("folder_moved", &[was.as_bytes(), from.as_bytes(), to.as_bytes()], &[], one(folder_moved(was.clone(), from.clone(), to.clone())));

        // A name that is there already, one that is not, one with a slash.
        let there = some(r);
        let (up, last) = there.rsplit_once('/').map_or(("".to_string(), there.clone()), |(a, b)| (a.into(), b.into()));
        let (up, last) = match r.below(4) { 0 => (up, path(r)), 1 => (some(r), last), _ => (up, last) };
        let same = match r.below(4) { 0 => Some(there.clone()), 1 => Some(some(r)), 2 => Some(String::new()), _ => None };
        let s = match &same { Some(s) => F::default().u8(1).s(s), None => F::default().u8(0) }.0;
        case("folder_named", &[up.as_bytes(), last.as_bytes(), &frame, &s], &[], folder_named(up.clone(), last.clone(), paths.clone(), same).and_then(one));

        let name = match r.below(3) { 0 => some_text(r), 1 => format!("{}.{}", some_text(r), some_text(r)), _ => format!("{}{}", r.pick(&FILES), r.pick(&FILES)) };
        case("file_type", &[name.as_bytes()], &[], one(file_type(name.clone())));
        case("title_letter", &[name.as_bytes()], &[], one(title_letter(name.clone())));
        let n = r.next() >> r.below(64);
        size(n, r.pick(&[".", ",", "", "·"]));
    }
}
