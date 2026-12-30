//! The harness for `share` (seam/share.h): the Rust reference, its C exports
//! and the cases. What runs them is vc-kit's.

use vb_kit::{Frame, Reader, Rng};
use vc_kit::{draw, export, table, Arg, Case, Module};
use vulti_core::quick::SoftwareDeviceKey;
use vulti_core::share::{digest, open_with_device, seal_to_device, UnsyncedNote};
use vulti_core::{Error, PublicKey};
use vulti_crypto::test_mode::Stream;

pub const MODULE: Module =
    Module { name: "share", reference, exports, run: |s, c| s.call("share", &c.op, &c.args, 0), cases, random };

fn answer(r: Result<Vec<u8>, Error>) -> Option<Vec<u8>> {
    Some(match r {
        Ok(b) => [&[0], &b[..]].concat(),
        Err(e) => vec![match e {
            Error::Malformed => 1,
            Error::Decrypt => 2,
            Error::BadPoint => 3,
            _ => panic!("share gave an error the seam has no answer for"),
        }],
    })
}

fn public(a: &Arg) -> Result<PublicKey, Error> {
    PublicKey::from_sec1_bytes(a.bytes()).map_err(|_| Error::BadPoint)
}

fn frame(n: &UnsyncedNote) -> Vec<u8> {
    let mut f = Frame::new();
    f.str(&n.site).str(&n.username).str(&n.kind).str(&n.by).u64(n.at);
    f.into_vec()
}

fn note(b: &[u8]) -> Option<UnsyncedNote> {
    let mut r = Reader::new(b);
    let mut text = || Some(r.str()?.to_owned());
    let (site, username, kind, by) = (text()?, text()?, text()?, text()?);
    let n = UnsyncedNote { site, username, kind, by, at: r.u64()? };
    r.finished().then_some(n)
}

pub fn reference(op: &str, a: &[Arg]) -> Option<Vec<u8>> {
    let device = || SoftwareDeviceKey::from_bytes(a[0].device()).expect("a key");
    match op {
        "seal" => answer(public(&a[0]).and_then(|p| seal_to_device(&p, a[1].bytes(), &mut draw()))),
        "open" => answer(public(&a[1]).and_then(|p| open_with_device(&device(), &p, a[2].bytes()))),
        "note_seal" => {
            let n = note(a[1].bytes())?;
            answer(public(&a[0]).and_then(|p| n.seal(&p, &mut draw())))
        }
        "note_open" => answer(public(&a[1]).and_then(|p| Ok(frame(&UnsyncedNote::open(&device(), &p, a[2].bytes())?)))),
        "digest" => {
            let mut r = Reader::new(a[0].bytes());
            let n = r.u32()?;
            let parts = (0..n).map(|_| Some(r.bytes()?.to_vec())).collect::<Option<Vec<_>>>()?;
            if !r.finished() {
                return None;
            }
            answer(Ok(digest(&parts).into_bytes()))
        }
        _ => unreachable!("{op}"),
    }
}

export!(reference, vb_share_seal = "seal"; b recipient recipient_len, b plain plain_len,);
export!(reference, vb_share_open = "open"; n device, b own own_len, b sealed sealed_len,);
export!(reference, vb_share_note_seal = "note_seal"; b recipient recipient_len, b note note_len,);
export!(reference, vb_share_note_open = "note_open"; n device, b own own_len, b sealed sealed_len,);
export!(reference, vb_share_digest = "digest"; b parts parts_len,);
table!(vb_share_seal, vb_share_open, vb_share_note_seal, vb_share_note_open, vb_share_digest);

pub fn b(x: impl AsRef<[u8]>) -> Arg {
    Arg::B(x.as_ref().to_vec())
}

/// One of a few device keys.
pub fn key(n: u8) -> [u8; 32] {
    [n + 1; 32]
}

/// Its public half, short or whole.
pub fn own(n: u8, whole: bool) -> Vec<u8> {
    use p256::elliptic_curve::sec1::ToSec1Point;
    let p = SoftwareDeviceKey::from_bytes(key(n)).unwrap().public_key().unwrap();
    p.to_sec1_point(!whole).as_bytes().to_vec()
}

fn sealed(n: u8, plain: &[u8], seed: &[u8]) -> Vec<u8> {
    seal_to_device(&PublicKey::from_sec1_bytes(&own(n, false)).unwrap(), plain, &mut Stream::new(seed)).unwrap()
}

/// `plain` sealed to a device key, as `open`'s arguments.
pub fn open(op: &str, n: u8, plain: &[u8], seed: &[u8]) -> Case {
    Case::seeded(op, b"-", vec![Arg::Dev(key(n)), b(own(n, false)), b(sealed(n, plain, seed))])
}

