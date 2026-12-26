//! What the compiled code does with secrets, looked at while it runs: the
//! seal harness's check (harness-seal/src/bin/secrets.rs) on these modules.
//!
//!   secrets taint <blood|rust> <operation>-<curve> <n>   under valgrind (tools/taint.py)
//!       The secret inputs are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them. (n is not read.)
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern
//!       and then looks for its secrets there: what the wipes left.
//!
//! Nothing here prints a secret: only names, counts and offsets.

use std::hint::black_box;
use vsh_shares::*;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

const M: [u8; 3] = [1, 2, 3];
const X: &[u8] = b"context";
const OPS: [&str; 6] = ["random_scalar", "dkg_deal", "dkg_finalize", "reshare_deal", "reshare_finalize", "key_share_json"];

/// A 2-of-3 key generation and a reshare by 1 and 2, and what device 1 has.
struct Case {
    c: i64,
    random: Vec<u8>,
    /// Device 1's draws: the constant, the coefficient, the nonce.
    draws: [Vec<u8>; 3],
    dealings: Vec<u8>,
    mine: Vec<u8>,
    share: Vec<u8>,
    public: Vec<u8>,
    dealings2: Vec<u8>,
    mine2: Vec<u8>,
}

fn case(c: i64, n_: u64) -> Case {
    let mut r = Rng::new(0x5345_4352 + c as u64 + (n_ << 32));
    let n = if c == 384 { 48 } else { 32 };
    let one = n + 1;
    let step = if c == 25519 { 64 } else { n };
    let draw = |r: &mut Rng| { let mut v = r.bytes(step); v[0] &= 0x7f; v };
    let join = |d: &[Vec<u8>], ids: usize| [&b"["[..], &d.iter().map(|d| d[ids * one..].to_vec()).collect::<Vec<_>>().join(&b','), b"]"].concat();
    let take = |d: &[Vec<u8>]| -> Vec<u8> { d.iter().zip(M).flat_map(|(d, i)| [&[i][..], &d[1..one]].concat()).collect() };
    let mut random = vec![];
    let mut dealt = vec![];
    for i in M {
        let s = [draw(&mut r), draw(&mut r), draw(&mut r)].concat();
        dealt.push(rust::dkg_deal(c, i, 2, X, &s, &M).0.unwrap());
        if i == 1 { random = s }
    }
    let draws = [0, 1, 2].map(|k| rust::random_scalar(c, &random[k * step..(k + 1) * step]).0.unwrap());
    let (dealings, mine) = (join(&dealt, 3), take(&dealt));
    let share = rust::dkg_finalize(c, 1, 2, None, &M, X, &dealings, &mine).unwrap();
    let other: Vec<u8> = dealt.iter().zip(M).flat_map(|(d, i)| [&[i][..], &d[one + 1..2 * one]].concat()).collect();
    let share2 = rust::dkg_finalize(c, 2, 2, None, &M, X, &dealings, &other).unwrap();
    let again: Vec<_> = [&share, &share2].iter().map(|k| rust::reshare_deal(c, k, &[1, 2], 2, &random, &M).0.unwrap()).collect();
    let v: serde_json::Value = serde_json::from_slice(&share).unwrap();
    Case { c, random, draws, public: serde_json::to_vec(&v["public"]).unwrap(), dealings2: join(&again, 3), mine2: take(&again), dealings, mine, share }
}

fn call(side: &str, op: &str, k: &Case) -> i64 {
    macro_rules! both { ($f:ident ( $($a:expr),* )) => { if side == "blood" { blood::$f($($a),*) } else { rust::$f($($a),*) } }; }
    let r: Out = match op {
        "random_scalar" => both!(random_scalar(k.c, &k.random)).0,
        "dkg_deal" => both!(dkg_deal(k.c, 1, 2, X, &k.random, &M)).0,
        "dkg_finalize" => both!(dkg_finalize(k.c, 1, 2, None, &M, X, &k.dealings, &k.mine)),
        "reshare_deal" => both!(reshare_deal(k.c, &k.share, &[1, 2], 2, &k.random, &M)).0,
        "reshare_finalize" => both!(reshare_finalize(k.c, 1, &k.public, &[1, 2], 2, &M, &k.dealings2, &k.mine2)),
        "key_share_json" => both!(json(k.c, 3, &k.share)),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    };
    match r { Ok(v) => black_box(v).len() as i64, Err(e) => e }
}

