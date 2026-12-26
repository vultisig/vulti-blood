//! Cases for the Mac app's first slice, each with what vulti-ffi answers:
//!
//!     vb-mac-cases <seed> <scale> > cases        (test.c reads them)
//!
//! The functions of vulti-ffi are called as Rust calls them: UniFFI's own
//! packing of arguments and results is not in it. All input is made up.
//!
//! One case: u32 length of the rest, u8 operation, u8 count of byte strings
//! (u32 length, bytes), u8 count of numbers (u64), then what the system's
//! random source gave (u32 length, bytes), then i32 the length of the answer
//! or -1 for none, and the answer, framed as mac.toml says. Little-endian.

use sha1::{Digest, Sha1};
use std::collections::HashMap;
use std::io::Write;
use std::sync::Mutex;
use vulti_core::totp::Totp as CoreTotp;
use vulti_ffi::*;

// ------------------------------------------------- the random source, fixed

static GIVEN: Mutex<(u64, Vec<u8>)> = Mutex::new((0, Vec::new()));

/// In the place of the C library's, for this program: what `OsRng` reads.
#[no_mangle]
pub unsafe extern "C" fn getrandom(buf: *mut u8, len: usize, _flags: u32) -> isize {
    let mut g = GIVEN.lock().unwrap();
    for i in 0..len {
        // One in 64 draws starts with bytes that no draw takes.
        let refused = g.0 % 64 == 0;
        let b = if refused { 0xff } else { mix(g.0 * 8 + i as u64) as u8 };
        *buf.add(i) = b;
        g.1.push(b);
    }
    g.0 += 1;
    len as isize
}

fn mix(x: u64) -> u64 {
    let mut z = x.wrapping_add(0x9E37_79B9_7F4A_7C15).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(1);
        mix(mix(self.0))
    }
    fn below(&mut self, n: u64) -> u64 { self.next() % n }
    fn chance(&mut self, one_in: u64) -> bool { self.below(one_in) == 0 }
    fn pick<'a, T: ?Sized>(&mut self, of: &[&'a T]) -> &'a T { of[self.below(of.len() as u64) as usize] }
}

// ---------------------------------------------------------------- frames

#[derive(Default)]
struct F(Vec<u8>);
impl F {
    fn u8(mut self, v: u8) -> F { self.0.push(v); self }
    fn bit(self, v: bool) -> F { self.u8(v as u8) }
    fn u32(mut self, v: u32) -> F { self.0.extend(v.to_le_bytes()); self }
    fn u64(mut self, v: u64) -> F { self.0.extend(v.to_le_bytes()); self }
    fn s(self, v: &str) -> F { self.b(v.as_bytes()) }
    fn b(mut self, v: &[u8]) -> F { self.0.extend((v.len() as u32).to_le_bytes()); self.0.extend(v); self }
    fn totp(self, t: &Totp) -> F {
        let a = match t.algorithm { TotpAlgorithm::Sha1 => 0, TotpAlgorithm::Sha256 => 1, TotpAlgorithm::Sha512 => 2 };
        self.s(&t.secret).s(&t.issuer).s(&t.account).u8(t.digits).u32(t.period).u8(a).u8(t.piece).bit(t.alone).bit(t.fixed)
    }
}

type Answer = Option<Vec<u8>>;

/// A result that can be an error: 0 and the result, or the error's number.
fn or_error<T>(r: Result<T, VultiError>, ok: impl Fn(F, &T) -> F) -> Answer {
    Some(match r {
        Ok(v) => ok(F::default().u8(0), &v).0,
        Err(VultiError::Malformed { reason }) => F::default().u8(1).s(&reason).0,
        Err(VultiError::NeedsSecondDevice) => F::default().u8(2).0,
        Err(VultiError::Other { reason }) => F::default().u8(3).s(&reason).0,
        Err(e) => panic!("an error the schema does not have: {e}"),
    })
}

fn case(op: u8, bytes: &[&[u8]], numbers: &[u64], answer: Answer) {
    let random = std::mem::take(&mut GIVEN.lock().unwrap().1);
    let mut f = F::default().u8(op).u8(bytes.len() as u8);
    for b in bytes { f = f.b(b); }
    f = f.u8(numbers.len() as u8);
    for n in numbers { f = f.u64(*n); }
    f = f.b(&random);
    f.0.extend(answer.as_ref().map_or(-1, |a| a.len() as i32).to_le_bytes());
    f.0.extend(answer.unwrap_or_default());
    let mut out = std::io::stdout().lock();
    out.write_all(&(f.0.len() as u32).to_le_bytes()).unwrap();
    out.write_all(&f.0).unwrap();
}

// ----------------------------------------------------------------- cases

