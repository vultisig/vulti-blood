
// ---- What follows is not the core's: harness-pairing/src/peek.rs, added by
// ---- its build.rs to a copy of pairing.rs.

impl Initiator {
    /// The offer, the ephemeral scalar.
    pub fn peek(&self) -> Vec<u8> {
        [&self.offer.to_bytes()[..], &self.ephemeral.to_bytes()].concat()
    }
}

impl Responder {
    /// The offer, th1, x, the KEM's seed, the pin's ML-DSA key.
    pub fn peek(&self) -> Vec<u8> {
        let mut b = [&self.offer.to_bytes()[..], &self.th1, &self.x, &self.kem_seed].concat();
        if let Some(p) = &self.pin {
            b.extend_from_slice(&p.pq.0);
        }
        b
    }
}

impl Session {
    pub fn set_counters(&mut self, send: u64, recv: u64) {
        self.send.counter = send;
        self.recv.counter = recv;
    }
    pub fn counters(&self) -> (u64, u64) {
        (self.send.counter, self.recv.counter)
    }
}