// ----------------------------------------------------------------- taint

/// A memcheck client request (valgrind.h, amd64); nothing when not under it.
#[cfg(target_arch = "x86_64")]
fn request(what: u64, p: *const u8, n: usize) {
    let args: [u64; 6] = [what, p as u64, n as u64, 0, 0, 0];
    let mut _r: u64 = 0;
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") _r, inout("rdi") 0u64 => _,
        );
    }
}
#[cfg(not(target_arch = "x86_64"))]
fn request(_: u64, _: *const u8, _: usize) {
    panic!("only written for x86-64");
}

/// VG_USERREQ__MAKE_MEM_UNDEFINED
fn secret(b: &[u8]) {
    request(0x4d43_0001, b.as_ptr(), b.len());
}

/// Marks the secrets of `op`, and only those: the random bytes, the shares
/// dealt to the device. (Not a key share's JSON: reading a text looks at
/// every character of it, in Rust too.)
fn taint(side: &str, name: &str) {
    let (op, c) = name.split_once('-').unwrap();
    let mut k = case(c.parse().unwrap(), 0);
    let one = k.mine.len() / 3;
    match op {
        "random_scalar" | "dkg_deal" | "reshare_deal" => secret(&k.random),
        "dkg_finalize" => k.mine.chunks(one).for_each(|s| secret(&s[1..])),
        "reshare_finalize" => k.mine2.chunks(one).for_each(|s| secret(&s[1..])),
        _ => {}
    }
    let k = black_box(&mut k);
    let r = call(side, op, k);
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {name}: {}", if black_box(r) >= 0 { "ran" } else { "REFUSED" });
}

// --------------------------------------------------------------- residue

const AREA: usize = 256 * 1024;
const PAD: usize = 8192;
const PATTERN: u8 = 0xa5;

/// Fills AREA bytes of stack below the caller with the pattern.
#[inline(never)]
fn paint() {
    let mut a = [0u8; AREA + PAD];
    for b in a.iter_mut() {
        unsafe { std::ptr::write_volatile(b, PATTERN) };
    }
    black_box(&mut a);
}

/// Calls `f` PAD bytes further down, out of the way of what looks later.
#[inline(never)]
fn deeper(f: &mut dyn FnMut()) {
    let mut pad = [0u8; PAD];
    black_box(&mut pad);
    f();
    black_box(&mut pad);
}

/// What `f` left on the stack.
#[inline(never)]
fn left_by(f: &mut dyn FnMut(), copy: &mut [u8]) {
    let here = 0u8;
    let top = black_box(&here as *const u8 as usize) - PAD;
    paint();
    deeper(f);
    if heap::instead(copy) { return }
    // Dead stack of this thread, painted above; nothing between runs there.
    unsafe { std::ptr::copy_nonoverlapping((top - AREA + PAD) as *const u8, copy.as_mut_ptr(), copy.len()) };
}

/// Whole copies; the longest run of `needle` in one place; how many of its
/// different bytes lie in runs of 8 or more, all places together.
fn find(hay: &[u8], needle: &[u8]) -> [usize; 3] {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let (mut longest, mut seen) = (0, vec![false; needle.len()]);
    for i in 0..hay.len() - 7 {
        for at in 0..needle.len() - 7 {
            if hay[i..i + 8] != needle[at..at + 8] { continue }
            let n = hay[i..].iter().zip(&needle[at..]).take_while(|(x, y)| x == y).count();
            longest = longest.max(n);
            seen[at..at + n].fill(true);
        }
    }
    [whole, longest, seen.iter().filter(|x| **x).count()]
}

