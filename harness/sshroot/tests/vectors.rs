//! What vulti-core pins or prints elsewhere, on both sides:
//! tests/hash_pins.rs (`ssh::fingerprint`, `ssh key`, `root` of a dealing
//! from a fixed generator), and one signature end to end.
use rand_core::{TryCryptoRng, TryRng};
use std::collections::BTreeMap;
use std::convert::Infallible;
use vr_sshroot::*;
use vulti_core::sharing::{dkg_deal_on, dkg_finalize, Dealing, KeyShare};
use vulti_core::Ed25519;

/// hash_pins.rs's generator.
struct Fixed(u64);

impl TryRng for Fixed {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        Ok(self.try_next_u64()? as u32)
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        Ok(z ^ (z >> 31))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
        for part in dst.chunks_mut(8) {
            let n = self.try_next_u64()?.to_le_bytes();
            part.copy_from_slice(&n[..part.len()]);
        }
        Ok(())
    }
}

impl TryCryptoRng for Fixed {}

/// hash_pins.rs's `dkg!`.
macro_rules! dkg {
    ($curve:ty, $scalar:ty, $rng:expr) => {{
        let dealt: Vec<_> = [1u8, 2, 3].iter().map(|&m| dkg_deal_on::<$curve>(m, 2, b"hash-pins", $rng).unwrap()).collect();
        let dealings: Vec<Dealing<$curve>> = dealt.iter().map(|(_, d)| d.clone()).collect();
        let shares: Vec<KeyShare<$curve>> = [1u8, 2, 3]
            .iter()
            .map(|&me| {
                let got: BTreeMap<u8, $scalar> =
                    dealt.iter().zip([1u8, 2, 3]).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
                dkg_finalize(me, 2, &[1, 2, 3], b"hash-pins", &dealings, &got).unwrap()
            })
            .collect();
        shares
    }};
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// The pins are read from the core's own file, so a typing error here cannot
/// pass.
#[test]
fn hash_pins() {
    let file = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let data: Vec<u8> = (0..300u32).map(|i| (i * 7 + 3) as u8).collect();
    let print = String::from_utf8(blood::fingerprint(&data).unwrap()).unwrap();
    assert_eq!(print, "SHA256:BHc/hybIHK/PoaCagmZLmLANICEDGhcVvKEVTy2tNHI");
    assert!(file.contains(&format!("\"{print}\"")));

    let rng = &mut Fixed(2);
    let _ = dkg!(p256::NistP256, p256::Scalar, rng);
    let _ = dkg!(p384::NistP384, p384::Scalar, rng);
    let root = dkg!(Ed25519, curve25519_dalek::Scalar, rng);
    let share = rust::fields(&root[0]);
    let key = hex(&blood::public_key(&share.public, &[9; 16]).unwrap());
    assert_eq!(key, "0dad63ff0eeb2562564698621280a3dbbb2c84fffaff3e0010c20cf940d43908");
    assert!(file.contains(&format!("\"{key}\"")));
    println!("hash_pins.rs: `ssh::fingerprint` and `ssh key` reproduced by blood");
}

/// The answers of the two sides are told apart: each code by name, once.
#[test]
fn every_error_is_its_own() {
    use curve25519_dalek::Scalar;
    let secret = Scalar::from(5u64);
    let p = |s: Scalar| cases::point(&s);
    let public = Pub { epoch: 0, threshold: 2, group: p(secret), members: vec![(1, p(secret)), (2, p(secret))], cosigners: vec![] };
    let share = |id| Share { id, secret: secret.to_bytes(), public: public.clone() };
    let data = cases::sshsig(b"git", b"", b"sha256", &[1; 32]);
    let key = rust::ed25519_blob(&[1; 32]).unwrap();
    let (k, r) = ([7u8; 16], [9u8; 64]);
    type Sign = fn(&Share, &[u8], &[u8], &[u8; 64], &[u8], &[u8], &[Part]) -> Out;
    type Commit = fn(&Share, &[u8], &[u8; 64]) -> Out;
    for (commit, sign) in [(blood::commit as Commit, blood::sign_share as Sign), (rust::commit, rust::sign_share)] {
        let mine = commit(&share(1), &k, &r).unwrap();
        let me = (1u8, mine.clone());
        assert_eq!(commit(&share(1), &k[..15], &r), Err(MALFORMED));
        assert_eq!(commit(&share(0), &k, &r), Err(BAD_DEVICE_ID));
        assert_eq!(commit(&share(3), &k, &r), Err(BAD_DEVICE_ID));
        let bad = Share { secret: [0xff; 32], ..share(1) };
        assert_eq!(commit(&bad, &k, &r), Err(MALFORMED));
        let odd = Share { public: Pub { group: [0; 32], ..public.clone() }, ..share(1) };
        assert_eq!(commit(&odd, &k, &r), Err(BAD_POINT));
        assert_eq!(sign(&share(1), &k, &k, &r, &data, &key, &[me.clone()]), Err(not_enough(2, 1)));
        assert_eq!(sign(&share(1), &k, &k, &r, &data, &key, &[]), Err(SIGN_FAILED));
        assert_eq!(sign(&share(1), &k, &k, &r, b"x", &key, &[me.clone()]), Err(NOT_SIGNABLE));
        assert_eq!(sign(&share(1), &k, &k, &r, &data, b"x", &[me.clone()]), Err(BAD_SSH_KEY));
        assert_eq!(sign(&share(1), &k, &k, &r, &data, &key, &[me.clone(), (2, mine.clone())]).map(|z| z.len()), Ok(32));
        assert_eq!(sign(&share(1), &k, &k, &r, &data, &key, &[me.clone(), (0, mine.clone())]), Err(BAD_DEVICE_ID));
        assert_eq!(sign(&share(1), &k, &k, &r, &data, &key, &[me, (2, vec![])]), Err(SIGN_FAILED));
    }
}
