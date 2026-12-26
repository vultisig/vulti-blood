//! What a pairing handshake leaves in memory it gives back, through the
//! binding: an allocator that looks at every block on its way out.
//! (Alone in this file: the allocator is the whole test binary's.)

use rand_core::Rng;
use std::alloc::{GlobalAlloc, Layout, System};
use std::cell::{Cell, UnsafeCell};
use std::hint::black_box;
use std::sync::Arc;
use vulti_core::rng::OsRng;
use vulti_ffi::*;

const N: usize = 16;

// Per thread; no destructor and no allocation, so the allocator may read it.
thread_local! {
    static SECRET: UnsafeCell<[u8; N]> = const { UnsafeCell::new([0; N]) };
    static ON: Cell<bool> = const { Cell::new(false) };
    static FOUND: Cell<usize> = const { Cell::new(0) };
}

struct Looking;

// `realloc` is the default one: alloc, copy, dealloc.
unsafe impl GlobalAlloc for Looking {
    unsafe fn alloc(&self, l: Layout) -> *mut u8 {
        System.alloc_zeroed(l)
    }
    unsafe fn dealloc(&self, p: *mut u8, l: Layout) {
        if ON.try_with(Cell::get).unwrap_or(false) && l.size() >= N {
            let secret = SECRET.with(|s| s.get() as *const u8);
            let holds = |at: usize| (0..N).all(|i| p.add(at + i).read_volatile() == *secret.add(i));
            if (0..=l.size() - N).any(holds) {
                FOUND.with(|f| f.set(f.get() + 1));
            }
        }
        System.dealloc(p, l)
    }
}

#[global_allocator]
static LOOKING: Looking = Looking;

/// How many blocks `run` frees with `secret` still in them.
fn freed_with<T>(secret: &[u8; N], run: impl FnOnce() -> T) -> usize {
    SECRET.with(|s| unsafe { *s.get() = *secret });
    FOUND.with(|f| f.set(0));
    ON.with(|o| o.set(true));
    // Opaque to the optimiser, which otherwise may drop writes to a block
    // that is about to be freed.
    drop(black_box(run()));
    ON.with(|o| o.set(false));
    FOUND.with(Cell::get)
}

struct Identity(p256::ecdsa::SigningKey, Vec<u8>);

impl IdentityKeyProvider for Identity {
    fn public_key(&self) -> Result<Vec<u8>, VultiError> {
        use p256::elliptic_curve::sec1::ToSec1Point;
        Ok(p256::PublicKey::from(self.0.verifying_key())
            .to_sec1_point(false)
            .as_bytes()
            .to_vec())
    }
    fn sign(&self, message: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        use p256::ecdsa::signature::Signer;
        let sig: p256::ecdsa::Signature = self.0.sign(&message);
        Ok(sig.to_der().as_bytes().to_vec())
    }
    fn pq_seed(&self) -> Result<Vec<u8>, VultiError> {
        Ok(self.1.clone())
    }
}

fn identity() -> Arc<Identity> {
    Arc::new(Identity(
        <p256::ecdsa::SigningKey as p256::elliptic_curve::Generate>::generate_from_rng(&mut OsRng),
        new_pq_identity_seed(),
    ))
}

fn pair() -> (Arc<SessionInitiator>, Arc<SessionResponder>, [u8; N]) {
    let init = SessionInitiator::new(SessionPurpose::Pair, identity()).unwrap();
    let secret = vulti_core::pairing::Offer::from_qr(&init.qr())
        .unwrap()
        .secret;
    let resp = SessionResponder::new(init.qr(), identity(), None).unwrap();
    (init, resp, secret)
}

#[test]
fn the_allocator_sees_a_secret_that_is_freed() {
    let mut secret = [0u8; N];
    OsRng.fill_bytes(&mut secret);
    assert_eq!(freed_with(&secret, || secret.to_vec()), 1);
    assert_eq!(freed_with(&secret, || [0u8; N].to_vec()), 0);
}

#[test]
fn the_sessions_hold_no_handshake_inline() {
    // Taking an inline one leaves its bytes behind, for both sides in release
    // and by luck of the stack in dev. The tests below look at the memory;
    // this one fails in every profile.
    use std::mem::size_of;
    use vulti_core::pairing::{Initiator, Responder};
    assert!(size_of::<SessionInitiator>() < size_of::<Initiator>());
    assert!(size_of::<SessionResponder>() < size_of::<Responder>());
}

#[test]
fn an_abandoned_handshake_leaves_no_copy_of_the_codes_secret() {
    let (init, resp, secret) = pair();
    assert_eq!(freed_with(&secret, || drop(resp)), 0, "responder");
    assert_eq!(freed_with(&secret, || drop(init)), 0, "initiator");
}

#[test]
fn the_code_shown_is_wiped_with_its_session() {
    let (init, _, secret) = pair();
    // The secret as the code spells it; its first half fills N.
    let text: String = secret[..N / 2].iter().map(|b| format!("{b:02X}")).collect();
    assert!(init.qr().contains(&text));
    let text: &[u8; N] = text.as_bytes().try_into().unwrap();
    assert_eq!(freed_with(text, || drop(init)), 0);
}

#[test]
fn a_finished_handshake_leaves_no_copy_of_the_codes_secret() {
    let (init, resp, secret) = pair();
    let mut finish = Vec::new();
    let n = freed_with(&secret, || {
        finish = init.finish(resp.response(), None).unwrap().finish_message;
    });
    assert_eq!(n, 0, "initiator, finishing");
    assert_eq!(freed_with(&secret, || drop(init)), 0, "initiator");
    let n = freed_with(&secret, || resp.complete(finish).unwrap());
    assert_eq!(n, 0, "responder, completing");
    assert_eq!(freed_with(&secret, || drop(resp)), 0, "responder");
}
