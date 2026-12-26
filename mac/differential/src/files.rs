//! Files, sites and the start of a backup.

use crate::common::*;
use crate::entries::{some_text, TEXTS};
use crate::slice::HOSTS;
use vulti_ffi::*;

const MAX_FILE: usize = 16 * 1024 * 1024;
const OVER: usize = 40;

// ---------------------------------------------------------------- texts

/// Hosts that the rules of sites treat in their own ways, with `slice::HOSTS`.
const NAMES: [&str; 52] = [
    "gov.uk", "co.uk", "com", "github.io", "alice.github.io", "xn--bcher-kva.example", "faß.de", "b\u{430}nk.com", "ＢＡＮＫ.com", "bank。com", "ba\u{ad}nk.com",
    "\u{212a}iosk.com", "ΣΑΣ.gr", "İbank.com", "localhost", "nas.local", "163.com", "163", "b%61nk.com", "tax return", "city.kawasaki.jp", "x.city.kawasaki.jp",
    "www.city.kawasaki.jp", "a.b.kawasaki.jp", "s3.amazonaws.com", "blob.core.windows.net", "bank.com.evil.net", "acme.okta.com", "okta.com", "a.b.okta.com",
    "acme.atlassian.net", "wordpress.com", "www.wordpress.com", "me.zendesk.com", "10.0.0.01", "127.1", "2130706433", "[2001:db8::10]", "2001:DB8::10",
    "fe80::1%eth0", "[::ffff:1.2.3.4]", "[1.2.3.4]", "[::1", "::1]", "nas.01", "１.2.3.4", "0", "1::2::3", "www.com", "www.gov.uk", "www.co.uk", "login.bbc.co.uk",
];
const BEFORE: [&str; 20] = [
    "https://", "http://", "HTTPS://", "ftp://", "android://", "://", "//", "https:/", "https:", "mailto:", "https://http://", "me@", "me:pw@", "jo@evil.com@", "evil.com\\@",
    "@", "é@", ":@", " ", "\u{200B}",
];
const AFTER: [&str; 34] = [
    ".", "..", "...", ":443", ":", ":abc", ":80a", ":80:90", "::", ":-1", ":\u{0661}", " :80", ": 80", ":443.", "/", "/login?x=1#y", "?next=https://evil.com/", "#https://evil.com", "\\",
    "\\login", "/\u{301}x", "?", "#", "/a@b.com", "/a:80", "\t", "\n/x", "\u{A0}", "\u{FEFF}", "\u{85}", "\u{1C}", "\u{3000}", "\u{200D}", "\0",
];
const ODD: [&str; 40] = [
    ".", ".", ":", "/", "@", "?", "#", "[", "]", "\\", "%", "-", "_", " ", "w", "W", "a", "Z", "0", "1", "9", "x", "é", "ß", "Σ", "ς", "İ", "ı", "\u{212A}", "\u{301}", "\u{200B}",
    "\u{FEFF}", "\u{AD}", "\u{1F}", "。", "Ａ", "Ж", "中", "א", "😀",
];

fn host(r: &mut Rng) -> String {
    let mut h: String = match r.below(8) {
        0..=2 => r.pick(&NAMES).into(),
        3 | 4 => r.pick(&HOSTS).into(),
        5 => (0..1 + r.below(5)).map(|_| r.pick(&["0", "01", "0x1f", "256", "65536", "08", "0x", "127", "1a", ""])).collect::<Vec<_>>().join("."),
        _ => format!("{}{}.{}", r.pick(&["shop", "My-Site", "x1", "é", "-"]), r.below(50), r.pick(&["com", "net", "de", "co.uk", "com.au", "io", "example", "xn--p1ai"])),
    };
    for _ in 0..r.below(3) { h = format!("{}.{h}", r.pick(&["login", "a", "WWW", "beta-2", ""])); }
    if r.chance(4) { h = format!("{}{h}", r.pick(&["www.", "WWW.", "Www.", "www..", "www", "www.www."])); }
    h
}

fn address(r: &mut Rng) -> String {
    if r.chance(12) { return (0..r.below(14)).map(|_| r.pick(&ODD)).collect(); }
    let mut s = String::new();
    if r.chance(3) { s += "https://"; }
    for _ in 0..r.below(3) { if r.chance(2) { s += r.pick(&BEFORE); } }
    s += &host(r);
    for _ in 0..r.below(4) { if r.chance(2) { s += r.pick(&AFTER); } }
    if r.chance(15) {
        // One odd character somewhere in it.
        let mut c: Vec<char> = s.chars().collect();
        c.insert(r.below(c.len() as u64 + 1) as usize, r.pick(&ODD).chars().next().unwrap());
        s = c.into_iter().collect();
    }
    s
}

// ---------------------------------------------------------------- cases

