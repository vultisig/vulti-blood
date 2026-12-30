//! What of a secret is left on the dead stack after a call:
//!     cargo run --offline --release --bin stackscan
//! The stack below this function is zeroed, one operation runs, and the
//! same stretch is copied and searched for each secret's 32 bytes. A count
//! is of copies found; nothing found is no proof (registers, the heap, other
//! forms of a value and the frames this program itself writes over are not
//! seen). It prints counts only, never bytes. Test keys only.
use curve25519_dalek::Scalar;
use sha2::{Digest, Sha512};
use std::collections::BTreeMap;
use std::hint::black_box;
use vr_sshroot::cases::*;
use vr_sshroot::run::Rng;
use vr_sshroot::*;
use vulti_core::frost;
use vulti_core::ssh::Signable;

const DEPTH: usize = 256 * 1024;

#[inline(never)]
fn scrub() {
    let mut a = [0u8; DEPTH + 4096];
    black_box(&mut a);
}

#[inline(never)]
fn grab(out: &mut [u8]) {
    let sp: usize;
    // SAFETY: reads the stack pointer; the stretch below it was touched by
    // `scrub`, so it is mapped, and it is only read.
    unsafe {
        std::arch::asm!("mov {}, rsp", out(reg) sp, options(nomem, nostack, preserves_flags));
        for (i, b) in out.iter_mut().enumerate() {
            *b = std::ptr::read_volatile((sp - DEPTH + i) as *const u8);
        }
    }
}

fn count(hay: &[u8], needle: &[u8]) -> usize {
    hay.windows(needle.len()).filter(|w| *w == needle).count()
}

/// The longest stretch of `s` found, and how many of its bytes were found at
/// all, in stretches of 8 or more.
fn pieces_of(hay: &[u8], s: &[u8; 32]) -> (usize, usize) {
    let (mut longest, mut seen) = (0, [false; 32]);
    let mut at: std::collections::HashMap<[u8; 8], Vec<usize>> = Default::default();
    for i in 0..25 {
        at.entry(s[i..i + 8].try_into().unwrap()).or_default().push(i);
    }
    for h in 0..hay.len() - 7 {
        let Some(starts) = at.get(&hay[h..h + 8]) else { continue };
        for &i in starts {
            let n = hay[h..].iter().zip(&s[i..]).take_while(|(a, b)| a == b).count();
            longest = longest.max(n);
            seen[i..i + n].fill(true);
        }
    }
    (longest, seen.iter().filter(|x| **x).count())
}

fn h3(random: &[u8], secret: &[u8; 32]) -> [u8; 32] {
    let h = Sha512::new().chain_update(b"FROST-ED25519-SHA512-v1nonce").chain_update(random).chain_update(secret).finalize();
    Scalar::from_bytes_mod_order_wide(&h.into()).to_bytes()
}

