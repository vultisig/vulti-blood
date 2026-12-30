//! The harness for `device` (seam/device.h): the Rust reference, its C
//! exports and the cases. What runs them is vc-kit's; the entries are
//! harness/merge's, made more like what a package is cut from.

use p256::elliptic_curve::sec1::ToSec1Point;
use vb_kit::{Frame, Reader, Rng};
use vb_merge::gen::{entry, loose};
use vc_kit::{draw, export, table, Arg, Case, Module};
use vulti_core::device::{changed_since, open_on_own_device, quick_view, seal_to_own_device};
use vulti_core::item::Item;
use vulti_core::quick::{normalize_host, SoftwareDeviceKey};
use vulti_core::vault::Entry;
use vulti_core::{Error, PublicKey};
use vulti_crypto::test_mode::Stream;

pub const MODULE: Module =
    Module { name: "device", reference, exports, run: |s, c| s.call("device", &c.op, &c.args, 0), cases, random };

fn answer(r: Result<Vec<u8>, Error>) -> Option<Vec<u8>> {
    Some(match r {
        Ok(b) => [&[0], &b[..]].concat(),
        Err(e) => vec![match e {
            Error::Malformed => 1,
            Error::Decrypt => 2,
            Error::BadPoint => 3,
            _ => panic!("device gave an error the seam has no answer for"),
        }],
    })
}

fn public(a: &Arg) -> Result<PublicKey, Error> {
    PublicKey::from_sec1_bytes(a.bytes()).map_err(|_| Error::BadPoint)
}

fn entries(b: &[u8]) -> Option<Vec<Entry>> {
    let mut r = Reader::new(b);
    let n = r.u32()?;
    let all = (0..n).map(|_| serde_json::from_slice(r.bytes()?).ok()).collect::<Option<Vec<_>>>()?;
    r.finished().then_some(all)
}

/// The names of a DOMAINS frame are read, and the reference then asks its own
/// list.
fn domains(b: &[u8]) -> Option<()> {
    let mut r = Reader::new(b);
    for _ in 0..r.u32()? {
        r.str()?;
        r.str()?;
    }
    r.finished().then_some(())
}

pub fn frame(all: &[Vec<u8>]) -> Vec<u8> {
    let mut f = Frame::new();
    f.u32(all.len() as u32);
    all.iter().for_each(|e| {
        f.bytes(e);
    });
    f.into_vec()
}

pub fn reference(op: &str, a: &[Arg]) -> Option<Vec<u8>> {
    match op {
        "seal" => answer(public(&a[0]).and_then(|p| seal_to_own_device(&p, a[1].bytes(), &mut draw()))),
        "open" => {
            let key = SoftwareDeviceKey::from_bytes(a[0].device()).expect("a key");
            answer(public(&a[1]).and_then(|p| open_on_own_device(&key, &p, a[2].bytes())))
        }
        "quick_view" => {
            domains(a[1].bytes())?;
            let view = quick_view(&entries(a[0].bytes())?);
            Some(frame(&view.iter().map(|e| serde_json::to_vec(e).unwrap()).collect::<Vec<_>>()))
        }
        "changed_since" => {
            let mut r = Reader::new(a[2].bytes());
            let n = r.u32()?;
            let mine = (0..n).map(|_| Some(r.str()?.to_owned())).collect::<Option<Vec<_>>>()?;
            if !r.finished() {
                return None;
            }
            Some(changed_since(&entries(a[0].bytes())?, a[1].number(), &mine).to_le_bytes().to_vec())
        }
        _ => unreachable!("{op}"),
    }
}

export!(reference, vb_device_seal = "seal"; b recipient recipient_len, b plain plain_len,);
export!(reference, vb_device_open = "open"; n key, b own own_len, b sealed sealed_len,);
export!(reference, vb_device_quick_view = "quick_view"; b entries entries_len, b domains domains_len,);
export!(reference, vb_device_changed_since = "changed_since"; b entries entries_len, n seen, b mine mine_len,);
table!(vb_device_seal, vb_device_open, vb_device_quick_view, vb_device_changed_since);

pub fn b(x: impl AsRef<[u8]>) -> Arg {
    Arg::B(x.as_ref().to_vec())
}

pub fn key(n: u8) -> [u8; 32] {
    [n + 1; 32]
}

pub fn own(n: u8, whole: bool) -> Vec<u8> {
    let p = SoftwareDeviceKey::from_bytes(key(n)).unwrap().public_key().unwrap();
    p.to_sec1_point(!whole).as_bytes().to_vec()
}

