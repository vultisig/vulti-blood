//! What blood/actlog leaves on the stack of the two keys it is given: the
//! seed of the filler marks (`set_decoy_with`) and the key of the copies'
//! ids (`keep_decoy_plan`). Both only ever key an HMAC. Looked for, in the
//! 512 KiB below the caller, painted before the call: 8 bytes or more in a row of
//! the key, of it as HMAC pads it (^ 0x36, ^ 0x5c), and of the two hash
//! states that come of those (with them anyone can make the HMAC). Beside
//! it, the same key in the `hmac` crate, as activity.rs uses it.
//!
//! It counts and prints; only a hit of the key as given is a failure, and
//! the check is shown to see a hit. It does not see registers or the heap.

use va_actlog::gen::*;
use va_actlog::*;
use vulti_core::activity::{BOX_SIZE, RECORD_PREFIX};
use vulti_core::vault::Entry;

const DEEP: usize = 512 * 1024;

#[inline(never)]
fn below() -> usize {
    let here = 0u8;
    std::hint::black_box(&here) as *const u8 as usize
}

/// Paints the stack below, runs `f`, and gives what is there after.
#[inline(never)]
fn left_by(f: impl FnOnce()) -> Vec<u8> {
    #[inline(never)]
    fn paint() {
        let mut a = [0xa5u8; DEEP + 4096];
        std::hint::black_box(&mut a);
    }
    paint();
    let top = below();
    f();
    // Copied before anything else runs down there.
    let mut out = Vec::<u8>::with_capacity(DEEP);
    let p = out.as_mut_ptr();
    for i in 0..DEEP {
        unsafe { p.add(i).write_volatile(((top - DEEP + i) as *const u8).read_volatile()) };
    }
    unsafe { out.set_len(DEEP) };
    out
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

/// The hash state after a block of the key padded with `pad`, as the words
/// lie in memory.
fn state(key: &[u8], pad: u8) -> Vec<u8> {
    let mut block = [pad; 64];
    block.iter_mut().zip(key).for_each(|(b, k)| *b ^= k);
    let mut s: [u32; 8] =
        [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    sha2::block_api::compress256(&mut s, &[block]);
    s.iter().flat_map(|w| w.to_le_bytes()).collect()
}

/// activity.rs's `copy_tag`, transcribed.
#[inline(never)]
fn rust_tag(key: &[u8], data: &[u8]) -> [u8; 4] {
    use hmac::{Hmac, KeyInit, Mac};
    let mut mac = Hmac::<sha2::Sha256>::new_from_slice(key).unwrap();
    mac.update(b"a");
    mac.update(data);
    mac.finalize().into_bytes()[..4].try_into().unwrap()
}

#[inline(never)]
fn careless(key: &[u8]) {
    let mut copy = [0u8; 4096];
    copy[2048..2080].copy_from_slice(key);
    std::hint::black_box(&mut copy);
}

#[test]
fn keys_on_the_stack() {
    let mut r = Rng::for_case(7, 7);
    let key = r.bytes(32);
    let padded = |p: u8| key.iter().map(|b| b ^ p).collect::<Vec<u8>>();
    let secrets = [key.clone(), padded(0x36), padded(0x5c), state(&key, 0x36), state(&key, 0x5c)];
    let show = |what: &str, s: &[u8]| {
        let n = secrets.each_ref().map(|x| find(s, x));
        println!("{what}: whole copies, longest run, different bytes (of 32): key {:?}, padded inner {:?} outer {:?}, state inner {:?} outer {:?}", n[0], n[1], n[2], n[3], n[4]);
        n.map(|x| x[2])
    };
    let seen = show("a function that leaves it", &left_by(|| careless(&key)));
    assert!(seen[0] > 0, "the check sees nothing");

    let seen = show("one that leaves a state", &left_by(|| careless(&secrets[3])));
    assert!(seen[3] > 0, "the check sees no state");
    show("the hmac crate", &left_by(|| assert!(std::hint::black_box(rust_tag(&key, b"0123456789abcdef")).len() == 4)));

    let mut b = b"VAB3".to_vec();
    b.extend(r.bytes(BOX_SIZE - 4));
    let (to, held) = (r.bytes(1233), logins(&[("bank.com".into(), "ann".into(), "a password".into())]));
    let _ = blood::call(15, 0, 0, &b, &key, &to, &held); // makes room
    let s = left_by(|| assert!(blood::call(15, 0, 0, &b, &key, &to, &held).is_ok()));
    assert_eq!(show("set_decoy_with", &s)[0], 0);

    let real: Vec<Entry> = (1..4)
        .map(|d| {
            let list: Vec<_> = (0..9).map(|_| event(&mut r, 1 << 40)).collect();
            let mut e = vulti_core::activity::record_entry(d, &list, NOW);
            e.id = format!("{RECORD_PREFIX}{d}");
            e
        })
        .collect();
    let (list, none) = (entries(&real), entries(&[]));
    let _ = blood::call(9, 1, NOW, &key, &list, &list, &none);
    let s = left_by(|| assert!(blood::call(9, 1, NOW, &key, &list, &list, &none).is_ok()));
    assert_eq!(show("keep_decoy_plan", &s)[0], 0);
}
