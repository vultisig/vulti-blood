//! The harness for `vaults` (seam/vaults.h): the Rust reference, its C
//! exports and the cases. What runs them is vc-kit's.
//!
//! A slot's key is a handle, a number of its own on each side, so the cases
//! that need one derive it, use it and release it: `derive` gives the tag,
//! `seal` and `open` what their slot answers.

use std::collections::HashMap;
use std::sync::Mutex;
use vb_kit::{Frame, Rng};
use vc_kit::{draw, export, table, Arg, Case, Module, Seam};
use vulti_core::quick::SoftwareDeviceKey;
use vulti_core::vaults::{decoy, normalize_vault_name, qr_with_route, qr_with_vault, split_qr_route, VaultSlot};
use vulti_core::Error;
use vulti_crypto::test_mode::Stream;

pub const MODULE: Module = Module { name: "vaults", reference, exports, run, cases, random };

/// The slots the reference has given out, by their handle.
static SLOTS: Mutex<Option<HashMap<u64, VaultSlot>>> = Mutex::new(None);

fn keep(s: VaultSlot) -> u64 {
    let mut all = SLOTS.lock().unwrap();
    let all = all.get_or_insert_with(HashMap::new);
    let h = (1..).find(|h| !all.contains_key(h)).unwrap();
    all.insert(h, s);
    h
}

fn slot<T>(a: &[Arg], f: impl FnOnce(&VaultSlot) -> T) -> T {
    let all = SLOTS.lock().unwrap();
    let s = all.as_ref().and_then(|m| m.get(&a[0].number())).expect("a slot");
    assert_eq!(s.tag().as_bytes(), a[1].bytes(), "the reference has the tag in its slot");
    f(s)
}

fn answer(r: Result<Vec<u8>, Error>) -> Option<Vec<u8>> {
    Some(match r {
        Ok(b) => [&[0], &b[..]].concat(),
        Err(e) => vec![match e {
            Error::Malformed => 1,
            Error::Decrypt => 2,
            Error::BadVaultName => 5,
            _ => panic!("vaults gave an error the seam has no answer for"),
        }],
    })
}

pub fn reference(op: &str, a: &[Arg]) -> Option<Vec<u8>> {
    let given = |s: VaultSlot| [s.tag().to_owned().into_bytes(), keep(s).to_le_bytes().to_vec()].concat();
    let device = || SoftwareDeviceKey::from_bytes(a[0].device()).expect("a key");
    match op {
        "normalize" => answer(normalize_vault_name(a[0].str()?).map(String::into_bytes)),
        "derive" => answer(VaultSlot::derive(&device(), a[1].str()?).map(given)),
        "derive_decoy" => answer(VaultSlot::derive_decoy(&device()).map(given)),
        "seal" => answer(slot(a, |s| s.seal(a[2].bytes(), &mut draw()))),
        "open" => answer(slot(a, |s| s.open(a[2].bytes()))),
        "decoy" => {
            let (tag, blob) = decoy(&mut draw());
            answer(Ok([tag.as_bytes(), &blob].concat()))
        }
        "qr" => answer(qr_with_vault(a[0].str()?, a[1].str()?).map(String::into_bytes)),
        "qr_route" => answer(qr_with_route(a[0].str()?, a[1].str()?, a[2].str()?).map(String::into_bytes)),
        "split_qr" => answer(split_qr_route(a[0].str()?).map(|(offer, name, route)| {
            let mut f = Frame::new();
            f.str(&offer).str(&name).u8(route.is_some() as u8);
            if let Some(r) = route {
                f.str(&r);
            }
            f.into_vec()
        })),
        _ => unreachable!("{op}"),
    }
}

export!(reference, vb_vaults_normalize = "normalize"; b name name_len,);
export!(reference, vb_vaults_derive = "derive"; n device, b name name_len,);
export!(reference, vb_vaults_derive_decoy = "derive_decoy"; n device,);
export!(reference, vb_vaults_seal = "seal"; n key, b tag tag_len, b plain plain_len,);
export!(reference, vb_vaults_open = "open"; n key, b tag tag_len, b blob blob_len,);
export!(reference, vb_vaults_decoy = "decoy";);
export!(reference, vb_vaults_qr = "qr"; b offer offer_len, b name name_len,);
export!(reference, vb_vaults_qr_route = "qr_route"; b offer offer_len, b name name_len, b route route_len,);
export!(reference, vb_vaults_split_qr = "split_qr"; b text text_len,);
table!(
    vb_vaults_normalize, vb_vaults_derive, vb_vaults_derive_decoy, vb_vaults_seal, vb_vaults_open, vb_vaults_decoy,
    vb_vaults_qr, vb_vaults_qr_route, vb_vaults_split_qr
);

/// A slot's tag and its key's handle.
pub type Derived = (Vec<u8>, u64);

