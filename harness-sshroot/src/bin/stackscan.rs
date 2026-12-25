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
    let secrets = |s: &Share, r: &[u8; 64]| {
        let moved = (Scalar::from_canonical_bytes(s.secret).unwrap() + t).to_bytes();
        [("root share", s.secret), ("key share", moved), ("hiding nonce", h3(&r[..32], &moved)), ("binding nonce", h3(&r[32..], &moved))]
    };
    let mut seen = vec![0u8; DEPTH];
    let mut row = |name: &str, secrets: [(&str, [u8; 32]); 4], f: &mut dyn FnMut()| {
        scrub();
        f();
        grab(&mut seen);
        let found: Vec<String> = secrets.iter().map(|(what, s)| format!("{what} {}", count(&seen, s))).collect();
        println!("{name}: {}", found.join(", "));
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

#[inline(never)]
fn leave(s: &[u8; 32]) {
    let mut far = [0u8; 4096];
    far[100..132].copy_from_slice(s);
    black_box(&mut far);
}
