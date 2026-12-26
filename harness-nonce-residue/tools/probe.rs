
/// SCRATCH ONLY (tools/fix.sh): `sign_retirement` is private to the crate.
impl UnlockedVault {
    #[doc(hidden)]
    pub fn probe_retirement(&self, message: &[u8], rng: &mut impl CryptoRng) -> (Vec<u8>, Vec<u8>) {
        let RetireSig(ec, pq) = self.sign_retirement(message, rng).unwrap();
        (ec.to_der().as_bytes().to_vec(), pq.to_vec())
    }
}