const PIECES: [&str; 48] = [
    "password", "qwerty", "letmein", "iloveyou", "abc", "dragon", "summer", "monkey", "trustno1", "qwertyuiop", "asdfghjkl", "azerty",
    "1234567890", "1234", "4321", "zyx", "aaaa", "1111", "1987", "2024", "P@ssw0rd", "l0v3", "1qaz2wsx", "zaq1", "!@#$%", "25.12.1990",
    "1990-1-5", "19901225", "drowssap", "elizabeth", "Bridge", "Orbit", "Tiger", "482!", "Abandon", "Zoo", "é", "密", "🔑", "\u{0}", "İ", "ß",
    "netflix", "bank", "zalando", "-", " ", "ſ",
];
const HOSTS: [&str; 40] = [
    "bank.com", "www.bank.com", "netflix.com", "zalando.de", "a.b.co.uk", "10.0.0.1", "[::1]", "::1", "bücher.de", "EXAMPLE.com", "", " ", "bank.com.",
    "bank..com", "..", "bank.com:8443", "https://bank.com/x", "user@bank.com", "0x7f.1", "1.2.3", "256.1.1.1", "xn--bcher-kva.de", "a b.com", "bank.com/path?x#y",
    "-.com", "exa_mple.com",
    // What reads as a number at the end, and what is past one.
    "a.0xfffffffff", "0xfffffffff", "0x", "1.0x10", "a.0x", "08.1", "1.09", "010.1", "1.2.3.4.5", "4294967295", "4294967296", "a.4294967296", "+1.2", "1.+2",
];
const NOW: u64 = 1_800_000_000;
const DAY: u64 = 86_400;

fn password(r: &mut Rng) -> String {
    if r.chance(40) { return String::new(); }
    if r.chance(6) {
        // As the generator makes them.
        let style = PasswordStyle { words: 2 + r.below(4) as u8, digits: r.chance(2), special: r.chance(2) };
        let p = generate_password(style).unwrap();
        GIVEN.lock().unwrap().1.clear();
        return p;
    }
    if r.chance(5) { return (0..r.below(20)).map(|_| (33 + r.below(94)) as u8 as char).collect(); }
    if r.chance(300) { return r.pick(&PIECES).repeat(200); }
    (0..1 + r.below(4)).map(|_| r.pick(&PIECES)).collect()
}

fn when(r: &mut Rng) -> u64 {
    match r.below(12) {
        0 => 0,
        1 => u64::MAX - r.below(3),
        2 => NOW + r.below(400 * DAY),
        3 => NOW - 365 * DAY + r.below(5) - 2,
        4 => NOW - 180 * DAY + r.below(5) - 2,
        _ => NOW - r.below(900 * DAY),
    }
}

