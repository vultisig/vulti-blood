//! What the compiled code does with secrets, looked at while it runs (the
//! checks of harness-vault, for a sync), as harness-ct's tools ask for it:
//!
//!   secrets list
//!   secrets taint <blood|rust> <operation>   under valgrind (../harness-ct/tools/taint.py)
//!       The session's m and k are marked "undefined" for memcheck, which then
//!       reports every branch on, and every address made from, anything
//!       computed from them: every key of the session.
//!   secrets plain <blood|rust> <operation>   the same, nothing marked (static_x86.py)
//!   secrets residue
//!       Runs each operation over a stretch of stack filled with a pattern and
//!       looks for its secrets there: what the wipes left. Counted three ways:
//!       whole copies, the longest run of a secret's bytes, and how many of its
//!       bytes there are in all such runs.
//!
//! Nothing here prints a secret: only names and counts.

use std::hint::black_box;
use vulti_core::sync::{Resolution, VaultLog};
use vulti_core::vault::{Entry, VaultPublic};
use vy_sync::sessions::{self, Op};
use vy_sync::*;

/// The passwords of the case, 32 bytes each, by what becomes of them.
const PASSWORDS: [(&str, &str); 5] = [
    ("password that stays", "correct horse battery staple, 32"),
    ("password that lost", "the older one of two for a login"),
    ("password taken in", "a locked save for a new login, 3"),
    ("password that waits", "a locked save for a known login!"),
    ("notes that merge", "a line of notes, in one version."),
];

struct Case {
    v: Vault,
    setup: Setup,
    at: Rng,
    log: VaultLog,
    held: String,
    rng: Rng,
}

fn case() -> Case {
    let mut rng = Rng::for_case(0x5345_4352, 2);
    let r = &mut rng;
    let setup = Setup::new(r);
    let at = r.clone();
    let v = Vault::create(setup.group(), &setup.k, r);
    let login = |id: &str, host: &str, which: usize, at: u64| Entry {
        id: id.into(),
        host: host.into(),
        username: "jo".into(),
        password: PASSWORDS[which].1.into(),
        created_at: 5,
        updated_at: at,
        ..Entry::default()
    };
    let mut log = VaultLog::default();
    let noted = Entry { notes: PASSWORDS[4].1.into(), ..login("a", "x.com", 1, 8) };
    for e in [noted, login("a", "x.com", 0, 9)] {
        log.add(&v.session.seal_entry(&v.public, &e, r).unwrap());
    }
    log.add(&v.public.seal_entry(&login("s", "new.org", 2, 9), r).unwrap());
    let held = v.public.seal_entry(&login("t", "x.com", 3, 9), r).unwrap();
    log.add(&held);
    log.add(b"junk");
    Case { held: logs::id_of(&held), v, setup, at, log, rng }
}

/// `empty_log` is a reconcile with nothing to read or write: on Blood's side,
/// what the harness's making of the session leaves (seam.blood).
const OPS: [&str; 4] = ["empty_log", "reconcile", "resolve_update", "resolve_new"];

fn op_of(op: &str, c: &Case) -> Op {
    match op {
        "reconcile" | "empty_log" => Op::Reconcile,
        "resolve_update" => Op::Resolve(c.held.clone(), Resolution::Update { entry_id: "a".into() }),
        "resolve_new" => Op::Resolve(c.held.clone(), Resolution::AddAsNew),
        _ => panic!("no operation {op}: one of {OPS:?}"),
    }
}

fn log_of(op: &str, c: &Case) -> VaultLog {
    if op == "empty_log" { VaultLog::default() } else { c.log.clone() }
}

fn blood_does(op: &str, c: &Case, s: &[u8]) -> bool {
    let (vault, log) = (c.v.json(), log_json(&log_of(op, c)));
    sessions::blood(s, &vault, &log, false, &op_of(op, c), 20, &mut c.rng.clone()).code == 1
}

/// The same by a real session that has read nothing.
fn rust_does(op: &str, c: &Case, u: &vulti_core::vault::UnlockedVault) -> bool {
    let mut log = log_of(op, c);
    black_box(sessions::rust(u, &c.v.public, &mut log, &op_of(op, c), 20, &mut c.rng.clone())).is_ok()
}

/// What static_x86.py watches: the operation alone.
#[no_mangle]
#[inline(never)]
pub fn vct_watched(f: &mut dyn FnMut()) {
    f();
    black_box(());
}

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

fn once(side: &str, op: &str, mark: bool) {
    let c = case();
    let mut s = c.v.secret();
    let mut ok = false;
    if side == "blood" {
        if mark {
            // VG_USERREQ__MAKE_MEM_UNDEFINED
            request(0x4d43_0001, s.as_ptr(), s.len());
        }
        let s = black_box(&mut s);
        vct_watched(&mut || ok = blood_does(op, &c, s));
    } else {
        // Rust's session comes from a generator that gives the marked `m`; so
        // its keys are made in the run too, as Blood's are.
        assert!(!mark, "the Rust side is not marked: its session cannot be made of a secret given");
        let u = again(&c);
        vct_watched(&mut || ok = rust_does(op, &c, &u));
    }
    request(0x4d43_0002, &ok as *const bool as *const u8, 1);
    println!("{side} {op}: {}", if black_box(ok) { "ran" } else { "REFUSED" });
}