fn text(s: &str) -> Answer { Some(F::default().s(s).0) }
fn number(n: u64) -> Answer { Some(F::default().u64(n).0) }
fn maybe(s: Option<String>) -> Answer { s.map(|s| F::default().s(&s).0) }

fn sites(s: &str) {
    let (own, b): (_, [&[u8]; 1]) = (|| s.to_string(), [s.as_bytes()]);
    case("normalize_host", &b, &[], or_error(normalize_host(own()), |f, h| f.s(h)));
    case("site_clean", &b, &[], text(&site_clean(own())));
    case("site_to_store", &b, &[], text(&site_to_store(own())));
    case("site_without_www", &b, &[], text(&site_without_www(own())));
    case("site_lookup", &b, &[], maybe(site_lookup(own())));
    case("site_of_login", &b, &[], maybe(site_of_login(own())));
    let l = site_labels(own());
    case("site_labels", &b, &[], Some(F::default().s(&l.shown).s(&l.name).s(&l.key).0));
}

/// Seals, and gives the entry's reference and the blob; none when refused.
fn seal(r: &mut Rng, plain: Vec<u8>) -> Option<(FileRef, Vec<u8>)> {
    let made = seal_file(plain.clone());
    let kept = made.as_ref().ok().map(|s| (s.blob.clone(), s.blob_id.clone(), s.key.clone()));
    case("seal_file", &[&plain], &[], or_error(made, |f, s| f.b(&s.blob).s(&s.blob_id).s(&s.key)));
    let (blob, id, key) = kept?;
    let f = FileRef { label: some_text(r), name: some_text(r), mime: r.pick(&["", "a/b"]).into(), size: plain.len() as u64, blob: id, key, folder: r.pick(&["", "x/y"]).into() };
    Some((f, blob))
}

fn open(f: &FileRef, blob: &[u8]) {
    case("open_file", &[&F::default().file(f).0, blob], &[], or_error(open_file(f.clone(), blob.to_vec()), |f, p| f.b(p)));
}

/// Something wrong with the key, or only its capitals.
fn other_key(r: &mut Rng, key: &str) -> String {
    let mut k = key.to_string();
    let at = r.below(64) as usize;
    match r.below(12) {
        0 => k.to_uppercase(),
        1 => { k.truncate(at); k }
        2 => { k.truncate(at & !1); k }
        3 => k + "0",
        4 => k + "00",
        5 => k.repeat(2),
        6 => String::new(),
        7 => { k.replace_range(at..at + 1, r.pick(&["g", "G", "/", ":", "@", "`", " ", "\0", "x"])); k }
        8 => { k.replace_range(at & !1..(at & !1) + 2, "é"); k }
        9 => { k.replace_range(at..at + 1, "é"); k }
        10 => k.chars().enumerate().map(|(i, c)| if i % 3 == 0 { c.to_ascii_uppercase() } else { c }).collect(),
        _ => { let c = if k.as_bytes()[at] == b'0' { "1" } else { "0" }; k.replace_range(at..at + 1, c); k }
    }
}

/// The blob changed; its id and its size as they then are, or not.
fn other_blob(r: &mut Rng, f: &mut FileRef, blob: &mut Vec<u8>) {
    match r.below(6) {
        0 => { let n = r.below(blob.len() as u64 + 1) as usize; blob.truncate(n); }
        1 => { let n = r.below(48) as usize; blob.truncate(n); }
        2 => blob.push(r.next() as u8),
        3 => { let at = blob.len() - 1 - r.below(16) as usize; blob[at] ^= 1 << r.below(8); }
        4 => { let at = r.below(24) as usize; blob[at] ^= 1 << r.below(8); }
        _ => { let at = r.below(blob.len() as u64) as usize; blob[at] ^= 1 << r.below(8); }
    }
    if !r.chance(4) { f.blob = file_blob_id(blob.clone()); }
    if !r.chance(4) { f.size = (blob.len() as u64).wrapping_sub(OVER as u64); }
}

fn other_id(r: &mut Rng, id: &str) -> String {
    let at = r.below(64) as usize;
    match r.below(6) {
        0 => id.to_uppercase(),
        1 => id[..at].into(),
        2 => format!("{id}0"),
        3 => String::new(),
        4 => { let mut s = id.to_string(); s.replace_range(at..at + 1, r.pick(&["g", "A", "F", "/", ":", "`", "é", "\0"])); s }
        _ => { let mut s = id.to_string(); s.replace_range(at..at + 1, r.pick(&["0", "9", "a", "f"])); s }
    }
}

