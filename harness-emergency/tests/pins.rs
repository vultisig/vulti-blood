//! What earlier builds of the core gave: `emergency_keys` of vulti-core's
//! tests/hash_pins.rs pins five texts and sealed shares to the bytes of the
//! hash crates before the present ones. Blood gives the same, and opens them.
//! (The shares are dealt by the core's sharing.rs, as there.)

use std::collections::BTreeMap;
use vem_emergency::*;
use vulti_core::sharing::{dkg_deal, dkg_finalize};
use vulti_core::{pq_share, vault::VaultPublic};

/// hash_pins.rs's `Fixed`.
struct Fixed(u64);

impl rand_core::TryRng for Fixed {
    type Error = core::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> {
        Ok(self.try_next_u64()? as u32)
    }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        Ok(z ^ (z >> 31))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Self::Error> {
        for part in dst.chunks_mut(8) {
            let n = self.try_next_u64()?.to_le_bytes();
            part.copy_from_slice(&n[..part.len()]);
        }
        Ok(())
    }
}

impl rand_core::TryCryptoRng for Fixed {}

impl Fixed {
    /// What it gives when asked for each of `sizes` in turn.
    fn draws(&mut self, sizes: &[usize]) -> Vec<u8> {
        use rand_core::TryRng;
        let mut out = vec![];
        for &n in sizes {
            let mut b = vec![0; n];
            self.try_fill_bytes(&mut b).unwrap();
            out.extend(b);
        }
        out
    }
}

/// hash_pins.rs's `fnv`.
fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| {
        (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b)
    });
    format!("{} bytes, {h:032x}", bytes.len())
}

/// Device 3's share of hash_pins.rs's `vault(3)`, as JSON.
fn share3() -> serde_json::Value {
    let rng = &mut Fixed(3);
    let all = [1u8, 2, 3];
    let dealt: Vec<_> = all.iter().map(|&m| dkg_deal(m, 2, b"hash-pins", rng).unwrap()).collect();
    let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
    let got: BTreeMap<u8, p384::Scalar> = dealt.iter().zip(all).map(|((s, _), d)| (d, s.share_for(3).unwrap())).collect();
    let share = dkg_finalize(3, 2, &all, b"hash-pins", &dealings, &got).unwrap();
    let k = p256::Scalar::from(0x5eed_u64 + 3);
    let ks = pq_share::deal(&k, 2, &all, rng).unwrap();
    let share = share.with_pq(ks[&3]);
    VaultPublic::create(&share.public.group_public, &k, rng).unwrap();
    serde_json::to_value(&share).unwrap()
}

fn call(op: i64, x: Args) -> Vec<u8> {
    let (a, used) = blood::call(op, x);
    assert_eq!(used, x.random.len() as u64);
    a.unwrap().1
}

#[test]
fn emergency_keys() {
    let rng = &mut Fixed(8);
    let mut share = share3();
    share["id"] = 4.into();
    let four = serde_json::to_vec(&share).unwrap();
    let pass = "correct horse battery staple";
    for (p, want) in [(pass, "332 bytes, 49afd9376f4113df345a76dee0ad48b0"), (&*"long passphrase ".repeat(6), "332 bytes, e243259ae96e15e6de033973594d75dc")] {
        let random = rng.draws(&[16, 12]);
        let text = call(SEAL_KEY, Args { a: &four, b: p.as_bytes(), random: &random, ..Args::default() });
        assert_eq!(fnv(&text), want);
        assert!(blood::call(OPEN, Args { a: &text, b: p.as_bytes(), c: &four, ..Args::default() }).0.is_ok());
    }
    let random = rng.draws(&[48, 32, 64, 16, 12]);
    let text = call(DECOY_KEY, Args { n: 1, b: pass.as_bytes(), random: &random, ..Args::default() });
    assert_eq!(fnv(&text), "332 bytes, e77b8c56f843c6d9e79150b0f6abc551");

    share["id"] = 5.into();
    let random = rng.draws(&[12]);
    let sealed = call(HIDDEN_SEAL, Args { a: &[3; 16], b: &serde_json::to_vec(&share).unwrap(), random: &random, ..Args::default() });
    assert_eq!(fnv(&sealed), "145 bytes, 9e50aa687ce4586b0759b7e1ebc2e224");
    assert!(blood::call(HIDDEN_OPEN, Args { a: &[3; 16], b: &sealed, c: &four, ..Args::default() }).0.is_ok());

    let random = rng.draws(&[16, 12]);
    let code = call(SEAL_CODE, Args { a: &four, b: pass.as_bytes(), c: &sealed, random: &random, ..Args::default() });
    assert_eq!(fnv(&code), "622 bytes, de4de31247ff761f937f5cb6b82275cb");
    println!("all five pins of hash_pins.rs `emergency_keys` are Blood's");
}
