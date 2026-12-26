//! What the compiled pq_identity port does with its secrets: harness-ct's
//! program (src/main.rs there, whose text this mostly is) for this package.
//! Not a feature of harness-ct, whose lock would then need all of the core.
//!
//!   secrets list
//!   secrets taint|plain <blood|rust> <operation>   under valgrind (harness-ct/tools/taint.py)
//!   secrets residue
//!
//! Prints names, counts and offsets, never a secret.

use std::hint::black_box;
use std::ops::Range;

#[path = "../../../harness-ct/heap.rs"]
mod heap;

type Bufs = [Vec<u8>];

/// One public call: its inputs, which bytes of them are secret, and the
/// secrets (given and computed on the way) to look for afterwards.
struct Op {
    name: &'static str,
    bufs: Vec<Vec<u8>>,
    secret: Vec<(usize, Range<usize>)>,
    needles: Vec<(&'static str, Vec<u8>)>,
    call: fn(&str, &Bufs) -> i64,
}

/// A fixed stream of test bytes (splitmix64); not a secret.
struct Seq(u64);
impl Seq {
    fn bytes(&mut self, n: usize) -> Vec<u8> {
        (0..n)
            .map(|_| {
                self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
                let z = (self.0 ^ (self.0 >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
                (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb) as u8 ^ (z >> 56) as u8
            })
            .collect()
    }
}

macro_rules! side {
    ($s:expr, $b:expr, $r:expr) => {
        if $s == "blood" { $b } else { $r }
    };
}

mod port {
    use super::*;
    use vq_pqid::{blood, rust, PUBLIC_LEN, SIG_LEN};
    fn shake<const N: usize>(parts: &[&[u8]]) -> Vec<u8> {
        libcrux_sha3::shake256::<N>(&parts.concat()).to_vec()
    }
    fn sign(s: &str, b: &Bufs) -> i64 {
        let mut sig = vec![0; SIG_LEN];
        // Blood wipes the randomness it is lent.
        side!(s, blood::sign(&b[0], &b[1], &mut b[2].clone(), &mut sig), rust::sign(&b[0], &b[1], &b[2], &mut sig)) as i64
    }
    pub fn ops() -> Vec<Op> {
        let mut s = Seq(3);
        let seed = s.bytes(32);
        let mut pk = vec![0; PUBLIC_LEN];
        rust::public(&seed, &mut pk);
        // FIPS 204: rho, rho' and K; and s1's first coefficients, 4 - z for
        // each half-byte z under 9 of SHAKE256(rho' || 0), packed as the z.
        let expanded = shake::<128>(&[&seed, &[6, 5]]);
        assert_eq!(pk[..32], expanded[..32]);
        let key = expanded[96..].to_vec();
        let z: Vec<u8> = shake::<136>(&[&expanded[32..96], &[0, 0]]).iter().flat_map(|b| [b & 15, b >> 4]).filter(|z| *z < 9).collect();
        let packed: Vec<u8> = z[..64].chunks(2).map(|c| c[0] | c[1] << 4).collect();
        let s1: Vec<u8> = z[..8].iter().flat_map(|z| (4 - *z as i32).to_le_bytes()).collect();
        let mine = vec![("seed", seed.clone()), ("rho'", expanded[32..96].to_vec()), ("K", key.clone()),
            ("s1, 32 packed bytes", packed), ("s1, 8 coefficients", s1)];
        let mut v = vec![Op { name: "public", bufs: vec![seed.clone()], secret: vec![(0, 0..32)], needles: mine.clone(),
            call: |s, b| { let mut pk = vec![0; PUBLIC_LEN]; side!(s, blood::public(&b[0], &mut pk), rust::public(&b[0], &mut pk)) as i64 } }];
        // Several messages, so that signatures with refused attempts are among them.
        for name in ["sign_a", "sign_b", "sign_c", "sign_d"] {
            let (msg, rnd) = (s.bytes(97), s.bytes(32));
            let mu = shake::<64>(&[&shake::<64>(&[&pk]), &[0, 11], b"vulti/id/v3", &msg]);
            let mut needles = mine.clone();
            needles.push(("randomness", rnd.clone()));
            needles.push(("rho''", shake::<64>(&[&key, &rnd, &mu])));
            v.push(Op { name, bufs: vec![seed.clone(), msg, rnd], secret: vec![(0, 0..32), (2, 0..32)], needles, call: sign });
        }
        v
    }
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

/// The one call that is watched: tools/taint.py turns callgrind on in it.
#[inline(never)]
#[no_mangle]
extern "C" fn vct_watched(op: &Op, side: u64) -> i64 {
    black_box((op.call)(if side == 0 { "blood" } else { "rust" }, &op.bufs))
}

fn once(side: &str, name: &str, mark: bool) {
    let op = black_box(port::ops().into_iter().find(|o| o.name == name).unwrap_or_else(|| panic!("no operation {name}")));
    if mark {
        for (b, r) in &op.secret {
            // VG_USERREQ__MAKE_MEM_UNDEFINED
            request(0x4d43_0001, op.bufs[*b][r.clone()].as_ptr(), r.len());
        }
    }
    let r = vct_watched(&op, (side != "blood") as u64);
    // VG_USERREQ__MAKE_MEM_DEFINED
    request(0x4d43_0002, &r as *const i64 as *const u8, 8);
    println!("{side} {name}: answer {}", black_box(r));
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

/// Whole copies; the longest run of its bytes, of 8 or more; and how many of
/// its bytes can be put together from all such runs, which is what tells how
/// bad it is (as harness-passkey counts).
fn find(hay: &[u8], needle: &[u8]) -> (usize, usize, usize) {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let (mut longest, mut seen, mut i) = (0, vec![false; needle.len()], 0);
    while i + 8 <= hay.len() {
        let Some(at) = needle.windows(8).position(|x| x == &hay[i..i + 8]) else { i += 1; continue };
        let n = hay[i..].iter().zip(&needle[at..]).take_while(|(x, y)| x == y).count();
        longest = longest.max(n);
        seen[at..at + n].fill(true);
        i += n;
    }
    (whole, longest, seen.iter().filter(|x| **x).count())
}

fn residue() {
    let mut copy = vec![0u8; AREA];
    let known = Seq(77).bytes(32);
    // Controls: a secret left there is found, one wiped is not.
    for wiped in [false, true] {
        let mut leave = || {
            let mut a: [u8; 32] = known.clone().try_into().unwrap();
            black_box(&mut a);
            if wiped { a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &known).0);
        assert_eq!(find(&copy, &known).0 == 0, wiped);
    }
    println!("\n| operation | secret | Blood: whole copies / longest run / bytes in all | Rust |\n|---|---|---|---|");
    heap::start();
    for op in port::ops() {
        let got = ["blood", "rust"].map(|side| {
            // Twice: the first call of a thread sets things up.
            (op.call)(side, &op.bufs);
            left_by(&mut || { black_box((op.call)(side, &op.bufs)); }, &mut copy);
            // The harness itself touched the stack, so the search can work.
            assert!(copy.iter().any(|b| *b != PATTERN));
            // Deepest byte that is not the pattern: it must not be the edge.
            assert!(copy[0] == PATTERN && copy[1] == PATTERN, "{}: used more than AREA", op.name);
            op.needles.iter().map(|(_, s)| find(&copy, s)).collect::<Vec<_>>()
        });
        for (i, (name, _)) in op.needles.iter().enumerate() {
            let (b, r) = (got[0][i], got[1][i]);
            println!("| {} | {name}, {} bytes | {} / {} / {} | {} / {} / {} |", op.name, op.needles[i].1.len(), b.0, b.1, b.2, r.0, r.1, r.2);
        }
    }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(|s| s.as_str()).collect::<Vec<_>>()[..] {
        ["list"] => port::ops().iter().for_each(|o| println!("{}", o.name)),
        ["taint", side, op] => once(side, op, true),
        ["plain", side, op] => once(side, op, false),
        ["residue"] => std::thread::Builder::new().stack_size(8 << 20).spawn(residue).unwrap().join().unwrap(),
        _ => panic!("secrets list | taint|plain <blood|rust> <operation> | residue"),
    }
}