/// `c` with one thing about it wrong.
fn spoiled(r: &mut Rng, mut c: Case) -> Case {
    let mut sealed = c.args[2].bytes().to_vec();
    match r.below(10) {
        0 => c.args[0] = Arg::Dev(key(r.below(4) as u8)),
        1 => c.args[1] = b(own(r.below(4) as u8, r.chance(1, 2))),
        2 => c.args[1] = b(bad_point(r)),
        3 | 4 => sealed.truncate(r.below(sealed.len() as u64 + 1) as usize),
        5 => sealed[0] = r.below(8) as u8,
        6 => {
            let at = r.below(33) as usize;
            sealed[at] ^= 1 << r.below(8);
        }
        7 => sealed.push(0),
        _ => {
            let at = r.below(sealed.len() as u64) as usize;
            sealed[at] ^= 1 << r.below(8);
        }
    }
    c.args[2] = b(sealed);
    c
}

fn bad_point(r: &mut Rng) -> Vec<u8> {
    let mut p = own(0, r.chance(1, 2));
    match r.below(5) {
        0 => p.clear(),
        1 => p.truncate(r.below(p.len() as u64) as usize),
        2 => p[0] = r.below(256) as u8,
        3 => p = vec![0; *r.pick(&[1, 33, 65])],
        _ => {
            let at = 1 + r.below(p.len() as u64 - 1) as usize;
            p[at] ^= 1;
        }
    }
    p
}

fn words(r: &mut Rng) -> String {
    let n = *r.pick(&[0, 1, 5, 12, 22, 23, 24, 60, 300]);
    let mut s = r.text(n);
    if r.chance(1, 3) {
        s.push_str(r.pick(&["\"", "\\", "\n", "\u{0}", "\u{1f}", "\u{7f}", "\u{2028}", "/", "😀"]));
    }
    s
}

pub fn random_note(r: &mut Rng) -> UnsyncedNote {
    let at = *r.pick(&[0, 1, 1_700_000_000, u64::MAX]);
    let kind = if r.chance(1, 8) { words(r) } else { r.pick(&["add", "edit", "passkey", "file", "used"]).to_string() };
    UnsyncedNote { site: words(r), username: words(r), kind, at, by: if r.chance(1, 2) { String::new() } else { words(r) } }
}

/// What a note's JSON may be, and nearly be.
const PLAIN: &[&str] = &[
    r#"{"t":"vulti/unsynced","v":1,"site":"bank.example","username":"alice","kind":"add","at":7}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"bank.example","username":"alice","kind":"add","at":7,"by":"Mac"}   "#,
    r#" {"at":7,"kind":"later","x":[1,{"y":"\ud800"}],"username":"\u0061\n\ud83d\ude00","site":"","v":1,"t":"vulti\/unsynced"}"#,
    r#"["vulti/unsynced",1,"s","u","add",7]"#,
    r#"["vulti/unsynced",1,"s","u","add",7,"Mac"]"#,
    r#"["vulti/unsynced",1,"s","u","add",7,"Mac",1]"#,
    r#"["vulti/unsynced",1,"s","u","add"]"#,
    r#"{"t":"vulti/unsynced","v":2,"site":"s","username":"u","kind":"add","at":7}"#,
    r#"{"t":"vulti/unsynced","v":1.0,"site":"s","username":"u","kind":"add","at":7}"#,
    r#"{"t":"vulti/unsynced","v":257,"site":"s","username":"u","kind":"add","at":7}"#,
    r#"{"t":"vulti/other","v":1,"site":"s","username":"u","kind":"add","at":7}"#,
    r#"{"v":1,"site":"s","username":"u","kind":"add","at":7}"#,
    r#"{"v":1,"vault":"00","roster":{},"from":"Mac","member":"m1","seq":5,"logins":[]}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"s","username":"u","kind":"add","at":-1}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"s","username":"u","kind":"add","at":18446744073709551616}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"s","username":"u","kind":"add","at":7,"by":null}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"s","username":"u","kind":"add","at":7,"at":7}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"\ud800","username":"u","kind":"add","at":7}"#,
    r#"{"t":"vulti/unsynced","v":1,"site":"s","username":"u","kind":"add","at":7}x"#,
    r#"{"t":"vulti/unsynced","v":1,"site":7,"username":"u","kind":"add","at":7}"#,
    "",
    "    ",
    "null",
];

fn parts(r: &mut Rng) -> Vec<u8> {
    let mut f = Frame::new();
    let n = r.below(6) as u32;
    f.u32(n);
    for _ in 0..n {
        let len = r.below(90) as usize;
        f.bytes(&r.bytes(len));
    }
    f.into_vec()
}

