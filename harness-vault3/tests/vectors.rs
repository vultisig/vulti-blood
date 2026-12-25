//! Through the core itself: `VaultPublic::create`, `unlock` and
//! `create_decoy` of the pinned vulti-core, whose own vault3.rs is not the
//! file compiled into this crate, and the two pins of its
//! tests/hash_pins.rs that are made of vault3's keys ("vault" and "decoy
//! vault"). The random bytes the core takes are taped and given to Blood.
use core::convert::Infallible;
use p384::NistP384;
use rand_core::{TryCryptoRng, TryRng};
use std::collections::BTreeMap;
use vk3_vault3::*;
use vulti_core::sharing::{dkg_deal_on, dkg_finalize, Dealing, KeyShare};
use vulti_core::unlock::partial_unlock;
use vulti_core::vault::VaultPublic;
use vulti_core::{pq_share, Scalar};

/// hash_pins.rs `Fixed`, and a tape of what it gave.
struct Fixed(u64, Vec<u8>);

impl Fixed {
    fn new(seed: u64) -> Self {
        Fixed(seed, vec![])
    }
}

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
        self.1.extend_from_slice(dst);
        Ok(())
    }
}

impl TryCryptoRng for Fixed {}

fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| {
        (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b)
    });
    format!("{h:032x}")
}

/// hash_pins.rs `vault`, up to the call that makes it.
fn shares(seed: u64, rng: &mut Fixed) -> (Vec<KeyShare>, Scalar) {
    let dealt: Vec<_> = [1u8, 2, 3].iter().map(|&m| dkg_deal_on::<NistP384>(m, 2, b"hash-pins", rng).unwrap()).collect();
    let dealings: Vec<Dealing<NistP384>> = dealt.iter().map(|(_, d)| d.clone()).collect();
    let k = Scalar::from(0x5eed_u64 + seed);
    let made: Vec<KeyShare> = [1u8, 2, 3]
        .iter()
        .map(|&me| {
            let got: BTreeMap<u8, p384::Scalar> = dealt.iter().zip([1u8, 2, 3]).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
            dkg_finalize(me, 2, &[1, 2, 3], b"hash-pins", &dealings, &got).unwrap()
        })
        .collect();
    let ks = pq_share::deal(&k, 2, &[1, 2, 3], rng).unwrap();
    (made.into_iter().map(|s| { let id = s.id; s.with_pq(ks[&id]) }).collect(), k)
}

/// The stored form of a vault, made of what Blood says of its keys.
fn stored(dump: &[u8], wrapped: &[u8]) -> Vec<u8> {
    serde_json::to_vec(&VaultPublic {
        entry3: hex::encode(&dump[209..1442]),
        wrapped_m: hex::encode(wrapped),
        retire_ec: p384::PublicKey::from_sec1_bytes(&dump[1442..1491]).unwrap(),
        retire_pq: hex::encode(&dump[1491..]),
    })
    .unwrap()
}

fn compressed(p: &p384::PublicKey) -> Vec<u8> {
    use p384::elliptic_curve::sec1::ToSec1Point;
    p.to_sec1_point(true).as_bytes().to_vec()
}

fn k_bytes(k: &Scalar) -> Vec<u8> {
    use p256::elliptic_curve::ff::PrimeField;
    k.to_repr().to_vec()
}

/// A vault made by the core, its decoy, and the same made by Blood from the
/// same random bytes.
fn both(seed: u64, others: &mut Fixed) -> [(Vec<u8>, Vec<u8>); 2] {
    let rng = &mut Fixed::new(seed);
    let (shares, k) = shares(seed, rng);
    let public = shares[0].public.clone();
    let (group, kb) = (compressed(&public.group_public), k_bytes(&k));
    rng.1.clear();
    let (vault, open) = VaultPublic::create(&public.group_public, &k, rng).unwrap();
    let tape = std::mem::take(&mut rng.1);
    let (keys, used) = blood::keys(None, &tape, &kb, 0);
    let keys = keys.unwrap();
    assert_eq!(used, 32);
    let (wrapped, taken) = blood::wrap(&keys[144..176], &group, &kb, &tape[32..]);
    let wrapped = wrapped.unwrap();
    assert_eq!(taken as usize, tape.len() - 32);
    let first = (serde_json::to_vec(&vault).unwrap(), stored(&keys, &wrapped));

    // As hash_pins.rs `vault_and_sync` goes on with `others`.
    let ch = vault.challenge().unwrap();
    assert!(blood::challenge(&wrapped).unwrap() == compressed(&ch));
    let partials = [0, 2].map(|i: usize| partial_unlock(&shares[i], &ch, others).unwrap());
    let ks = [0, 2].map(|i: usize| (shares[i].id, shares[i].pq.unwrap()));
    // The core unlocks what Blood wrapped.
    let blood_vault: VaultPublic = serde_json::from_slice(&first.1).unwrap();
    let unlocked = blood_vault.unlock(&public, &partials, &ks).unwrap();
    assert!(open.cosign_proof(b"request") == unlocked.cosign_proof(b"request"));
    let _ = open.seal_local(b"label", b"plain", others);
    others.1.clear();
    let decoy = open.create_decoy(&public.group_public, others).unwrap();
    let tape = std::mem::take(&mut others.1);
    let dk = blood::keys(None, &keys[144..176], &kb, 1).0.unwrap();
    let wrapped = blood::wrap(&dk[144..176], &group, &kb, &tape).0.unwrap();
    [first, (serde_json::to_vec(&decoy).unwrap(), stored(&dk, &wrapped))]
}

#[test]
fn hash_pins_vault_and_its_decoy_are_reproduced() {
    let source = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    for (i, (core, blood)) in both(3, &mut Fixed::new(5)).iter().enumerate() {
        assert!(core == blood, "{i}");
        assert!(source.contains(&format!("\"{} bytes, {}\"", blood.len(), fnv(blood))), "{i}: not the pin");
    }
}

/// The same for 200 other vaults.
#[test]
fn vaults_made_by_the_core() {
    for seed in 100..300 {
        for (i, (core, blood)) in both(seed, &mut Fixed::new(seed + 1000)).iter().enumerate() {
            assert!(core == blood, "vault {seed}, {i}");
        }
    }
}