/// a - b, and a times or over a power of two, mod n, in the core's own
/// arithmetic; scalars as the curve writes them.
fn sums(c: i64, a: &[u8], minus: Option<&[u8]>, twos: i32) -> Vec<u8> {
    use p256::elliptic_curve::ff::PrimeField;
    fn of<S: PrimeField>(a: &[u8], minus: Option<&[u8]>, twos: i32) -> Vec<u8> {
        let read = |b: &[u8]| {
            let mut r = S::Repr::default();
            r.as_mut().copy_from_slice(b);
            S::from_repr(r).unwrap()
        };
        let mut x = read(a);
        if let Some(b) = minus { x -= read(b) }
        for _ in 0..twos { x = x.double() }
        for _ in twos..0 { x *= S::TWO_INV }
        x.to_repr().as_ref().to_vec()
    }
    match c {
        256 => of::<p256::Scalar>(a, minus, twos),
        384 => of::<p384::Scalar>(a, minus, twos),
        _ => of::<curve25519_dalek::Scalar>(a, minus, twos),
    }
}
fn less(c: i64, a: &[u8], b: &[u8]) -> Vec<u8> { sums(c, a, Some(b), 0) }

/// A little-endian number as five words of 52 bits: how curve25519-dalek
/// holds a scalar while it multiplies.
fn words52(b: &[u8]) -> Vec<u8> {
    let bit = |i: usize| b.get(i / 8).map_or(0, |x| (x >> (i % 8) & 1) as u64);
    (0..5).flat_map(|w| (0..52).fold(0u64, |a, i| a | bit(52 * w + i) << i).to_le_bytes()).collect()
}

/// The forms either side holds a scalar in. "Montgomery" is x R mod n, as
/// the limbs lie in memory: how Blood's and the RustCrypto scalars are held.
/// (Ed25519's are held as they are, but multiplied in that form.)
fn forms(v: &mut Vec<(String, Vec<u8>)>, c: i64, name: &str, b: &[u8]) {
    let back = |b: Vec<u8>| -> Vec<u8> { b.into_iter().rev().collect() };
    v.push((format!("{name}, bytes"), b.to_vec()));
    if c == 25519 {
        v.push((format!("{name}, Montgomery"), sums(c, b, None, 256)));
        v.push((format!("{name}, 52-bit words"), words52(b)));
        v.push((format!("{name} / 2^260, 52-bit words"), words52(&sums(c, b, None, -260))));
    } else {
        v.push((format!("{name}, limbs"), back(b.to_vec())));
        v.push((format!("{name}, Montgomery"), back(sums(c, b, None, c as i32))));
    }
}

fn thrice(c: i64, x: &[u8]) -> Vec<u8> { less(c, &sums(c, x, None, 2), x) }

fn secrets_of(op: &str, k: &Case) -> Vec<(String, Vec<u8>)> {
    let c = k.c;
    let secret = |share: &[u8]| { let v: serde_json::Value = serde_json::from_slice(share).unwrap(); rust::group(c, 11, &serde_json::to_vec(&v["secret"]).unwrap(), &[]).unwrap() };
    let one = k.mine.len() / 3;
    let mut v = vec![];
    match op {
        "random_scalar" => forms(&mut v, c, "drawn scalar", &k.draws[0]),
        "dkg_deal" => {
            forms(&mut v, c, "constant", &k.draws[0]);
            forms(&mut v, c, "coefficient", &k.draws[1]);
            forms(&mut v, c, "nonce", &k.draws[2]);
            // s = nonce + challenge x constant, and s is in the answer.
            let d: serde_json::Value = serde_json::from_slice(&rust::dkg_deal(c, 1, 2, X, &k.random, &M).0.unwrap()[3 * one..]).unwrap();
            let s = rust::group(c, 11, &serde_json::to_vec(&d["proof"]["s"]).unwrap(), &[]).unwrap();
            forms(&mut v, c, "challenge x constant", &less(c, &s, &k.draws[2]));
            forms(&mut v, c, "2 x coefficient", &sums(c, &k.draws[1], None, 1));
            forms(&mut v, c, "3 x coefficient", &thrice(c, &k.draws[1]));
        }
        "dkg_finalize" => {
            forms(&mut v, c, "a dealt share", &k.mine[1..one]);
            forms(&mut v, c, "sum of two dealt shares", &less(c, &secret(&k.share), &k.mine[2 * one + 1..]));
            forms(&mut v, c, "the key share", &secret(&k.share));
        }
        "reshare_deal" => {
            forms(&mut v, c, "the key share", &secret(&k.share));
            forms(&mut v, c, "coefficient", &k.draws[0]);
            // What it deals this device is Lagrange x share + coefficient x 1.
            forms(&mut v, c, "Lagrange x key share", &less(c, &k.mine2[1..one], &k.draws[0]));
            forms(&mut v, c, "2 x coefficient", &sums(c, &k.draws[0], None, 1));
            forms(&mut v, c, "3 x coefficient", &thrice(c, &k.draws[0]));
        }
        "reshare_finalize" => {
            forms(&mut v, c, "a dealt share", &k.mine2[1..one]);
            let new = rust::reshare_finalize(c, 1, &k.public, &[1, 2], 2, &M, &k.dealings2, &k.mine2).unwrap();
            forms(&mut v, c, "the new key share", &secret(&new));
        }
        _ => forms(&mut v, c, "the key share", &secret(&k.share)),
    }
    v
}