fn totp(r: &mut Rng) -> Totp {
    let b32 = |r: &mut Rng, n: u64| -> String { (0..n).map(|_| b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"[r.below(32) as usize] as char).collect() };
    let n = r.below(70);
    let mut secret = b32(r, n);
    if r.chance(6) { secret = r.pick(&["", "a b c d", "MZXW6===", "mzxw6ytb", "0189", "é", "GEZDGNBVGY3TQOJQ", "====", "A"]).to_string(); }
    Totp {
        secret,
        issuer: r.pick(&["", "Northbank", "Ærø \"x\"", "a:b"]).into(),
        account: r.pick(&["", "ann@bank.com", "密"]).into(),
        digits: if r.chance(5) { r.next() as u8 } else { 6 + r.below(3) as u8 },
        period: match r.below(8) { 0 => 0, 1 => r.next() as u32, 2 => 1, 3 => 60, _ => 30 },
        algorithm: [TotpAlgorithm::Sha1, TotpAlgorithm::Sha256, TotpAlgorithm::Sha512][r.below(3) as usize],
        piece: if r.chance(6) { r.next() as u8 } else { 0 },
        alone: r.chance(5),
        fixed: r.chance(8),
    }
}

fn uri(r: &mut Rng) -> String {
    let esc = |s: &str, r: &mut Rng| -> String { s.bytes().map(|b| if r.chance(5) { format!("%{b:02X}") } else { (b as char).to_string() }).collect() };
    let start = if r.chance(9) { r.pick(&["otpauth://hotp/", "OTPAUTH://TOTP/", "otpauth:/totp/", "https://totp/", "otpauth://totp", " otpauth://totp/"]) } else { "otpauth://totp/" };
    let label = r.pick(&["Northbank:ann", "Northbank%3Aann%40bank.com", "ann", "", "a:b:c", "%zz", "%C3%A9", "%ff", "x y"]);
    let mut s = format!("{start}{label}");
    let mut sep = '?';
    for _ in 0..1 + r.below(6) {
        let secret = totp(r).secret;
        let p = match r.below(9) {
            0..=3 => format!("secret={}", esc(&secret, r)),
            4 => format!("issuer={}", r.pick(&["Northbank", "A%26B", "", "a+b"])),
            5 => format!("digits={}", r.pick(&["6", "7", "8", "9", "0", "", "06", "-1", "x", "256"])),
            6 => format!("period={}", r.pick(&["30", "60", "0", "", "4294967295", "4294967296", "x"])),
            7 => format!("algorithm={}", r.pick(&["SHA1", "sha256", "SHA512", "MD5", "", "SHA-256", "HmacSHA1"])),
            _ => r.pick(&["secret", "=", "&", "SECRET=GEZDGNBVGY3TQOJQ", "encoder=steam", "secret=GEZDGNBVGY3TQOJQ#x"]).into(),
        };
        s.push(sep);
        s += &p;
        sep = if r.chance(40) { ';' } else { '&' };
    }
    s
}

fn health(r: &mut Rng, size: u64) {
    let n = r.below(size);
    let shared: Vec<String> = (0..4).map(|_| password(r)).collect();
    let mut entries: Vec<Entry> = Vec::new();
    for i in 0..n {
        let code = totp(r);
        entries.push(Entry {
            id: format!("e{}", if r.chance(30) { 0 } else { i }),
            host: r.pick(&HOSTS).into(),
            username: format!("{}{}", r.pick(&PIECES), r.pick(&["", "@bank.com"])),
            password: if r.chance(4) { shared[r.below(4) as usize].clone() } else { password(r) },
            created_at: when(r),
            updated_at: when(r),
            deleted: r.chance(12),
            retired_at: if r.chance(12) { when(r) } else { 0 },
            file: r.chance(15).then(|| FileRef { label: "".into(), name: "f".into(), mime: "".into(), size: 1, blob: "".into(), key: "".into(), folder: "".into() }),
            totp: r.chance(4).then_some(code),
            owner_code: r.chance(12),
            second_factor: r.chance(10).then(|| SecondFactor { method: "app".into(), detail: "".into() }),
            password_history: (0..r.below(3)).map(|_| PastPassword { password: "old".into(), replaced_at: when(r) }).collect(),
            // Health must not look at these; Blood is not even sent them.
            notes: r.pick(&["", "secret", "{}"]).into(),
            quick: r.chance(2),
            label: r.pick(&["", "work"]).into(),
            keeps_password: r.chance(9),
            ..Entry::default()
        });
    }
    let now = if r.chance(20) { r.pick(&[&0u64, &u64::MAX, &1]).to_owned() } else { NOW + r.below(DAY) };
    let mut ranges: HashMap<String, String> = HashMap::new();
    for e in &entries {
        if !r.chance(3) { continue; }
        let hash: String = Sha1::digest(e.password.as_bytes()).iter().map(|b| format!("{b:02X}")).collect();
        let count = r.pick(&["1", "3861493", "0", "18446744073709551615", "18446744073709551616", "x", "", " 7", "+7"]);
        let mut body = format!("0018A45C4D1DEF81644B54AB7F969B88D65:1\r\n{}:{count}", &hash[5..]);
        if r.chance(5) { body = body.to_lowercase(); }
        if r.chance(3) { body += "\r\n00D4F6E8FA6EECAD2A3AA415EEC418D38EC:0"; }
        ranges.insert(hash[..5].into(), body);
    }
    let usage: Vec<UsageRecord> = (0..r.below(4)).map(|device| {
        if r.chance(6) { return UsageRecord { device: device as u8, notes: r.pick(&["", "{}", "[]", r#"{"v":2,"since":1,"u":{}}"#, r#"{"v":1,"since":1}"#, r#"{"v":1,"since":1,"u":{"e1":[]}}"#, "é"]).into() }; }
        let today = NOW / DAY;
        let uses: Vec<String> = entries.iter().filter(|_| r.0 % 3 != 0).enumerate().map(|(i, e)| {
            let days: String = (0..mix(i as u64 + r.0) % 4).map(|k| format!(",{},{}", today - mix(r.0 + k) % 200, mix(k) % 50)).collect();
            format!("\"{}\":[{}{days}]", e.id, NOW - mix(r.0 + i as u64) % (400 * DAY))
        }).collect();
        UsageRecord { device: device as u8, notes: format!(r#"{{"v":1,"since":{},"u":{{{}}}}}"#, today - r.below(400), uses.join(",")) }
    }).collect();

    let mut e = F::default().u32(entries.len() as u32);
    for x in &entries {
        e = e.s(&x.id).s(&x.host).s(&x.username).s(&x.password).u64(x.created_at).u64(x.updated_at).bit(x.deleted).u64(x.retired_at)
            .bit(x.file.is_some()).bit(x.totp.is_some() || x.owner_code).bit(x.second_factor.is_some());
        e = match x.password_history.first() { Some(p) => e.u8(1).u64(p.replaced_at), None => e.u8(0) };
    }
    let mut rf = F::default().u32(ranges.len() as u32);
    for (k, v) in &ranges { rf = rf.s(k).s(v); }
    let mut uf = F::default().u32(usage.len() as u32);
    for u in &usage { uf = uf.s(&u.notes); }

    let p = breach_prefixes(entries.clone());
    let mut a = F::default().u32(p.len() as u32);
    for x in &p { a = a.s(x); }
    case(10, &[&e.0], &[], Some(a.0));

    let h = password_health(entries, now, ranges, usage);
    let mut a = F::default().u32(h.logins.len() as u32);
    for l in &h.logins {
        a = a.s(&l.id).u32(l.reused);
        a = match &l.weak { Some(w) => a.u8(1).s(w), None => a.u8(0) };
        a = a.bit(l.no_totp).bit(l.old).u64(l.breaches).u32(l.uses).u64(l.unused_since);
    }
    for n in [h.reused, h.weak, h.no_totp, h.old, h.breached, h.unused, h.checked, h.at_risk] { a = a.u32(n); }
    case(9, &[&e.0, &rf.0, &uf.0], &[now], Some(a.0));
}

fn main() {
    let arg = |i, d| std::env::args().nth(i).map_or(d, |a| a.parse().expect("a number"));
    let (seed, scale): (u64, u64) = (arg(1, 1), arg(2, 1));
    let r = &mut Rng(mix(seed));
    GIVEN.lock().unwrap().0 = mix(seed) >> 16;

    let d = default_password_style();
    case(1, &[], &[], Some(F::default().u8(d.words).bit(d.digits).bit(d.special).0));
    // Every style there is.
    for i in 0..1024u64 {
        let (w, d, s) = (i >> 2, i & 1, i >> 1 & 1);
        let style = || PasswordStyle { words: w as u8, digits: d == 1, special: s == 1 };
        case(3, &[], &[w, d, s], Some(F::default().s(&password_strength(style())).0));
        for _ in 0..if (2..=10).contains(&w) { 200 * scale } else { 1 } {
            let made = generate_password(style());
            let used = GIVEN.lock().unwrap().1.len();
            assert!(used > 0 || made.is_err(), "the random source was not this program's");
            case(2, &[], &[w, d, s], or_error(made, |f, p| f.s(p)));
        }
    }
    for _ in 0..40_000 * scale {
        let u = uri(r);
        case(4, &[u.as_bytes()], &[], or_error(parse_otpauth(u.clone()), |f, t| f.totp(t)));
        let mut t = totp(r);
        let key = if r.chance(3) { t.secret.to_lowercase().replace('A', " a-") } else { t.secret.clone() };
        case(5, &[key.as_bytes(), t.issuer.as_bytes(), t.account.as_bytes()], &[],
            or_error(totp_from_secret(key.clone(), t.issuer.clone(), t.account.clone()), |f, t| f.totp(t)));
        let v = if r.chance(2) { format!("{}", r.below(10_000)) } else { password(r) };
        case(6, &[v.as_bytes()], &[], totp_fixed_value(v.clone()).map(|t| F::default().totp(&t).0));
        let at = match r.below(10) { 0 => r.next(), 1 => r.below(100), 2 => u64::MAX, _ => NOW + r.below(DAY) };
        case(8, &[&F::default().totp(&t).0], &[at], or_error(totp_code(t.clone(), at), |f, c| f.s(&c.code).u32(c.period).u32(c.seconds_remaining)));
        // Two pieces of one code, or one that is not the other's.
        t.piece = 0;
        let whole: CoreTotp = t.clone().into();
        let key: [u8; 32] = std::array::from_fn(|_| r.next() as u8);
        let (x, y) = (r.below(5) as u8, r.below(5) as u8);
        let piece = |x: u8, r: &mut Rng| whole.piece_for(x, &key).ok().map(Totp::from).filter(|_| !r.chance(8)).unwrap_or_else(|| totp(r));
        let (a, b) = (piece(x, r), piece(y, r));
        case(7, &[&F::default().totp(&a).0, &F::default().totp(&b).0], &[], or_error(totp_join(a.clone(), b.clone()), |f, t| f.totp(t)));
        let mut h = r.pick(&HOSTS).to_string();
        if r.chance(2) { h.insert_str(0, r.pick(&HOSTS)); }
        if r.chance(4) { h = format!("{}.{}.{}", r.below(300), r.below(300), r.next() as u32); }
        case(11, &[h.as_bytes()], &[], change_password_url(h.clone()).map(|u| F::default().s(&u).0));
    }
    for _ in 0..6_000 * scale { health(r, 24); }
    for _ in 0..3 * scale { health(r, 4_000); }
}
