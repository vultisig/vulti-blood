# ECDSA signing leaves the nonce in dead stack memory: measurements

DRAFT, not sent.

This adds measurements to two open discussions: RustCrypto/signatures #1472 (k, 1/k and the RFC 6979 state are not zeroized) and RustCrypto/meta #38 (stack
temporaries are left to the caller). It does not claim a remote attack or a new class of problem.

## Summary

After `SigningKey::sign` returns, the complete per-signature nonce is still in the unused stack below the caller, for P-384 and P-256. Zeroizing the
named variables in the crates removes some copies but not all. Calling `zeroize::zeroize_stack` afterwards removes all we looked for.

## Versions and builds

p384 0.14.0, p256 0.14.0, ecdsa 0.17.0, rfc6979 0.6.0, elliptic-curve 0.14.3, primeorder 0.14.0, primefield 0.14.0, crypto-bigint 0.7.11, zeroize 1.9.2; default features.
rustc 1.100.1, x86_64-unknown-linux-gnu. Two builds: `--release` (opt-level 3), and the same with `lto = true`.
ecdsa 0.17.1 is newer and was not measured.

## What is left

20 fresh keys per row; every row marked "whole" was so for all 20. Each cell: longest run in bytes / number of places.

| after `SigningKey::sign` | P-384, LTO | P-384, release | P-256, LTO | P-256, release |
|---|---|---|---|---|
| nonce, big-endian bytes | 48 (whole) / 2 | 48 (whole) / 1 | 32 (whole) / 2 | 32 (whole) / 2 |
| nonce, internal form (Montgomery limbs for P-384, limbs for P-256) | 48 (whole) / 5 | 48 (whole) / 2 | 32 (whole) / 7 | 32 (whole) / 2 |
| inverse of the nonce, internal form | 48 (whole) / 1 | 48 (whole) / 1 | none | 32 (whole) / 1 |
| z + r*d, internal form | 9 / 5 | none | 32 (whole) / 2 | none |
| private key, limbs | none | none | 16 / 1 | none |
| HMAC-DRBG K (xor opad) | 48 (whole) / 1 | none | 32 (whole) / 1 | none |
| HMAC-DRBG V | 48 (whole) / 2 | none | 32 (whole) / 3 | none |

The copies lie between 0.7 and 2.9 KiB below the call; signing used at most 6,023 bytes of stack. They survived one later unrelated call in most cases tried (a
hash of 1 MiB, a file read, a sort, `format!`, a thread), in whole or in part. A signature verification overwrote them.

## Where they come from

- `ecdsa::hazmat::sign_prehashed_rfc6979`: `k_bytes`, and `k`, which `NonZeroScalar::from_repr` returns by value through `CtOption` and `Option`. With the nonce passed by
  reference to `sign_prehashed`, no copy of the nonce was found afterwards.
- `ecdsa::hazmat::sign_prehashed`: `k_inv`, returned by value by `Invert`, and the temporary `z + r * d`.

We tried `zeroize` on `k_bytes`, `k`, `k_inv` and `z + r * d`, with a zeroizing `Drop` for `HmacDrbg` and `Radix16Decomposition`. With all of them, the LTO build kept only pieces of
the nonce of up to 9 bytes, but the release build still kept one whole copy for each curve, and P-384 kept the whole inverse in both. This agrees with the view in meta #38
that clearing temporaries one by one is not reliable. Attribution is from what each change removed, not from a debugger.

## Why it matters