pub fn random(r: &mut Rng) -> Case {
    let seed = r.bytes(8);
    let n = r.below(4) as u8;
    let len = if r.chance(1, 20) { r.below(70_000) } else { r.below(300) } as usize;
    match r.below(12) {
        0 | 1 => {
            let to = if r.chance(1, 6) { bad_point(r) } else { own(n, r.chance(1, 2)) };
            Case::seeded("seal", &seed, vec![b(to), b(r.bytes(len))])
        }
        2 => open("open", n, &r.bytes(len), &seed),
        3 | 4 => {
            let c = open("open", n, &r.bytes(len), &seed);
            spoiled(r, c)
        }
        5 | 6 => {
            let to = if r.chance(1, 8) { bad_point(r) } else { own(n, r.chance(1, 2)) };
            let mut f = frame(&random_note(r));
            if r.chance(1, 8) {
                r.damage(&mut f);
            }
            Case::seeded("note_seal", &seed, vec![b(to), b(f)])
        }
        7 => {
            let p = PublicKey::from_sec1_bytes(&own(n, false)).unwrap();
            let s = random_note(r).seal(&p, &mut Stream::new(&seed)).unwrap();
            let c = Case::seeded("note_open", b"-", vec![Arg::Dev(key(n)), b(own(n, false)), b(s)]);
            if r.chance(1, 4) { spoiled(r, c) } else { c }
        }
        8 | 9 => {
            let mut plain = r.pick(PLAIN).as_bytes().to_vec();
            if r.chance(1, 2) {
                r.damage(&mut plain);
            }
            open("note_open", n, &plain, &seed)
        }
        _ => {
            let mut p = parts(r);
            if r.chance(1, 6) {
                r.damage(&mut p);
            }
            Case::seeded("digest", &seed, vec![b(p)])
        }
    }
}

pub fn cases() -> Vec<Case> {
    let mut all = Vec::new();
    for n in 0..24u8 {
        // Many keys, so both signs of the shared point's y are met.
        let plain = vec![n; n as usize * 13];
        all.push(Case::seeded("seal", &[n, 1], vec![b(own(n, n % 2 == 0)), b(&plain)]));
        all.push(open("open", n, &plain, &[n, 2]));
    }
    all.extend(PLAIN.iter().map(|p| open("note_open", 1, p.as_bytes(), p.as_bytes())));
    // Sealed for something else: a device package's label.
    let other = vulti_core::device::seal_to_own_device(
        &PublicKey::from_sec1_bytes(&own(1, false)).unwrap(),
        PLAIN[0].as_bytes(),
        &mut Stream::new(b"other"),
    );
    for op in ["open", "note_open"] {
        all.push(Case::seeded(op, b"-", vec![Arg::Dev(key(1)), b(own(1, false)), b(other.as_ref().unwrap())]));
    }
    for site in ["", "a", &"s".repeat(180), &"s".repeat(200), &"s".repeat(700), "\u{0}\u{1}\"\\\n\u{7f}é"] {
        let n = UnsyncedNote { site: site.into(), username: "alice".into(), kind: "add".into(), at: 7, by: String::new() };
        all.push(Case::seeded("note_seal", b"note", vec![b(own(2, false)), b(frame(&n))]));
    }
    for p in [&[][..], &[0, 0, 0, 0], &[1, 0, 0, 0, 0, 0, 0, 0], &[1, 0, 0, 0], &[0xFF; 4], &[0, 0, 0, 0, 1]] {
        all.push(Case::new("digest", vec![b(p)]));
    }
    let mut r = Rng::new(7);
    all.extend((0..350).map(|_| random(&mut r)).filter(|c| c.args.iter().all(|a| !matches!(a, Arg::B(b) if b.len() > 5000))));
    all
}

pub fn a_note(site: &str, username: &str, by: &str) -> Vec<u8> {
    frame(&UnsyncedNote { site: site.into(), username: username.into(), kind: "add".into(), at: 7, by: by.into() })
}

pub fn timed() -> Vec<(&'static str, usize, Case)> {
    let large = vec![5u8; 100_000];
    let note = a_note("bank.example", "alice@example.com", "Kitchen Mac");
    let mut r = Rng::new(3);
    let mut f = Frame::new();
    f.u32(200);
    for _ in 0..200 {
        f.bytes(&r.bytes(400));
    }
    vec![
        ("seal: 100 KB", 10, Case::new("seal", vec![b(own(1, false)), b(&large)])),
        ("open: 100 KB", 10, open("open", 1, &large, b"s")),
        ("note_seal", 20, Case::new("note_seal", vec![b(own(1, false)), b(&note)])),
        ("note_open", 20, open("note_open", 1, PLAIN[1].as_bytes(), b"s")),
        ("digest: 200 logins", 50, Case::new("digest", vec![b(f.into_vec())])),
    ]
}
