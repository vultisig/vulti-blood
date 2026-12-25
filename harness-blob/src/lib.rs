//! The harness for `blob` (seam/blob.h): the Rust reference, its C exports
//! and the cases. What runs them is vc-kit's.

use vb_kit::Rng;
use vc_kit::{draw, export, table, Arg, Case, Module};
use vulti_core::blob::{blob_id, folder_path, is_blob_id, open_file, seal_file, FileRef};
use vulti_core::Error;

pub const MODULE: Module =
    Module { name: "blob", reference, exports, run: |s, c| s.call("blob", &c.op, &c.args, 0), cases, random };

fn ok(parts: &[&[u8]]) -> Option<Vec<u8>> {
    Some([&[0u8][..], &parts.concat()].concat())
}

fn error(e: Error) -> Option<Vec<u8>> {
    Some(vec![match e {
        Error::Malformed => 1,
        Error::Decrypt => 2,
        Error::FileTooLarge => 6,
        _ => panic!("blob gave an error the seam has no answer for"),
    }])
}

pub fn reference(op: &str, a: &[Arg]) -> Option<Vec<u8>> {
    match op {
        "folder_path" => ok(&[folder_path(a[0].str()?).as_bytes()]),
        "id" => ok(&[blob_id(a[0].bytes()).as_bytes()]),
        "is_id" => Some(vec![a[0].str().is_some_and(is_blob_id) as u8]),
        "seal" => match seal_file(a[0].bytes(), &mut draw()) {
            Ok((blob, id, key)) => ok(&[id.as_bytes(), key.as_bytes(), &blob]),
            Err(e) => error(e),
        },
        "open" => {
            let text = |a: &Arg| String::from_utf8_lossy(a.bytes()).into_owned();
            let file = FileRef { size: a[0].number(), blob: text(&a[1]), key: text(&a[2]), ..FileRef::default() };
            match open_file(&file, a[3].bytes()) {
                Ok(p) => ok(&[&p]),
                Err(e) => error(e),
            }
        }
        _ => unreachable!("{op}"),
    }
}

export!(reference, vb_blob_folder_path = "folder_path"; b folder folder_len,);
export!(reference, vb_blob_id = "id"; b blob blob_len,);
export!(reference, vb_blob_is_id = "is_id"; b id id_len,);
export!(reference, vb_blob_seal = "seal"; b plain plain_len,);
export!(reference, vb_blob_open = "open"; n size, b id id_len, b key key_len, b blob blob_len,);
table!(vb_blob_folder_path, vb_blob_id, vb_blob_is_id, vb_blob_seal, vb_blob_open);

fn b(x: impl AsRef<[u8]>) -> Arg {
    Arg::B(x.as_ref().to_vec())
}

/// A file sealed from a seed, as `open`'s arguments.
pub fn sealed(plain: &[u8], seed: &[u8]) -> Case {
    let (blob, id, key) = seal_file(plain, &mut vulti_crypto::test_mode::Stream::new(seed)).unwrap();
    Case::seeded("open", b"-", vec![Arg::N(plain.len() as u64), b(id), b(key), b(blob)])
}

/// `c` with one thing about it wrong.
fn spoiled(r: &mut Rng, mut c: Case, what: u64) -> Case {
    let Arg::B(mut blob) = c.args[3].clone() else { unreachable!() };
    let Arg::B(mut key) = c.args[2].clone() else { unreachable!() };
    match what {
        0 => c.args[0] = Arg::N(*r.pick(&[0, 1, u64::MAX, u64::MAX - 39, c.args[0].number() + 1])),
        1 => c.args[1] = b(String::from_utf8(c.args[1].bytes().to_vec()).unwrap().to_uppercase()),
        2 => key.truncate(r.below(64) as usize),
        3 => key[r.below(64) as usize] = *r.pick(b"gG /:@`\xC3\x00"),
        4 => key.make_ascii_uppercase(),
        5 => key[r.below(64) as usize] ^= 1, // another digit, or none
        _ => {
            match what {
                6 => blob.truncate(r.below(blob.len() as u64 + 1) as usize),
                7 => blob.push(0),
                _ => {
                    let at = r.below(blob.len() as u64) as usize;
                    blob[at] ^= 1 << r.below(8);
                }
            }
            // Half of them under their own new id, so the cipher has to see it.
            if r.chance(1, 2) {
                c.args[1] = b(blob_id(&blob));
            }
            if r.chance(1, 2) {
                c.args[0] = Arg::N((blob.len() as u64).wrapping_sub(40));
            }
        }
    }
    c.args[2] = b(key);
    c.args[3] = b(blob);
    c
}