The nonce of an ECDSA signature must stay as secret as the key: published attacks recover the key even from small, partial knowledge of nonces across many
signatures (Aranha, Novaes, Takahashi, Tibouchi and Yarom, "LadderLeak: Breaking ECDSA With Less Than One Bit of Nonce Leakage", CCS 2020, https://eprint.iacr.org/2020/615).

## Threat model

Someone must read the process's memory: other code in the process, a memory-disclosure bug, a crash dump, a swapped page. Whoever can do that while the key is in
use can usually read the key itself. The residue matters for programs that drop the key and expect it to be gone: `SigningKey` is
`ZeroizeOnDrop`, but the nonce of its last signature can outlive it. We know of no exploit.

## Suggested fix

1. Document it where signers will see it: in the `ecdsa`, `p256` and `p384` READMEs or on `SigningKey`, say that `ZeroizeOnDrop` does not cover the nonce, and
   show the caller's wipe:

```rust
#[inline(never)]
fn sign_inner(key: &SigningKey, message: &[u8]) -> Signature {
    key.sign(message)
}

fn sign(key: &SigningKey, message: &[u8]) -> Signature {
    let signature = sign_inner(key, message);
    zeroize::zeroize_stack::<{ 16 * 1024 }>();
    signature
}
```

   With this nothing we looked for was found, for both curves and both builds. `#[inline(never)]` matters: in one of our builds a wipe after a signature called directly,
   presumably inlined, left the nonce in place.
2. Optionally, the same inside `ecdsa` behind a feature, for callers who accept the cost. We did not measure the cost.
3. PR #1474 (clear the HMAC-DRBG state on drop) is sound hygiene, but clearing that state alone changed nothing visible in these measurements.

## Not checked

arm64, macOS, Windows, 32-bit targets, the `fiat` back end, k256 and other curves, other crate or compiler versions (ecdsa 0.17.1 among them), other opt-levels, randomized
signing, registers, the heap, actual core dumps or swap. Runs shorter than 8 bytes are not detected.

## The program

It makes its own keys and prints names, positions and lengths, never the bytes. Controls: a copy left on purpose is found; after overwriting the stack nothing is.
Run `cargo run --release`, or `cargo run --profile lto`; add `-- sign` for the signature alone, `-- keep` for the later calls.

`Cargo.toml`:

```toml
[package]
name = "nonce-residue"
version = "0.0.0"
edition = "2021"

[dependencies]
p256 = "=0.14.0"
p384 = "=0.14.0"
ecdsa = "=0.17.0"
sha2 = "=0.11.3"
hmac = "=0.13.0"
zeroize = "=1.9.2"

[profile.release]
opt-level = 3

[profile.lto]
inherits = "release"
lto = true
```

`src/main.rs`:

```rust
//! What an ECDSA signature leaves in dead stack memory.
//!
//!   nonce-residue             every step, both curves
//!   nonce-residue sign        the signature only
//!   nonce-residue keep        what later unrelated calls leave of it
//!
//! Every key is made fresh. A stretch of stack is filled with a pattern, one
//! call is made over it, and the stretch is searched for values the program
//! has worked out beforehand from its own key. It prints names, places and
//! lengths, never a byte of a value. Runs shorter than 8 bytes are not seen.
//! Linux x86-64 (the limb forms assume little endian and 64-bit limbs).

#![allow(non_snake_case)]

use hmac::{Hmac, KeyInit, Mac};
use std::collections::BTreeMap;
use std::hint::black_box;

pub const AREA: usize = 256 * 1024;
const PAD: usize = 8192;
const PATTERN: u8 = 0xa5;
pub const TIMES: usize = 20;

/// Fills AREA + PAD bytes of stack below the caller.
#[inline(never)]
fn paint() {
    let mut a = [0u8; AREA + PAD];
    for b in a.iter_mut() {
        unsafe { std::ptr::write_volatile(b, PATTERN) };
    }
    black_box(&mut a);
}

/// Calls `f` PAD bytes further down, clear of the frames that look later.
#[inline(never)]
fn deeper(f: &mut dyn FnMut()) {
    let mut pad = [0u8; PAD];
    black_box(&mut pad);
    f();
    black_box(&mut pad);
}

/// What `f`, and then `then`, called at the same depth, leave on the stack.
#[inline(never)]
pub fn left_by(f: &mut dyn FnMut(), then: Option<&mut dyn FnMut()>, copy: &mut [u8]) {
    let here = 0u8;
    let top = black_box(&here as *const u8 as usize) - PAD;
    paint();
    deeper(f);
    if let Some(g) = then {
        deeper(g);
    }
    // Dead stack of this thread, painted above; nothing between ran there.
    unsafe {
        std::ptr::copy_nonoverlapping((top - AREA + PAD) as *const u8, copy.as_mut_ptr(), copy.len())
    };
}

pub struct Form {
    pub name: String,
    pub bytes: Vec<u8>,
    pub least: usize, // shortest run that counts
}

/// (place in the form, length, bytes below the call) of every run.
pub fn runs(hay: &[u8], form: &Form) -> Vec<(usize, usize, usize)> {
    // The part never written to is still the pattern.
    let hay = &hay[hay.iter().position(|b| *b != PATTERN).unwrap_or(hay.len())..];
    let (x, w) = (&form.bytes, form.least);
    let mut starts = vec![false; 1 << 16]; // the first two bytes of any run
    x.windows(w).for_each(|y| starts[y[0] as usize * 256 + y[1] as usize] = true);
    let (mut out, mut i) = (vec![], 0);
    while i + w <= hay.len() {
        if !starts[hay[i] as usize * 256 + hay[i + 1] as usize] {
            i += 1;
            continue;
        }
        match x.windows(w).position(|y| y == &hay[i..i + w]) {
            None => i += 1,
            Some(at) => {
                let n = hay[i..].iter().zip(&x[at..]).take_while(|(a, b)| a == b).count();
                out.push((at, n, (hay.len() - i).saturating_sub(PAD)));
                i += n;
            }
        }
    }
    out
}

fn reversed(b: &[u8]) -> Vec<u8> {
    b.iter().rev().copied().collect()
}

/// Bytes that a hash wrote big-endian, as its state words lie in memory.
fn state(b: &[u8], word: usize) -> Vec<u8> {
    b.chunks(word).flat_map(|w| w.iter().rev().copied()).collect()
}

/// Signed radix-16 digits, lowest first (primeorder's Radix16Decomposition).
fn digits(be: &[u8]) -> Vec<u8> {
    let mut d: Vec<i8> = be.iter().rev().flat_map(|b| [(b & 15) as i8, (b >> 4) as i8]).collect();
    d.push(0);
    for i in 0..d.len() - 1 {
        let carry = (d[i] + 8) >> 4;
        d[i] -= carry << 4;
        d[i + 1] += carry;
    }
    d.iter().map(|x| *x as u8).collect()
}

/// Bytes of stack written to.
pub fn used(hay: &[u8]) -> usize {
    hay.iter().position(|b| *b != PATTERN).map_or(0, |at| (hay.len() - at).saturating_sub(PAD))
}

pub fn print(what: &str, forms: usize, used: usize, found: &BTreeMap<(String, usize, usize, usize), usize>) {
    println!("\n{what} ({TIMES} keys, {forms} forms looked for, {used} bytes of stack used)");
    if found.is_empty() {
        println!("    nothing");
    }
    for ((name, at, n, deep), times) in found {
        println!("    {name}: bytes {at}..{} ({n} long), {deep} below the call, {times} of {TIMES}", at + n);
    }
}

macro_rules! curve {
    ($m:ident, $c:ident, $hash:ty, $word:expr, $bits:expr) => {
        pub mod $m {
            use super::*;
            use ecdsa::hazmat;
            use $c::ecdsa::{signature::Signer, signature::Verifier, Signature, SigningKey};
            use $c::elliptic_curve::{ops::Reduce, Curve as _, Generate, Group, PrimeField};
            use $c::{FieldBytes, NonZeroScalar, ProjectivePoint, Scalar};
            use sha2::Digest;

            type C = $c::$m;
            pub const MESSAGE: &[u8] = b"a message";

            fn mac(k: &[u8], parts: &[&[u8]]) -> Vec<u8> {
                let mut m = <Hmac<$hash> as KeyInit>::new_from_slice(k).unwrap();
                parts.iter().for_each(|p| m.update(p));
                m.finalize().into_bytes().to_vec()
            }

            pub struct Case {
                pub key: Box<SigningKey>,
                pub k: Box<NonZeroScalar>,
                pub k_bytes: Box<FieldBytes>,
                pub k_inv: Box<Scalar>,
                pub r: Box<Scalar>,
                pub z: Box<Scalar>,
                pub digest: Vec<u8>,
                pub forms: Vec<Form>,
            }

            /// A fresh key, and what signing MESSAGE with it goes through.
            pub fn case() -> Case {
                case_of(SigningKey::generate(), MESSAGE)
            }

            pub fn case_of(key: SigningKey, message: &[u8]) -> Case {
                let key = Box::new(key);
                let digest = <$hash>::digest(message).to_vec();
                let z = <Scalar as Reduce<FieldBytes>>::reduce(&FieldBytes::try_from(&digest[..]).unwrap());
                let (d, h) = (key.to_bytes(), z.to_repr());
                // RFC 6979, 3.2, with this program's own key.
                let mut k = mac(&vec![0; d.len()], &[&vec![1; d.len()], &[0], &d, &h]);
                let mut v = mac(&k, &[&vec![1; d.len()]]);
                k = mac(&k, &[&v, &[1], &d, &h]);
                v = mac(&k, &[&v]);
                let nonce = mac(&k, &[&v]);
                let k_bytes = FieldBytes::try_from(&nonce[..]).unwrap();
                let n: NonZeroScalar = Option::from(NonZeroScalar::from_repr(k_bytes)).unwrap();
                // It is the nonce: its point's x is the signature's r.
                let signature: Signature = key.sign(message);
                let r = *signature.r().as_ref();
                assert!((ProjectivePoint::mul_by_generator(&n).to_affine().x_bytes()) == signature.r().to_bytes().to_vec());

                let s = |x: &Scalar| x.to_repr().to_vec();
                let ds = *key.as_nonzero_scalar().as_ref();
                let inv: Scalar = Option::from(n.as_ref().invert()).unwrap();
                let mut forms = vec![];
                let mut add = |name: &str, form: &str, bytes: Vec<u8>, least| {
                    forms.push(Form { name: format!("{name}, {form}"), bytes, least })
                };
                for (name, x) in [
                    ("nonce", *n.as_ref()),
                    ("1/nonce", inv),
                    ("key", ds),
                    ("r*key", r * ds),
                    ("z+r*key", z + r * ds),
                ] {
                    let mut mont = x;
                    (0..$bits).for_each(|_| mont = mont + mont);
                    add(name, "bytes", s(&x), 8);
                    add(name, "limbs", reversed(&s(&x)), 8);
                    add(name, "Montgomery limbs", reversed(&s(&mont)), 8);
                    if name == "nonce" {
                        add(name, "radix-16 digits", digits(&s(&x)), 16);
                        // SHA-384's words are limbs: "limbs" finds them.
                        if $word < 8 {
                            add(name, "hash state words", state(&s(&x), $word), 8);
                        }
                    }
                }
                for (name, x) in [("DRBG K", &k), ("DRBG V", &v)] {
                    add(name, "bytes", x.clone(), 8);
                    add(name, "hash state words", state(x, $word), 8);
                }
                add("DRBG K", "xor ipad", k.iter().map(|b| b ^ 0x36).collect(), 8);
                add("DRBG K", "xor opad", k.iter().map(|b| b ^ 0x5c).collect(), 8);
                Case {
                    key, k: Box::new(n), k_bytes: Box::new(k_bytes), k_inv: Box::new(inv),
                    r: Box::new(r), z: Box::new(z), digest, forms,
                }
            }

            trait X {
                fn x_bytes(&self) -> Vec<u8>;
            }
            impl X for $c::AffinePoint {
                fn x_bytes(&self) -> Vec<u8> {
                    use $c::elliptic_curve::point::AffineCoordinates;
                    // r is x mod n; x >= n has a chance of 2^-128 at most.
                    self.x().to_vec()
                }
            }

            fn look(what: &str, step: &dyn Fn(&Case), then: Option<&dyn Fn()>) {
                let mut copy = vec![0u8; AREA];
                let (mut found, mut forms, mut most) = (BTreeMap::new(), 0, 0);
                // Once before: the base-point table is made on first use.
                for turn in 0..=TIMES {
                    let c = case();
                    forms = c.forms.len();
                    match then {
                        None => left_by(&mut || step(&c), None, &mut copy),
                        Some(g) => left_by(&mut || step(&c), Some(&mut || g()), &mut copy),
                    }
                    assert!(copy[..64].iter().all(|b| *b == PATTERN), "the call used more than AREA");
                    if turn > 0 {
                        most = most.max(used(&copy));
                        for f in &c.forms {
                            for (at, n, deep) in runs(&copy, f) {
                                *found.entry((f.name.clone(), at, n, deep)).or_insert(0) += 1;
                            }
                        }
                    }
                }
                print(&format!("{}: {what}", stringify!($c)), forms, most, &found);
            }

            fn sign(c: &Case) {
                let s: Signature = black_box(&*c.key).sign(black_box(MESSAGE));
                black_box(&s);
            }

            pub fn all() {
                look("control, a copy of the nonce left on purpose", &|c| {
                    let mut a = *c.k_bytes;
                    black_box(&mut a);
                }, None);
                look("SigningKey::sign", &sign, None);
                look("control, SigningKey::sign, then the stack overwritten", &sign, Some(&|| overwrite()));
                look("hazmat::sign_prehashed, the nonce given by reference", &|c| {
                    let s = hazmat::sign_prehashed::<C>(c.key.as_nonzero_scalar(), black_box(&*c.k), &c.digest);
                    black_box(&s);
                }, None);
                look("NonZeroScalar::from_repr(nonce bytes)", &|c| {
                    let s = NonZeroScalar::from_repr(*black_box(&*c.k_bytes));
                    black_box(&s);
                }, None);
                look("Scalar::invert(nonce)", &|c| {
                    let s = black_box(&*c.k).as_ref().invert();
                    black_box(&s);
                }, None);
                look("ProjectivePoint::mul_by_generator(nonce)", &|c| {
                    let s = ProjectivePoint::mul_by_generator(black_box(&*c.k));
                    black_box(&s);
                }, None);
                look("1/nonce * (z + r * key)", &|c| {
                    let s = *black_box(&*c.k_inv) * (*c.z + *c.r * c.key.as_nonzero_scalar().as_ref());
                    black_box(&s);
                }, None);
            }

            #[inline(never)]
            fn apart(c: &Case) {
                sign(c)
            }

            pub fn signing() {
                look("SigningKey::sign", &sign, None);
                look("sign in a function of its own, then zeroize_stack::<16 KiB>", &|c| {
                    apart(c);
                    zeroize::zeroize_stack::<{ 16 * 1024 }>();
                }, None);
                look("hazmat::sign_prehashed, the nonce given by reference", &|c| {
                    let s = hazmat::sign_prehashed::<C>(c.key.as_nonzero_scalar(), black_box(&*c.k), &c.digest);
                    black_box(&s);
                }, None);
            }

            pub fn keep() {
                let other = SigningKey::generate();
                let sig: Signature = other.sign(b"other");
                let big = vec![7u8; 1 << 20];
                look("sign, then nothing", &sign, None);
                look("sign, then SHA-2 of 1 MiB", &sign, Some(&|| { black_box(<$hash>::digest(&big)); }));
                look("sign, then format! of a float and a string", &sign, Some(&|| { black_box(format!("{:.3} {:?}", black_box(1.5f64), black_box("text"))); }));
                look("sign, then a file read", &sign, Some(&|| { black_box(std::fs::read("/proc/self/status").unwrap()); }));
                look("sign, then a sort of 10,000 numbers", &sign, Some(&|| {
                    let mut v: Vec<u64> = (0..10_000u64).map(|x| x.wrapping_mul(0x9e37_79b9_7f4a_7c15)).collect();
                    v.sort();
                    black_box(&v);
                }));
                look("sign, then a thread made and joined", &sign, Some(&|| { std::thread::spawn(|| black_box(1)).join().unwrap(); }));
                look("sign, then a verification with another key", &sign, Some(&|| {
                    black_box(other.verifying_key().verify(b"other", &sig)).unwrap();
                }));
                look("sign, then a signature with another key", &sign, Some(&|| {
                    let s: Signature = other.sign(b"other");
                    black_box(&s);
                }));
                let _ = (C::ORDER, Scalar::ZERO);
            }
        }
    };
}

/// Overwrites the stack a signature used.
#[inline(never)]
fn overwrite() {
    let mut a = [0u8; 128 * 1024];
    for b in a.iter_mut() {
        unsafe { std::ptr::write_volatile(b, 0) };
    }
    black_box(&mut a);
}

curve!(NistP384, p384, sha2::Sha384, 8, 384);
curve!(NistP256, p256, sha2::Sha256, 4, 256);

fn main() {
    match std::env::args().nth(1).as_deref() {
        None => {
            NistP384::all();
            NistP256::all();
        }
        Some("keep") => {
            NistP384::keep();
            NistP256::keep();
        }
        Some("sign") => {
            NistP384::signing();
            NistP256::signing();
        }
        _ => panic!("nonce-residue [sign|keep]"),
    }
}
```

---

# Alternative: a comment for issue #1472

DRAFT, not sent. Shorter, for the open issue in place of the report above. One or the other, not both.

> Some measurements, in case they help here and in RustCrypto/meta#38.
>
> I filled the stack with a pattern, called `SigningKey::sign` once, and searched the dead stack below the call for the RFC 6979 nonce of my own test key. p384 0.14.0,
> p256 0.14.0, ecdsa 0.17.0, rustc 1.100.1, x86_64 Linux, with and without LTO, 20 fresh keys each. I have not measured ecdsa 0.17.1 or other targets.
>
> - After the call the whole nonce is still there, for both curves, in both builds, for every key.
> - Zeroizing `k_bytes`, `k`, `k_inv` and the DRBG state does not reliably remove it: the non-LTO build kept one whole copy for each curve, I think from the
>   by-value returns through `CtOption`. That supports the policy in meta#38.
> - Signing in an `#[inline(never)]` function and then calling `zeroize::zeroize_stack::<{ 16 * 1024 }>()` left nothing I could find. Signing used about 6 KiB at most.
>
> Reading it needs access to the process's memory, and I know of no exploit. But `SigningKey` is `ZeroizeOnDrop`, so a caller may expect that nothing which gives the key
> away outlives it. Would you take a documentation PR that says on `SigningKey` that the nonce is not covered, and shows that pattern?
>
> I can share the test program (one file, prints positions and lengths only).