pub fn open(n: u8, plain: &[u8], seed: &[u8]) -> Case {
    let p = PublicKey::from_sec1_bytes(&own(n, false)).unwrap();
    let sealed = seal_to_own_device(&p, plain, &mut Stream::new(seed)).unwrap();
    Case::seeded("open", b"-", vec![Arg::Dev(key(n)), b(own(n, false)), b(sealed)])
}

/// `quick_view` of these entries' JSON, with what the public suffix list says
/// of their hosts.
pub fn view(docs: &[Vec<u8>], seed: &[u8]) -> Case {
    let mut known: Vec<(String, String)> = Vec::new();
    for e in docs.iter().filter_map(|d| serde_json::from_slice::<Entry>(d).ok()) {
        for h in std::iter::once(&e.host).chain(&e.alt_hosts) {
            let name = h.trim().trim_end_matches('.').to_ascii_lowercase();
            if let Ok(domain) = normalize_host(&name) {
                if !known.iter().any(|(n, _)| *n == name) {
                    known.push((name, domain));
                }
            }
        }
    }
    let mut f = Frame::new();
    f.u32(known.len() as u32);
    for (n, d) in &known {
        f.str(n).str(d);
    }
    Case::seeded("quick_view", seed, vec![b(frame(docs)), b(f.into_vec())])
}

const FIELDS: [&str; 16] = [
    "document", "name", "number", "issuer", "issued", "expires", "ssid", "password", "public_key", "key_id", "signer", "private_key",
    "network", "cardholder", "expiry", "pin",
];

fn an_item(r: &mut Rng) -> Item {
    let mut it = Item::default();
    it.kind = r.pick(&["card", "card", "identity", "wifi", "note", "ssh", "secret", "later", ""]).to_string();
    it.title = r.pick(&["", "Travel", " x "]).to_string();
    it.folder = r.pick(&["", "Taxes"]).to_string();
    for f in FIELDS {
        if r.chance(1, 2) {
            let v = r.pick(&["", " ", "\u{A0}", "4242 4242", " padded\u{3000}", "long enough to be in a block of its own", "\"q\"\n"]);
            it.fields.insert(f.into(), v.to_string());
        }
    }
    it
}

/// An entry of harness/merge's, with the parts a package looks at more often.
fn an_entry(r: &mut Rng) -> Entry {
    let id = *r.pick(&["a", "b", "c", "d", ""]);
    let mut e: Entry = serde_json::from_value(serde_json::to_value(entry(r, id)).unwrap()).unwrap();
    if r.chance(1, 2) {
        e.item = r.chance(2, 3).then(|| an_item(r));
    }
    if e.item.is_some() && r.chance(3, 4) {
        e.quick = false;
    }
    if let Some(t) = &mut e.totp {
        t.piece = *r.pick(&[0, 1, 2]);
        t.alone = r.chance(1, 4);
        t.fixed = r.chance(1, 2);
    }
    e.deleted = r.chance(1, 10);
    e
}

fn docs(r: &mut Rng) -> Vec<Vec<u8>> {
    (0..r.below(6))
        .map(|_| {
            let e = an_entry(r);
            if r.chance(1, 3) {
                loose(r, &serde_json::from_value(serde_json::to_value(&e).unwrap()).unwrap())
            } else {
                serde_json::to_vec(&e).unwrap()
            }
        })
        .collect()
}

pub fn random(r: &mut Rng) -> Case {
    let seed = r.bytes(8);
    let n = r.below(4) as u8;
    let len = if r.chance(1, 20) { r.below(70_000) } else { r.below(300) } as usize;
    match r.below(16) {
        0 => Case::seeded("seal", &seed, vec![b(own(n, r.chance(1, 2))), b(r.bytes(len))]),
        1 => open(n, &r.bytes(len), &seed),
        2 | 3 => {
            let mut c = open(n, &r.bytes(len), &seed);
            let mut s = c.args[2].bytes().to_vec();
            match r.below(5) {
                0 => c.args[0] = Arg::Dev(key(r.below(4) as u8)),
                1 => c.args[1] = b(own(r.below(4) as u8, r.chance(1, 2))),
                2 => c.args[1] = b(r.bytes(33)),
                3 => s.truncate(r.below(s.len() as u64 + 1) as usize),
                _ => {
                    let at = r.below(s.len() as u64) as usize;
                    s[at] ^= 1 << r.below(8);
                }
            }
            c.args[2] = b(s);
            c
        }
        4..=11 => view(&docs(r), &seed),
        12 => {
            let mut c = view(&docs(r), &seed);
            let at = r.below(2) as usize;
            let mut bytes = c.args[at].bytes().to_vec();
            r.damage(&mut bytes);
            c.args[at] = b(bytes);
            // The reference has its own list: only a frame that lacks nothing,
            // or is none, asks the two the same.
            if at == 1 || entries(c.args[0].bytes()).is_some() {
                let docs = docs(r);
                let good = view(&docs, &seed);
                let mut broken = good.args[1].bytes().to_vec();
                broken.push(0);
                return Case::seeded("quick_view", &seed, vec![good.args[0].clone(), b(broken)]);
            }
            c
        }
        _ => {
            let mut mine = Frame::new();
            let n = r.below(4) as u32;
            mine.u32(n);
            (0..n).for_each(|_| {
                mine.str(r.pick(&["a", "b", "x", ""]));
            });
            let mut mine = mine.into_vec();
            if r.chance(1, 8) {
                r.damage(&mut mine);
            }
            let seen = *r.pick(&[0, 1, 5, 10, 20, 1_728_000_000, u64::MAX - 1, u64::MAX]);
            Case::seeded("changed_since", &seed, vec![b(frame(&docs(r))), Arg::N(seen), b(mine)])
        }
    }
}