fn one_file(r: &mut Rng, n: usize) {
    let plain: Vec<u8> = (0..n).map(|_| r.next() as u8).collect();
    let (f, blob) = seal(r, plain).unwrap();
    open(&f, &blob);
    let (mut g, mut b) = (f.clone(), blob.clone());
    // One thing wrong, or more: which is found first shows in the error.
    let what = 1 + r.below(15);
    if what & 1 != 0 { g.key = other_key(r, &f.key); }
    if what & 2 != 0 { other_blob(r, &mut g, &mut b); }
    if what & 4 != 0 { g.size = match r.below(4) { 0 => f.size + 1, 1 => f.size.wrapping_sub(1), 2 => b.len() as u64, _ => r.next() }; }
    if what & 8 != 0 && r.chance(2) { g.blob = other_id(r, &g.blob); }
    open(&g, &b);
    case("file_blob_id", &[&b], &[], text(&file_blob_id(b.clone())));
    let id = if r.chance(3) { f.blob } else { other_id(r, &f.blob) };
    case("is_file_blob_id", &[id.as_bytes()], &[], Some(vec![is_file_blob_id(id.clone()) as u8]));
}

fn header(p: &[u8]) {
    case("backup_header_length", &[p], &[], or_error(backup_header_length(p.to_vec()), |f, n| f.u64(*n)));
}

fn preamble(version: u32, len: u32) -> Vec<u8> { [&b"VULTIBAK"[..], &version.to_be_bytes(), &len.to_be_bytes()].concat() }

/// The least and the most a header may say, and what is beside them.
const LENGTHS: [u32; 10] = [0, 1, 63, 64, 65, 268_435_456, 268_439_555, 268_439_556, 268_439_557, u32::MAX];

pub fn cases(r: &mut Rng, scale: u64) {
    case("max_file_size", &[], &[], number(max_file_size()));
    case("max_blob_size", &[], &[], number(max_blob_size()));
    case("backup_preamble_length", &[], &[], number(backup_preamble_length()));

    for s in NAMES.iter().chain(&HOSTS).chain(&BEFORE).chain(&AFTER).chain(&ODD).chain(&TEXTS) { sites(s); }
    for _ in 0..20_000 * scale { let s = if r.chance(3) { host(r) } else { address(r) }; sites(&s); }

    for s in TEXTS.iter().chain(&["/", "//", "a//b", " Taxes / /2025/", "../..", "./a/.", ". ./ ..", "...", "a/\u{3000}/b", "\u{200B}/x", "a\\b"]) {
        case("folder_path", &[s.as_bytes()], &[], text(&folder_path(s.to_string())));
    }
    for _ in 0..20_000 * scale {
        let s: String = (0..r.below(6)).map(|_| match r.below(4) { 0 => some_text(r), 1 => r.pick(&[".", "..", " . ", "..\u{A0}", "...", "", " "]).into(), _ => r.pick(&["Taxes", " 2025", "é "]).into() })
            .collect::<Vec<_>>().join(r.pick(&["/", "/", "//", " / "]));
        case("folder_path", &[s.as_bytes()], &[], text(&folder_path(s.clone())));
    }

    for version in [0, 1, 2, 3, 0x0200_0000, u32::MAX] {
        for len in LENGTHS {
            let p = preamble(version, len);
            header(&p);
            header(&[&p[..], b"more"].concat());
        }
    }
    for n in 0..16 { header(&preamble(2, 64)[..n]); }
    for _ in 0..20_000 * scale {
        let version = match r.below(8) { 0 => r.next() as u32, 1 => 1 + r.below(3) as u32, _ => 2 };
        let len = match r.below(4) { 0 => LENGTHS[r.below(10) as usize], 1 => r.next() as u32, 2 => r.below(130) as u32, _ => r.below(268_500_000) as u32 };
        let mut p = preamble(version, len);
        if r.chance(6) { let at = r.below(8) as usize; p[at] ^= 1 << r.below(8); }
        if r.chance(9) { let n = r.below(17) as usize; p.truncate(n); }
        p.extend((0..if r.chance(4) { r.below(9) } else { 0 }).map(|_| r.next() as u8));
        header(&p);
    }

    for _ in 0..8 { for n in [0, 1, 15, 16, 17, 63, 64, 65, 127, 128, 129, 255, 256, 257, 1023, 1024, 1025, 4096, 65_535, 65_536] { one_file(r, n); } }
    for _ in 0..20_000 * scale {
        let n = if r.chance(20) { r.below(5000) } else { r.below(200) } as usize;
        one_file(r, n);
    }
    // Once each: a few MB, the largest file, and one byte past it, both ways.
    one_file(r, 3_000_001);
    let (f, mut blob) = seal(r, vec![7; MAX_FILE]).unwrap();
    open(&f, &blob);
    assert!(seal(r, vec![7; MAX_FILE + 1]).is_none());
    blob.push(0);
    open(&FileRef { size: f.size + 1, blob: file_blob_id(blob.clone()), ..f }, &blob);
}