const CASES: u64 = 10;

fn residue() {
    let mut copy = vec![0u8; AREA];
    // Controls: a secret left there is found, half of one is found as half,
    // one wiped is not found.
    let c = in_range_bytes();
    for (name, keep, want) in [("left", 48, [1, 48, 48]), ("half wiped", 24, [0, 24, 24]), ("wiped", 0, [0, 0, 0])] {
        let mut leave = || {
            // A byte at a time and in place, so that this is the only copy.
            let mut a = [0u8; 48];
            for (a, c) in a.iter_mut().zip(&c) { unsafe { std::ptr::write_volatile(a, std::ptr::read_volatile(c)) } }
            black_box(&mut a);
            a[keep..].iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) });
        };
        left_by(&mut leave, &mut copy);
        let got = find(&copy, &c);
        println!("control, {name}: whole copies, longest run, different bytes: {got:?}");
        assert_eq!(got, want);
    }
    // And the forms: there and back again, and 1 written each way.
    let mut one = [0u8; 32];
    one[0] = 1;
    assert_eq!(sums(25519, &sums(25519, &one, None, -260), None, 260), one);
    assert_eq!(words52(&[0xff; 32])[24..], [&[0xff; 6][..], &[0x0f, 0], &[0xff; 6], &[0, 0]].concat());
    println!("\n{CASES} sets of secrets; a-b: the fewest and the most seen.\n");
    println!("| operation | secret | its bytes | Blood: whole copies | longest run | different bytes | Rust: whole copies | longest run | different bytes |\n|---|---|---|---|---|---|---|---|---|");
    heap::start();
    for op in OPS.iter().flat_map(|o| [384, 256, 25519].map(|c| format!("{o}-{c}"))) {
        // By secret, then side: the least and the most of each count.
        let mut rows: Vec<(String, usize, [[(usize, usize); 3]; 2])> = vec![];
        for n in 0..CASES {
            let k = case(op.split_once('-').unwrap().1.parse().unwrap(), n);
            let secrets = secrets_of(op.split_once('-').unwrap().0, &k);
            if n == 0 { rows = secrets.iter().map(|(name, s)| (name.clone(), s.len(), [[(usize::MAX, 0); 3]; 2])).collect() }
            for (side, name) in ["blood", "rust"].iter().enumerate() {
                let mut r = 0;
                // Twice: the first call of a thread sets things up.
                call(name, op.split_once('-').unwrap().0, &k);
                left_by(&mut || r = call(name, op.split_once('-').unwrap().0, &k), &mut copy);
                assert!(r > 0, "{name} {op}: {r}");
                for (row, (_, s)) in rows.iter_mut().zip(&secrets) {
                    for (m, x) in row.2[side].iter_mut().zip(find(&copy, s)) { *m = (m.0.min(x), m.1.max(x)) }
                }
            }
        }
        let mut none = true;
        for (name, len, got) in &rows {
            if got.iter().flatten().all(|m| m.1 == 0) { continue }
            none = false;
            let cells: Vec<String> = got.iter().flatten().map(|m| if m.0 == m.1 { m.0.to_string() } else { format!("{}-{}", m.0, m.1) }).collect();
            println!("| {op} | {name} | {len} | {} |", cells.join(" | "));
        }
        if none { println!("| {op} | (none found) | | 0 | 0 | 0 | 0 | 0 | 0 |") }
    }
}
fn in_range_bytes() -> Vec<u8> { Rng::new(77).bytes(48) }

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["taint", side, op, _] => taint(side, op),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets taint <blood|rust> <{}>-<curve> 0 | secrets residue", OPS.join("|")),
    }
}