fn folder(r: &mut Rng) -> Vec<u8> {
    let parts = [
        "/", "/", "/", "Taxes", "2025", " ", "\t", ".", "..", "...", "\u{A0}", "\u{3000}", "\u{200B}", "\u{85}", "a b",
        "É", "\u{1F4C1}", "\u{1C}", "\u{2028}", "\u{FEFF}", "\0",
    ];
    let mut s: Vec<u8> = (0..r.below(12)).flat_map(|_| r.pick(&parts).as_bytes().to_vec()).collect();
    if r.chance(1, 40) {
        s.push(0xC3);
    }
    s
}

pub fn random(r: &mut Rng) -> Case {
    let seed = r.bytes(8);
    let n = if r.chance(1, 20) { r.below(70_000) } else { r.below(200) } as usize;
    let plain = r.bytes(n);
    match r.below(10) {
        0 | 1 => Case::seeded("folder_path", &seed, vec![b(folder(r))]),
        2 => Case::seeded("id", &seed, vec![b(plain)]),
        3 => {
            let mut id = blob_id(&plain).into_bytes();
            match r.below(6) {
                0 => id.truncate(r.below(65) as usize),
                1 => id[r.below(64) as usize] = r.below(256) as u8,
                2 => id.make_ascii_uppercase(),
                3 => id.push(b'a'),
                _ => {}
            }
            Case::seeded("is_id", &seed, vec![b(id)])
        }
        4 | 5 => Case::seeded("seal", &seed, vec![b(plain)]),
        6 => sealed(&plain, &seed),
        _ => {
            let what = r.below(9);
            let c = sealed(&plain, &seed);
            spoiled(r, c, what)
        }
    }
}

pub fn cases() -> Vec<Case> {
    let mut all: Vec<Case> = ["", "/", "  Taxes / /2025/", "../a/./b", "a", " a ", "a//b", "\u{A0}x\u{3000}/\u{200B}y", "é/./ü/"]
        .iter()
        .map(|f| Case::new("folder_path", vec![b(f)]))
        .collect();
    all.push(Case::new("folder_path", vec![b(b"a\xFF")]));
    for id in ["", "../../etc/passwd", &"0".repeat(64), &"a".repeat(64), &"A".repeat(64), &"g".repeat(64), &"0".repeat(65)] {
        all.push(Case::new("is_id", vec![b(id)]));
    }
    all.push(Case::new("is_id", vec![b([0xC3; 64])]));
    for n in [0usize, 1, 55, 56, 63, 64, 65, 1000, 4096] {
        let plain: Vec<u8> = (0..n).map(|i| (i * 7) as u8).collect();
        all.push(Case::new("id", vec![b(&plain)]));
        all.push(Case::seeded("seal", format!("seal {n}").as_bytes(), vec![b(&plain)]));
        all.push(sealed(&plain, format!("open {n}").as_bytes()));
    }
    let mut r = Rng::new(6);
    for i in 0..90 {
        let plain = r.bytes(40);
        let c = sealed(&plain, &[i as u8, 1]);
        all.push(spoiled(&mut r, c, i % 9));
    }
    all.extend((0..200).map(|_| random(&mut r)).filter(|c| c.args.iter().all(|a| !matches!(a, Arg::B(b) if b.len() > 5000))));
    all
}

pub fn timed() -> Vec<(&'static str, usize, Case)> {
    let (small, large) = (vec![5u8; 1000], vec![5u8; 1 << 20]);
    vec![
        ("folder_path", 5000, Case::new("folder_path", vec![b("  Taxes / /2025/")])),
        ("id: 1 KB", 1000, Case::new("id", vec![b(&small)])),
        ("seal: 1 KB", 500, Case::new("seal", vec![b(&small)])),
        ("open: 1 KB", 500, sealed(&small, b"s")),
        ("seal: 1 MB", 2, Case::new("seal", vec![b(&large)])),
        ("open: 1 MB", 2, sealed(&large, b"s")),
    ]
}
