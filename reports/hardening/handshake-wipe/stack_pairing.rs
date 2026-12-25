//! What a pairing handshake leaves on the stack below its caller: none of
//! the secrets it is made of, and no key of a session that is gone. Read
//! back as the dead memory it is; everything here is made from fixed seeds.

use chacha20poly1305::aead::{Aead, KeyInit, Payload};
use chacha20poly1305::ChaCha20Poly1305;
use libcrux_ml_kem::mlkem768;
use p384::elliptic_curve::{point::AffineCoordinates, Field, PrimeField};
use std::hint::black_box;
use vulti_core::pairing::{Initiator, Purpose, Responder, Session, SoftwareIdentity};

const DEPTH: usize = 512 * 1024;

/// Fixed bytes, so that a second run has the first one's secrets.
#[derive(Clone)]
struct Det(u64);

impl rand_core::TryRng for Det {
    type Error = std::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> {
        Ok(self.try_next_u64()? as u32)
    }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let z = (self.0 ^ (self.0 >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        let z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        Ok(z ^ (z >> 31))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Self::Error> {
        for part in dst.chunks_mut(8) {
            let word = self.try_next_u64()?.to_le_bytes();
            part.copy_from_slice(&word[..part.len()]);
        }
        Ok(())
    }
}
impl rand_core::TryCryptoRng for Det {}

fn in_memory<T>(value: &T) -> Vec<u8> {
    let at = value as *const T as *const u8;
    (0..std::mem::size_of::<T>())
        .map(|i| unsafe { at.add(i).read_volatile() })
        .collect()
}

/// The key `session` sends with, found among its bytes by what it seals.
fn sending_key(session: &mut Session) -> Vec<u8> {
    let bytes = in_memory(session);
    let sealed = session.seal(b"").unwrap();
    let opens = |key: &&[u8]| {
        let text = Payload { msg: b"", aad: &session.session_id };
        let cipher = ChaCha20Poly1305::new_from_slice(key).unwrap();
        cipher.encrypt(&[0u8; 12].into(), text).unwrap() == sealed
    };
    bytes.windows(32).find(opens).unwrap().to_vec()
}

#[inline(never)]
fn clear() {
    black_box(&mut [0u8; DEPTH]);
}

/// How often each needle is in the stack from here down.
#[inline(never)]
fn count(needles: &[(&'static str, Vec<u8>)], found: &mut [usize]) {
    let below = std::mem::MaybeUninit::<[u8; DEPTH]>::uninit();
    let start = black_box(below.as_ptr().cast::<u8>());
    let at = |i: usize| unsafe { start.add(i).read_volatile() };
    for (n, (name, needle)) in needles.iter().enumerate() {
        for i in 0..DEPTH - needle.len() {
            if needle.iter().enumerate().all(|(j, b)| at(i + j) == *b) {
                found[n] += 1;
                if std::env::var_os("STACK_SHOW").is_some() {
                    SPOTS.lock().unwrap().push((*name, start as usize + i, DEPTH - i));
                }
            }
        }
    }
}
static SPOTS: std::sync::Mutex<Vec<(&str, usize, usize)>> = std::sync::Mutex::new(Vec::new());

/// `call` in a frame of its own: inlined, what it moves would lie in the
/// frame that looks, above what is searched.
#[inline(never)]
fn apart<A>(call: impl FnOnce(A), on: A) {
    call(on);
    black_box(());
}

/// How often each needle is left by `call` on what `ready` made.
fn left<A>(
    needles: Vec<(&'static str, Vec<u8>)>,
    ready: impl FnOnce() -> A + Send + 'static,
    call: impl FnOnce(A) + Send + 'static,
) -> Vec<(&'static str, usize)> {
    let look = move || {
        let mut found = vec![0; needles.len()];
        SPOTS.lock().unwrap().reserve(1000);
        let on = black_box(ready());
        clear();
        MARK.store(1, std::sync::atomic::Ordering::SeqCst);
        apart(call, on);
        count(&needles, &mut found);
        for (name, at, deep) in SPOTS.lock().unwrap().drain(..) {
            println!("SPOT {name:24} {at:#x} deep {deep}");
        }
        needles.iter().map(|n| n.0).zip(found).collect()
    };
    let on = std::thread::Builder::new().stack_size(16 << 20);
    on.spawn(look).unwrap().join().unwrap()
}
#[no_mangle]
pub static MARK: std::sync::atomic::AtomicUsize = std::sync::atomic::AtomicUsize::new(0);

/// One pairing from fixed seeds, and every secret in it.
struct Known {
    me: SoftwareIdentity,
    phone: SoftwareIdentity,
    qr: (&'static str, Vec<u8>),
    ephemeral: Vec<(&'static str, Vec<u8>)>,
    answering: Vec<(&'static str, Vec<u8>)>,
    x: (&'static str, Vec<u8>),
    seed: (&'static str, Vec<u8>),
    session: Vec<(&'static str, Vec<u8>)>,
    response: Vec<u8>,
    finish: Vec<u8>,
}

const A: Det = Det(11);
const B: Det = Det(22);
const C: Det = Det(33);

fn scalar(rng: &mut Det) -> (p384::Scalar, Vec<(&'static str, Vec<u8>)>) {
    let s = p384::Scalar::random(rng);
    (
        s,
        vec![
            ("ephemeral, as it lies", in_memory(&s)),
            ("ephemeral, written out", s.to_repr().to_vec()),
        ],
    )
}

fn known() -> &'static Known {
    let me = SoftwareIdentity::generate(&mut Det(1));
    let phone = SoftwareIdentity::generate(&mut Det(2));
    let init = Initiator::new(Purpose::Pair, &me, &mut A.clone()).unwrap();
    let (_, ephemeral) = scalar(&mut A.clone());
    let mut rng = B.clone();
    let (theirs, answering) = scalar(&mut rng);
    let mut seed = [0u8; 64];
    rand_core::Rng::fill_bytes(&mut rng, &mut seed);
    let offer = init.offer();
    let x = (offer.ephemeral.to_projective() * theirs).to_affine();
    let x: [u8; 48] = p384::PublicKey::from_affine(x).unwrap().as_affine().x().into();
    let qr = ("QR secret", offer.secret.to_vec());
    let (response, waiting) = Responder::respond(offer, &phone, None, &mut B.clone()).unwrap();
    let (finish, mut a) = init.finish(&me, &response, None, &mut C.clone()).unwrap();
    let mut b = waiting.complete(&finish).unwrap();
    let pair = mlkem768::generate_key_pair(seed);
    let ct: [u8; 1088] = finish[..1088].try_into().unwrap();
    let ss = mlkem768::decapsulate(pair.private_key(), &ct.into());
    let session = vec![
        ("key, initiator sends", sending_key(&mut a)),
        ("key, responder sends", sending_key(&mut b)),
        ("ML-KEM shared secret", ss.to_vec()),
    ];
    Box::leak(Box::new(Known {
        me, phone, qr, ephemeral, answering,
        x: ("ECDH x", x.to_vec()),
        seed: ("ML-KEM seed", seed.to_vec()),
        session, response, finish,
    }))
}

fn none(what: &str, found: Vec<(&'static str, usize)>) {
    println!("{what}: {found:?}");
    assert!(found.iter().all(|f| f.1 == 0), "{what}: {found:?}");
}

/// Near the top, where the search itself needs a little room, and far down.
#[test]
fn it_would_be_seen() {
    #[inline(never)]
    fn copy<const PAD: usize>(secret: &[u8]) {
        let mut frame = [0u8; PAD];
        frame[..16].copy_from_slice(&secret[..16]);
        black_box(&mut frame);
    }
    let k = known();
    for copy in [copy::<512>, copy::<4096>, copy::<100_000>] {
        let secret = k.qr.1.clone();
        let found = left(vec![k.qr.clone()], move || secret, move |s| copy(&s));
        assert!(found[0].1 > 0);
    }
}

#[test]
fn a_new_offer() {
    let k = known();
    let needles = [vec![k.qr.clone()], k.ephemeral.clone()].concat();
    let found = left(needles, || (), move |()| {
        drop(Box::new(Initiator::new(Purpose::Pair, &k.me, &mut A.clone()).unwrap()))
    });
    none("new", found);
}

#[test]
fn an_answer() {
    let k = known();
    let needles = [vec![k.qr.clone(), k.x.clone(), k.seed.clone()], k.answering.clone()].concat();
    let ready = move || Box::new(Initiator::new(Purpose::Pair, &k.me, &mut A.clone()).unwrap());
    let found = left(needles, ready, move |init| {
        let made = Responder::respond(init.offer(), &k.phone, None, &mut B.clone()).unwrap();
        drop(Box::new(made.1));
    });
    none("respond", found);
}

#[test]
fn a_finish() {
    let k = known();
    let needles = [vec![k.qr.clone(), k.x.clone()], k.ephemeral.clone(), k.session.clone()].concat();
    let ready = move || Box::new(Initiator::new(Purpose::Pair, &k.me, &mut A.clone()).unwrap());
    let found = left(needles, ready, move |init| {
        drop(Box::new(init.finish_boxed(&k.me, &k.response, None, &mut C.clone()).unwrap().1))
    });
    none("finish", found);
}

#[test]
fn a_completion() {
    let k = known();
    let needles = [vec![k.qr.clone(), k.x.clone(), k.seed.clone()], k.session.clone()].concat();
    let ready = move || {
        let init = Initiator::new(Purpose::Pair, &k.me, &mut A.clone()).unwrap();
        Box::new(Responder::respond(init.offer(), &k.phone, None, &mut B.clone()).unwrap().1)
    };
    let found = left(needles, ready, move |waiting| {
        drop(Box::new(waiting.complete_boxed(&k.finish).unwrap()))
    });
    none("complete", found);
}

/// One message each way: the ciphers' own working copies.
#[test]
fn a_message() {
    let k = known();
    let ready = move || {
        let init = Initiator::new(Purpose::Pair, &k.me, &mut A.clone()).unwrap();
        let sealed = Vec::new();
        Box::new((init.finish(&k.me, &k.response, None, &mut C.clone()).unwrap().1, sealed))
    };
    let found = left(k.session[..2].to_vec(), ready, |mut s| {
        s.1 = s.0.seal(b"hello").unwrap();
        assert!(s.0.open(&s.1).is_err());
        drop(s);
    });
    none("seal and open", found);
}