fn again(c: &Case) -> vulti_core::vault::UnlockedVault {
    VaultPublic::create(&c.setup.group(), &c.setup.k, &mut c.at.clone()).unwrap().1
}

// --------------------------------------------------------------- residue

const AREA: usize = 768 * 1024;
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
    // Dead stack of this thread, painted above; nothing between runs there.
    unsafe { std::ptr::copy_nonoverlapping((top - AREA + PAD) as *const u8, copy.as_mut_ptr(), copy.len()) };
}

/// Whole copies; the longest run of its bytes, of 8 or more; how many of its
/// bytes can be put together from all such runs (harness-ct's).
fn find(hay: &[u8], needle: &[u8]) -> (usize, usize, usize) {
    let (a, b, c, _) = find_at(hay, needle);
    (a, b, c)
}

/// And how many KiB below the call the longest run lies.
fn find_at(hay: &[u8], needle: &[u8]) -> (usize, usize, usize, usize) {
    let whole = hay.windows(needle.len()).filter(|w| *w == needle).count();
    let (mut longest, mut seen, mut i, mut deep) = (0, vec![false; needle.len()], 0, 0);
    while i + 8 <= hay.len() {
        let Some(at) = needle.windows(8).position(|x| x == &hay[i..i + 8]) else {
            i += 1;
            continue;
        };
        let n = hay[i..].iter().zip(&needle[at..]).take_while(|(x, y)| x == y).count();
        if n > longest {
            (longest, deep) = (n, (hay.len() - i) / 1024);
        }
        seen[at..at + n].fill(true);
        i += n;
    }
    (whole, longest, seen.iter().filter(|x| **x).count(), deep)
}

fn residue() {
    let c = case();
    let mut copy = vec![0u8; AREA];
    for wiped in [false, true] {
        let mut leave = || {
            let mut a = c.v.m;
            black_box(&mut a);
            if wiped {
                a.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) })
            }
        };
        left_by(&mut leave, &mut copy);
        println!("control, {}: {} whole copies", if wiped { "wiped" } else { "left" }, find(&copy, &c.v.m).0);
        assert_eq!(find(&copy, &c.v.m).0 == 0, wiped);
    }
    let keys = up::Keys::of(&c.v.m).0;
    let mut secrets: Vec<(&str, Vec<u8>)> = vec![("m", c.v.m.to_vec()), ("k", c.v.k.to_vec())];
    for (name, from, to) in
        [("entry ec", 0, 48), ("kem seed", 48, 112), ("author", 112, 144), ("codes", 144, 176), ("retire ec", 176, 224), ("retire pq", 224, 256)]
    {
        secrets.push((name, keys[from..to].to_vec()));
        // As a number in the machine's order.
        if name.ends_with(" ec") {
            secrets.push((if from == 0 { "entry ec, limbs" } else { "retire ec, limbs" }, keys[from..to].iter().rev().copied().collect()));
        }
    }
    secrets.extend(PASSWORDS.iter().map(|(n, p)| (*n, p.as_bytes().to_vec())));
    println!("\nWhole copies / longest run / bytes in all, of each secret; what is not listed is 0 / 0 / 0.\n");
    println!("| operation | side | stack used, KiB | found |\n|---|---|---|---|");
    for op in OPS {
        let s = c.v.secret();
        for side in ["blood", "rust"] {
            // Once before: the first call of a thread sets things up.
            for _ in 0..2 {
                let mut ok = false;
                let session = again(&c);
                left_by(&mut || ok = if side == "blood" { blood_does(op, &c, &s) } else { rust_does(op, &c, &session) }, &mut copy);
                assert!(ok);
            }
            assert!(copy[0] == PATTERN && copy[1] == PATTERN, "{op}: used more than AREA");
            let used = (copy.len() - copy.iter().position(|b| *b != PATTERN).unwrap()) / 1024;
            let found: Vec<String> = secrets
                .iter()
                .map(|(n, x)| (n, x.len(), find_at(&copy, x)))
                .filter(|x| x.2 .1 > 0)
                .map(|(n, len, f)| format!("{n} ({len} bytes) {} / {} / {}, {} KiB down", f.0, f.1, f.2, f.3))
                .collect();
            println!("| {op} | {side} | {used} | {} |", if found.is_empty() { "none".into() } else { found.join("; ") });
        }
    }
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["taint", side, op] => once(side, op, true),
        ["plain", side, op] => once(side, op, false),
        ["residue"] => residue(),
        ["list"] => println!("{}", OPS.join(" ")),
        _ => panic!("secrets taint|plain <blood|rust> <operation> | residue | list"),
    }
}