/// By hand: what each fix is about, and one of each kind.
fn by_hand() -> Vec<Vec<u8>> {
    let e = |rest: &str| {
        format!(r#"{{"id":"a","host":"bank.com","username":"alice","password":"","notes":"n","quick":false,"updated_at":5{rest}}}"#).into_bytes()
    };
    let file = r#","file":{"label":"Tax","name":"t.pdf","mime":"m","size":9,"blob":"b","key":"k","folder":"Taxes/2025"}"#;
    let item = |kind: &str, fields: &str| format!(r#","item":{{"kind":"{kind}","title":"T","fields":{{{fields}}},"folder":"F"}}"#);
    let card = item("card", r#""number":" 4242 ","cardholder":"J","pin":"1234","cvv":"999""#);
    vec![
        e(file),
        e(&card),
        e(&item("card", r#""number":" ","cardholder":"J""#)),
        e(&item("card", r#""cardholder":"J""#)),
        e(&(card.clone() + file)),
        e(&(item("wifi", r#""ssid":" home ","password":"p","security":"WPA""#) + file)),
        e(&(item("secret", r#""value":"s""#) + file)),
        e(&item("secret", r#""value":"s""#)),
        e(&item("note", "")),
        e(&item("ssh", r#""public_key":"ssh-ed25519 A me","private_key":"P","passphrase":"Q","key_id":"7","signer":"two""#)),
    ]
}

pub fn cases() -> Vec<Case> {
    let mut all = Vec::new();
    for n in 0..12u8 {
        let plain = vec![n; n as usize * 13];
        all.push(Case::seeded("seal", &[n, 1], vec![b(own(n, n % 2 == 0)), b(&plain)]));
        all.push(open(n, &plain, &[n, 2]));
    }
    // A share package is no device package.
    let share = vulti_core::share::seal_to_device(&PublicKey::from_sec1_bytes(&own(1, false)).unwrap(), b"x", &mut Stream::new(b"s"));
    all.push(Case::new("open", vec![Arg::Dev(key(1)), b(own(1, false)), b(share.unwrap())]));
    let hand = by_hand();
    all.extend(hand.iter().map(|d| view(std::slice::from_ref(d), b"")));
    all.push(view(&hand, b""));
    let mut r = Rng::new(9);
    all.extend((0..500).map(|_| random(&mut r)).filter(|c| c.args.iter().all(|a| !matches!(a, Arg::B(b) if b.len() > 9000))));
    all
}

/// The entries of a vault of `n` logins.
fn vault(n: usize) -> Vec<Vec<u8>> {
    let mut r = Rng::new(4);
    (0..n)
        .map(|i| {
            let e = Entry {
                id: format!("{i:032x}"),
                host: "accounts.example.com".into(),
                username: "someone@example.com".into(),
                password: r.ascii(20),
                notes: r.ascii(80),
                quick: true,
                updated_at: 5 + i as u64,
                alt_hosts: vec!["example.org".into()],
                ..Entry::default()
            };
            serde_json::to_vec(&e).unwrap()
        })
        .collect()
}

pub fn timed() -> Vec<(&'static str, usize, Case)> {
    let large = vec![5u8; 100_000];
    vec![
        ("seal: 100 KB", 10, Case::new("seal", vec![b(own(1, false)), b(&large)])),
        ("open: 100 KB", 10, open(1, &large, b"s")),
        ("quick_view: 200 logins", 5, view(&vault(200), b"")),
        ("quick_view: 200 items", 5, view(&by_hand().into_iter().cycle().take(200).collect::<Vec<_>>(), b"")),
        ("changed_since: 200 logins", 5, Case::new("changed_since", vec![b(frame(&vault(200))), Arg::N(100), b([0; 4])])),
    ]
}