fn main() {
    let mut rng = Rng::new(0x57ac);
    let root = deal(&mut rng, 2, &[1, 2, 3]);
    let (a, b) = (root.share(1), root.share(2));
    let key_id = rng.bytes(16);
    let key = rust::public_key(&root.public, &key_id).unwrap();
    let blob = rust::ed25519_blob(&key.try_into().unwrap()).unwrap();
    let data = signable_data(&mut rng, "ssh-ed25519", &blob);
    let (ra, rb): ([u8; 64], [u8; 64]) = (rng.array(), rng.array());
    let ca = rust::commit(&a, &key_id, &ra).unwrap();
    let cb = rust::commit(&b, &key_id, &rb).unwrap();
    let parts = vec![(1u8, ca.clone()), (2u8, cb)];
    let map: BTreeMap<u8, Vec<u8>> = parts.iter().cloned().collect();
    let t = tweak(&root.public.group, &key_id);
    // What signing works out on the way: c by RFC 8032 from the signature the
    // two make, the coefficient of ids 1 and 2 at zero, and from the share of
    // the signature z = d + rho e + l c s the rest. Each gives the key share
    // or a nonce to whoever has the public transcript.
    let z = [(&a, &ra), (&b, &rb)].map(|(s, r)| rust::sign_share(s, &key_id, &key_id, r, &data, &blob, &parts).unwrap());
    let signed = rust::aggregate(&root.public, &key_id, &data, &blob, &parts, &vec![(1, z[0].clone()), (2, z[1].clone())]).unwrap();
    let c = Scalar::from_bytes_mod_order_wide(&Sha512::new().chain_update(&signed[..32]).chain_update(&blob[19..]).chain_update(&data).finalize().into());
    let secrets = |s: &Share, r: &[u8; 64]| {
        let moved = Scalar::from_canonical_bytes(s.secret).unwrap() + t;
        let l = if s.id == 1 { Scalar::from(2u8) } else { -Scalar::ONE };
        let nonce = |r: &[u8]| Scalar::from_canonical_bytes(h3(r, &moved.to_bytes())).unwrap();
        let (d, e) = (nonce(&r[..32]), nonce(&r[32..]));
        let z = Scalar::from_canonical_bytes(z[s.id as usize - 1].clone().try_into().unwrap()).unwrap();
        let both = z - l * c * moved;
        [s.secret, moved.to_bytes(), d.to_bytes(), e.to_bytes(), (both - d).to_bytes(), both.to_bytes(), (l * moved).to_bytes(), (c * moved).to_bytes(), (l * c * moved).to_bytes()]
    };
    {
        // z1 + z2 = s of the signature, and s = r + c x with x the shares at zero.
        let own = |s: &Share| Scalar::from_canonical_bytes(s.secret).unwrap() + t;
        let x = Scalar::from(2u8) * own(&a) - own(&b);
        let r = Scalar::from_canonical_bytes(signed[32..].try_into().unwrap()).unwrap() - c * x;
        assert!(curve25519_dalek::EdwardsPoint::mul_base(&r).compress().0 == signed[..32], "c is not the one signed");
    }
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args == ["list"] {
        return println!("commit sign_share cosign");
    }
    // `<op>`, or `taint blood <op>` as harness/ct/tools/taint.py asks (ct-check.sh).
    if let Some(op) = args.last() {
        return taint(op, a, b, &key_id, &data, &blob, &parts, &ca, ra, rb);
    }
    println!("Of each secret's 32 bytes: whole copies, the longest stretch found, how many of its bytes were found.\n");
    println!("s the key share, d and e the nonces, rho the binding factor, c the challenge, l the Lagrange coefficient.\n");
    println!("| | root share | s | d | e | rho e | d + rho e | l s | c s | l c s |\n|---|---|---|---|---|---|---|---|---|---|");
    let mut seen = vec![0u8; DEPTH];
    let mut row = |name: &str, secrets: [[u8; 32]; 9], f: &mut dyn FnMut()| {
        scrub();
        f();
        grab(&mut seen);
        let found: Vec<String> = secrets.iter().map(|s| {
            let one = |s: &[u8; 32]| {
                let (longest, bytes) = pieces_of(&seen, s);
                format!("{}, {longest}, {bytes}", count(&seen, s))
            };
            // The words blood/frost computes with: s times 2^256.
            let r = (0..256).fold(Scalar::ONE, |x, _| x + x);
            let (plain, mont) = (one(s), one(&(Scalar::from_bytes_mod_order(*s) * r).to_bytes()));
            if mont == "0, 0, 0" { plain } else { format!("{plain}; Montgomery {mont}") }
        }).collect();
        println!("| {name} | {} |", found.join(" | "));
    };
    // The search can find: a value put there on purpose.
    row("control (a copy left on purpose)", secrets(&a, &ra), &mut || leave(&a.secret));
    row("control (nothing run)", secrets(&a, &ra), &mut || {});
    row("blood commit", secrets(&a, &ra), &mut || drop(black_box(blood::commit(&a, &key_id, &ra))));
    row("blood sign_share", secrets(&a, &ra), &mut || {
        drop(black_box(blood::sign_share(&a, &key_id, &key_id, &ra, &data, &blob, &parts)))
    });
    row("blood cosign", secrets(&b, &rb), &mut || drop(black_box(blood::cosign(&b, &key_id, &data, &blob, 1, &ca, &rb))));
    // Rust's share is made before (its JSON would be found too).
    let (sa, sb) = (rust::share(&a).unwrap(), rust::share(&b).unwrap());
    let message = Signable::parse(&data, &blob).unwrap();
    row("rust commit", secrets(&a, &ra), &mut || {
        stream::with(&ra, || drop(black_box(frost::commit(&sa, &key_id)))).0
    });
    row("rust commit and sign_share", secrets(&a, &ra), &mut || {
        stream::with(&ra, || {
            let (n, _) = frost::commit(&sa, &key_id).unwrap();
            drop(black_box(frost::sign_share(&sa, &key_id, &message, &map, n)))
        })
        .0
    });
    row("rust cosign", secrets(&b, &rb), &mut || {
        stream::with(&rb, || drop(black_box(frost::cosign(&sb, &key_id, &message, 1, &ca)))).0
    });
}

/// `stackscan commit | sign_share | cosign`, under valgrind (tools/taint.py):
/// the root share and the random bytes are marked undefined, and memcheck
/// reports each branch on, and each address made from, what comes of them.
#[allow(clippy::too_many_arguments)]
fn taint(op: &str, mut a: Share, mut b: Share, k: &[u8], data: &[u8], blob: &[u8], parts: &[Part], ca: &[u8], ra: [u8; 64], rb: [u8; 64]) {
    let (mut ra, mut rb) = (ra, rb);
    for s in [&mut a.secret[..], &mut b.secret[..], &mut ra[..], &mut rb[..]] {
        request(0x4d43_0001, s.as_ptr(), s.len()); // MAKE_MEM_UNDEFINED
        black_box(s);
    }
    let r = match op {
        "commit" => blood::commit(&a, k, &ra),
        "sign_share" => blood::sign_share(&a, k, k, &ra, data, blob, parts),
        "cosign" => blood::cosign(&b, k, data, blob, 1, ca, &rb),
        _ => panic!("commit, sign_share or cosign"),
    };
    let ok = r.is_ok();
    request(0x4d43_0002, &ok as *const bool as *const u8, 1); // MAKE_MEM_DEFINED
    println!("{op}: {}", if black_box(ok) { "ran" } else { "REFUSED" });
}

/// A request to valgrind (a no-op without it).
#[inline(never)]
fn request(what: u64, p: *const u8, n: usize) {
    let args: [u64; 6] = [what, p as u64, n as u64, 0, 0, 0];
    let mut _r: u64 = 0;
    // SAFETY: valgrind's request sequence; it changes no register but rdx.
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") _r, inout("rdi") 0u64 => _,
        );
    }
}

#[inline(never)]
fn leave(s: &[u8; 32]) {
    let mut far = [0u8; 4096];
    far[100..132].copy_from_slice(s);
    black_box(&mut far);
}
