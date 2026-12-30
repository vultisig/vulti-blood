//! See Cargo.toml. The vault types are wrapped so that a session's secret is
//! known here (Blood's session is made from it); all else is the real core.
pub use real::{
    activity, backup, blob, code_import, cosign, csv, device, emergency, error, frost, genpass, health, idscan, item, list_model,
    login_page, merge, pairing, passkey, password_import, pq_identity, pq_share, quick, rng, seal, seal3, share, sharing, sites, ssh,
    sync, totp, unlock, usage, vault3, vaults, DeviceId, Ed25519, EdPublic, Error, PublicKey, Result, Scalar,
};

pub mod vault {
    pub use real::vault::*;
    use chacha20poly1305::aead::{Aead, KeyInit, Payload};
    use p256::elliptic_curve::PrimeField;
    use rand_core::{CryptoRng, TryCryptoRng, TryRng};
    use real::sharing::{KeyShare, PublicShares};
    use real::sync::{Merge, Reconciled, Resolution, VaultLog};
    use real::unlock::PartialUnlock;
    use real::Result;
    use std::collections::BTreeMap;
    use std::convert::Infallible;
    use std::ops::Deref;
    use std::sync::Mutex;
    use vy_sync::run::Tally;
    use vy_sync::sessions::{both, merging, Op, Side};
    use vy_sync::{up, Rng};

    /// `m` and `k` of the vaults made here, by their entry keys.
    static SECRETS: Mutex<BTreeMap<String, ([u8; 32], [u8; 32])>> = Mutex::new(BTreeMap::new());

    #[derive(Clone, Debug, serde::Serialize, serde::Deserialize)]
    #[serde(transparent)]
    pub struct VaultPublic(real::vault::VaultPublic);

    impl Deref for VaultPublic {
        type Target = real::vault::VaultPublic;
        fn deref(&self) -> &Self::Target {
            &self.0
        }
    }

    impl std::ops::DerefMut for VaultPublic {
        fn deref_mut(&mut self) -> &mut Self::Target {
            &mut self.0
        }
    }

    pub struct UnlockedVault {
        real: real::vault::UnlockedVault,
        /// None: a vault whose secret is not known here (counted).
        secret: Option<([u8; 32], [u8; 32])>,
    }

    impl Deref for UnlockedVault {
        type Target = real::vault::UnlockedVault;
        fn deref(&self) -> &Self::Target {
            &self.real
        }
    }

    /// `first`, then another generator's bytes.
    struct First<'a, R>(&'a [u8], &'a mut R);