/// The slot of a name, or with no name (a number) the decoy vault's; or what
/// was answered instead.
pub fn derive(s: &Seam, device: &Arg, name: &Arg) -> Result<Derived, Option<Vec<u8>>> {
    let out = match name {
        Arg::N(_) => s.call("vaults", "derive_decoy", std::slice::from_ref(device), 1),
        _ => s.call("vaults", "derive", &[device.clone(), name.clone()], 1),
    };
    match out {
        Some(o) if o.len() == 73 => Ok((o[1..65].to_vec(), u64::from_le_bytes(o[65..].try_into().unwrap()))),
        other => Err(other),
    }
}

pub fn release(s: &Seam, h: u64) {
    match s {
        Seam::Blood { crypto, .. } => assert_eq!(crypto.release(h), 0),
        _ => assert!(SLOTS.lock().unwrap().as_mut().unwrap().remove(&h).is_some()),
    }
}

fn run(s: &Seam, c: &Case) -> Option<Vec<u8>> {
    if matches!(c.args.first(), Some(Arg::Key(_))) || !["derive", "seal", "open"].contains(&c.op.as_str()) {
        return s.call("vaults", &c.op, &c.args, 0);
    }
    let (tag, key) = match derive(s, &c.args[0], &c.args[1]) {
        Ok(x) => x,
        Err(out) => return out,
    };
    let out = match c.args.get(2) {
        None => Some([&[0], &tag[..]].concat()),
        Some(x) => s.call("vaults", &c.op, &[Arg::N(key), Arg::B(tag), x.clone()], 0),
    };
    release(s, key);
    out
}

pub fn b(x: impl AsRef<[u8]>) -> Arg {
    Arg::B(x.as_ref().to_vec())
}

pub fn dev(n: u8) -> Arg {
    Arg::Dev([n + 1; 32])
}

/// `plain` sealed in the slot of a name.
pub fn sealed(device: &Arg, name: &str, plain: &[u8], seed: &[u8]) -> Vec<u8> {
    let d = SoftwareDeviceKey::from_bytes(device.device()).unwrap();
    VaultSlot::derive(&d, name).unwrap().seal(plain, &mut Stream::new(seed)).unwrap()
}

fn name(r: &mut Rng) -> Vec<u8> {
    let parts = [
        "main", "My", "VAULT", "a", "B", " ", " ", "  ", "\t", "\n", "\u{A0}", "\u{3000}", "\u{85}", "\u{200B}", "\u{0}", "\u{1F}",
        "\u{7F}", "\u{9F}", "Σ", "Σ", "ΑΣ", "σ", "ς", "İ", "I", "ı", "É", "E\u{301}", "ß", "ẞ", "Ǆ", "ǅ", "Ω", "K", "ＡＢ", "😀", "'", ".", "\u{AD}",
        "\u{1C}", "Ა", "Ꭰ", "\u{2028}",
    ];
    let n = if r.chance(1, 8) { 40 + r.below(40) } else { r.below(9) };
    let mut s: Vec<u8> = (0..n).flat_map(|_| r.pick(&parts).as_bytes().to_vec()).collect();
    if r.chance(1, 40) {
        s.push(0xFF);
    }
    s
}

/// A name every device takes.
fn good_name(r: &mut Rng) -> &'static str {
    r.pick(&["main", " My  Vault ", "ΟΔΟΣ", "é", "x", "0123456789012345678901234567890123456789012345678901234567890123"])
}

const BASE32: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";

fn scanned(r: &mut Rng) -> Vec<u8> {
    let n = match r.below(4) {
        0 => normalize_vault_name(&String::from_utf8_lossy(&name(r))).unwrap_or_default(),
        _ => normalize_vault_name(good_name(r)).unwrap(),
    };
    let route = match r.below(8) {
        0 => String::new(),
        1 => "r".repeat(590 + r.below(20) as usize),
        _ => {
            let len = 1 + r.below(40) as usize;
            r.text(len)
        }
    };
    let mut s = match r.below(3) {
        0 => qr_with_vault("OFFER", &n).unwrap_or_default(),
        1 => qr_with_route("OFFER", &n, &route).unwrap_or_default(),
        // Any letters, any left-over bits.
        _ => {
            let any: String = (0..r.below(30)).map(|_| *r.pick(BASE32) as char).collect();
            format!("OFFER.{}.{any}", n.bytes().map(|b| format!("{b:02x}")).collect::<String>())
        }
    };
    let link = r.pick(&["", "", "https://vulti.org/c#", "HTTP://VULTI.ORG/C#", " https://Vulti.org/c#", "http://vulti.org/c", "https://vulti.org/c#\n"]);
    s.insert_str(0, link);
    if r.chance(1, 6) {
        s.push_str(r.pick(&[" ", "=", "======", ".", ".A", "é", "\u{3000}"]));
    }
    let mut s = s.into_bytes();
    if r.chance(1, 4) {
        r.damage(&mut s);
    }
    s
}