    impl<R: CryptoRng> TryRng for First<'_, R> {
        type Error = Infallible;
        fn try_next_u32(&mut self) -> std::result::Result<u32, Infallible> {
            Ok(self.1.next_u32())
        }
        fn try_next_u64(&mut self) -> std::result::Result<u64, Infallible> {
            Ok(self.1.next_u64())
        }
        fn try_fill_bytes(&mut self, out: &mut [u8]) -> std::result::Result<(), Infallible> {
            if self.0.is_empty() {
                self.1.fill_bytes(out);
            } else {
                // `m` is drawn first, 32 bytes at once.
                assert_eq!(out.len(), self.0.len());
                out.copy_from_slice(self.0);
                self.0 = &[];
            }
            Ok(())
        }
    }

    impl<R: CryptoRng> TryCryptoRng for First<'_, R> {}

    /// One line for each comparison into the file `VY_COUNTS`.
    fn counted(what: &str) {
        use std::io::Write;
        if let Some(path) = std::env::var_os("VY_COUNTS") {
            let mut f = std::fs::OpenOptions::new().append(true).create(true).open(path).unwrap();
            f.write_all(format!("{what}\n").as_bytes()).unwrap();
        }
    }

    fn remember(v: &real::vault::VaultPublic, m: [u8; 32], k: [u8; 32]) {
        SECRETS.lock().unwrap().insert(v.entry3.clone(), (m, k));
    }

    impl VaultPublic {
        pub fn create(group: &p384::PublicKey, k: &p256::Scalar, rng: &mut impl CryptoRng) -> Result<(Self, UnlockedVault)> {
            let mut m = [0; 32];
            rng.fill_bytes(&mut m);
            let (v, u) = real::vault::VaultPublic::create(group, k, &mut First(&m, rng))?;
            let k: [u8; 32] = k.to_repr().into();
            remember(&v, m, k);
            Ok((VaultPublic(v), UnlockedVault { real: u, secret: Some((m, k)) }))
        }

        pub fn unlock(&self, shares: &PublicShares, partials: &[PartialUnlock], ks: &[(u8, p256::Scalar)]) -> Result<UnlockedVault> {
            let u = self.0.unlock(shares, partials, ks)?;
            // It opened, so nothing here fails: vault3.rs's `unwrap`.
            let r = self.0.challenge()?;
            let x_r = real::unlock::combine(shares, &r, partials)?;
            let k: [u8; 32] = real::pq_share::interpolate(ks)?.to_repr().into();
            let mut key = [0; 32];
            let wrap: &[u8] = b"vulti/vault-key/v3";
            let info = [wrap, &up::ec(&r), &up::ec(&shares.group_public)].concat();
            hkdf::Hkdf::<sha2::Sha256>::new(None, &[&up::ec(&x_r)[..], &k].concat()).expand(&info, &mut key).unwrap();
            let wrapped = hex::decode(&self.0.wrapped_m).unwrap();
            let m = chacha20poly1305::ChaCha20Poly1305::new((&key).into())
                .decrypt(&Default::default(), Payload { msg: &wrapped[50..], aad: wrap })
                .expect("the wrap that the core just opened");
            let m: [u8; 32] = m.try_into().unwrap();
            remember(&self.0, m, k);
            Ok(UnlockedVault { real: u, secret: Some((m, k)) })
        }

        pub fn restore(a: &KeyShare, b: &KeyShare, wrapped_m: &[u8], rng: &mut impl CryptoRng) -> Result<(Self, UnlockedVault)> {
            let (v, u) = real::vault::VaultPublic::restore(a, b, wrapped_m, rng)?;
            let secret = SECRETS.lock().unwrap().get(&v.entry3).copied();
            Ok((VaultPublic(v), UnlockedVault { real: u, secret }))
        }
    }

    impl UnlockedVault {
        pub fn create_decoy(&self, group: &p384::PublicKey, rng: &mut impl CryptoRng) -> Result<VaultPublic> {
            let v = self.real.create_decoy(group, rng)?;
            if let Some((m, k)) = self.secret {
                remember(&v, up::decoy(&m), k);
            }
            Ok(VaultPublic(v))
        }

        pub fn open_decoy(&self, decoy: &VaultPublic) -> Result<UnlockedVault> {
            let secret = self.secret.map(|(m, k)| (up::decoy(&m), k));
            Ok(UnlockedVault { real: self.real.open_decoy(&decoy.0)?, secret })
        }

        pub fn reconcile(&self, v: &VaultPublic, log: &mut VaultLog, now: u64, rng: &mut impl CryptoRng) -> Result<Reconciled> {
            self.checked("reconcile", v, log, now, rng, Op::Reconcile).map(|r| r.expect("a result"))
        }

        pub fn reconcile_copies(&self, v: &VaultPublic, log: &mut VaultLog, now: u64, rng: &mut impl CryptoRng) -> Result<Reconciled> {
            self.checked("reconcile_copies", v, log, now, rng, Op::Copies).map(|r| r.expect("a result"))
        }

        pub fn reconcile_merging(
            &self, v: &VaultPublic, log: &mut VaultLog, now: u64, rng: &mut impl CryptoRng, merge: Option<&Merge>,
        ) -> Result<Reconciled> {
            let Some(m) = merge else { return self.reconcile(v, log, now, rng) };
            merging(m.merge, || self.checked("reconcile_merging", v, log, now, rng, Op::Merging(m.id.into()))).map(|r| r.expect("a result"))
        }

        pub fn resolve(
            &self, v: &VaultPublic, log: &mut VaultLog, record: &str, how: Resolution, now: u64, rng: &mut impl CryptoRng,
        ) -> Result<()> {
            self.checked("resolve", v, log, now, rng, Op::Resolve(record.into(), how)).map(|_| ())
        }

        /// Both sides from the same random bytes, seeded by the test's.
        fn checked(&self, what: &str, v: &VaultPublic, log: &mut VaultLog, now: u64, rng: &mut impl CryptoRng, op: Op) -> Result<Option<Reconciled>> {
            let mut r = Rng::raw(rng.next_u64());
            let Some((m, k)) = self.secret else {
                counted("secret not known");
                return vy_sync::sessions::rust(&self.real, &v.0, log, &op, now, &mut r);
            };
            // Blood's session is new at each call and opens every record again:
            // of the calls on big logs, one in ten is compared.
            static BIG: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
            if log.len() > 300 && BIG.fetch_add(1, std::sync::atomic::Ordering::Relaxed) % 10 != 0 {
                counted("big log, not compared");
                return vy_sync::sessions::rust(&self.real, &v.0, log, &op, now, &mut r);
            }
            // Any group key does: a session has nothing of it.
            let group = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::new(p384::Scalar::ONE).unwrap());
            let scalar = vy_sync::scalar(k);
            let again = || real::vault::VaultPublic::create(&group, &scalar, &mut First(&m, &mut Rng::raw(1))).unwrap().1;
            let mut t = Tally::default();
            let side = Side { session: &self.real, public: &v.0, secret: [m, k].concat() };
            // As not mended: what a log takes in is checked as it comes, so
            // mending it again changes nothing (and here that is tested too).
            let given = both(&mut t, what, &side, &again, log, false, &op, now, &mut r);
            assert!(t.bad.is_empty(), "Blood and Rust differ: {:?}", t.bad);
            counted(match log.len() > 300 {
                _ if t.counted("ties_that_mattered") > 0 => "tie that mattered",
                true => "big log, compared",
                false => what,
            });
            given
        }
    }
}