pub fn random(r: &mut Rng) -> Case {
    let seed = r.bytes(8);
    let d = dev(r.below(4) as u8);
    let len = if r.chance(1, 10) { r.below(20_000) } else { r.below(300) } as usize;
    match r.below(16) {
        0..=3 => Case::seeded("normalize", &seed, vec![b(name(r))]),
        4 => Case::seeded("derive", &seed, vec![d, b(name(r))]),
        5 => Case::seeded("derive", &seed, vec![d, Arg::N(0)]),
        6 => Case::seeded("seal", &seed, vec![d, b(good_name(r)), b(r.bytes(len))]),
        7 => Case::seeded("seal", &seed, vec![d, Arg::N(0), b(r.bytes(len))]),
        8 | 9 => {
            let n = good_name(r);
            let mut blob = sealed(&d, n, &r.bytes(len), &seed);
            let mut to = b(n);
            match r.below(8) {
                0 => blob.truncate(r.below(blob.len() as u64 + 1) as usize),
                1 => blob.truncate(r.below(60) as usize),
                2 => {
                    let at = r.below(blob.len() as u64) as usize;
                    blob[at] ^= 1 << r.below(8);
                }
                3 => to = b(good_name(r)),
                4 => to = Arg::N(0),
                _ => {}
            }
            Case::seeded("open", &seed, vec![d, to, b(blob)])
        }
        10 => Case::seeded("decoy", &seed, vec![]),
        11 => Case::seeded("qr", &seed, vec![b(r.pick(&["OFFER", "", "A.B", "é"])), b(name(r))]),
        12 => {
            let n = *r.pick(&[0, 1, 2, 3, 4, 5, 6, 50, 599, 600, 601]);
            let route: String = (0..n).map(|_| *r.pick(b"abcXYZ0189:.-") as char).collect();
            Case::seeded("qr_route", &seed, vec![b(r.pick(&["OFFER", "", "A.B"])), b(name(r)), b(route)])
        }
        _ => Case::seeded("split_qr", &seed, vec![b(scanned(r))]),
    }
}

pub fn cases() -> Vec<Case> {
    let mut all = Vec::new();
    for n in [
        "main", " My  Vault ", "", " ", "\t\n", "ΟΔΟΣ", "ΟΔΟΣ ΑΣ'", "Σ", "aΣb", "İ", "a\u{0}", "\u{85}a\u{85}", &"é".repeat(64), &"é".repeat(65),
        &"İ".repeat(32), &"İ".repeat(33), "É", "E\u{301}",
    ] {
        all.push(Case::new("normalize", vec![b(n)]));
        all.push(Case::new("derive", vec![dev(0), b(n)]));
    }
    all.push(Case::new("normalize", vec![b([b'a', 0xFF])]));
    all.push(Case::new("derive", vec![dev(1), Arg::N(0)]));
    for n in [0usize, 1, 4091, 4092, 4093, 8188, 8189] {
        all.push(Case::seeded("seal", format!("{n}").as_bytes(), vec![dev(0), b("main"), b(vec![7; n])]));
    }
    let blob = sealed(&dev(0), "main", b"state", b"s");
    all.push(Case::new("open", vec![dev(0), b(" MAIN "), b(&blob)]));
    all.push(Case::new("open", vec![dev(0), b("other"), b(&blob)]));
    all.push(Case::new("open", vec![dev(1), b("main"), b(&blob)]));
    for len in [0, 39, 40, 41] {
        all.push(Case::new("open", vec![dev(0), b("main"), b(&blob[..len])]));
    }
    // A decoy is 4 KB to 128 KB: one short one is enough here.
    all.extend((0..60u8).map(|i| Case::seeded("decoy", &[i], vec![])).filter(|c| reference_len(c) < 9000).take(3));
    let mut r = Rng::new(8);
    all.extend(
        (0..400)
            .map(|_| random(&mut r))
            .filter(|c| c.op != "decoy" && c.args.iter().all(|a| !matches!(a, Arg::B(b) if b.len() > 9000))),
    );
    all
}

fn reference_len(c: &Case) -> usize {
    MODULE.answer(&MODULE.direct(), c).unwrap().len()
}

pub fn timed() -> Vec<(&'static str, usize, Case)> {
    let state = vec![5u8; 200_000];
    let qr = qr_with_route("OFFER", "my vault", "device.tail1234.ts.net:7001").unwrap();
    vec![
        ("normalize", 2000, Case::new("normalize", vec![b(" My  Vault ")])),
        ("derive", 20, Case::new("derive", vec![dev(0), b("main")])),
        ("derive_decoy", 20, Case::new("derive", vec![dev(0), Arg::N(0)])),
        ("decoy", 100, Case::new("decoy", vec![])),
        ("derive and seal 200 KB", 5, Case::new("seal", vec![dev(0), b("main"), b(&state)])),
        ("derive and open 200 KB", 5, Case::new("open", vec![dev(0), b("main"), b(sealed(&dev(0), "main", &state, b"s"))])),
        ("split_qr with a route", 2000, Case::new("split_qr", vec![b(qr)])),
    ]
}
