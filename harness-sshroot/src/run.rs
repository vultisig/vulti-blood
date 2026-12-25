//! What every test here counts and prints, and the cases' generator. (The
//! frame and the generator are harness-seal's.)
use crate::*;

pub fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

pub struct Run {
    name: &'static str,
    salt: u64,
    seed: u64,
    first: u64,
    cases: u64,
    /// Cases that ran to their end.
    ran: u64,
    compared: u64,
    mismatches: u64,
    bad: Vec<String>,
    notes: std::collections::BTreeMap<String, u64>,
}

impl Run {
    pub fn new(name: &'static str, salt: u64, default_cases: u64) -> Self {
        let seed = env("VR_SEED", 0x5652_2d53_5348_0000) ^ salt;
        let cases = env("VR_CASES", (default_cases * env("VR_PERCENT", 100)).div_ceil(100));
        Run { name, salt, seed, first: env("VR_FIRST", 0), cases, ran: 0, compared: 0, mismatches: 0, bad: vec![], notes: Default::default() }
    }

    /// Every case once, shared among the machine's threads (VR_THREADS).
    /// A case depends on its number alone, so how they are shared changes
    /// nothing but the order.
    pub fn each(&mut self, f: impl Fn(&mut Run, u64) + Sync) {
        let threads = env("VR_THREADS", std::thread::available_parallelism().map_or(1, |n| n.get() as u64));
        let next = std::sync::atomic::AtomicU64::new(self.first);
        let end = self.first + self.cases;
        let parts: Vec<Run> = std::thread::scope(|s| {
            let work: Vec<_> = (0..threads)
                .map(|_| {
                    let mut part = Run { compared: 0, mismatches: 0, bad: vec![], notes: Default::default(), ran: 0, ..*self };
                    let (next, f) = (&next, &f);
                    s.spawn(move || {
                        loop {
                            let i = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                            if i >= end {
                                return part;
                            }
                            f(&mut part, i);
                            part.ran += 1;
                        }
                    })
                })
                .collect();
            work.into_iter().map(|w| w.join().expect("a worker panicked")).collect()
        });
        for p in parts {
            self.ran += p.ran;
            self.compared += p.compared;
            self.mismatches += p.mismatches;
            self.bad.extend(p.bad);
            for (what, n) in p.notes {
                *self.notes.entry(what).or_default() += n;
            }
        }
        assert_eq!(self.ran, self.cases);
    }

    pub fn rng(&self, i: u64) -> Rng {
        Rng::for_case(self.seed, i)
    }

    pub fn count(&mut self, what: impl Into<String>) {
        *self.notes.entry(what.into()).or_default() += 1;
    }

    pub fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 20 {
            self.bad.push(format!("case {i} (VR_SEED={:#x} VR_FIRST={i} VR_CASES=1): {what}: {detail}", self.seed ^ self.salt));
        }
    }

    /// The two answers are the same bytes or the same refusal. What is
    /// printed of a difference is lengths and codes, never the bytes.
    pub fn same(&mut self, i: u64, what: &str, b: &Out, r: &Out) {
        self.compared += 1;
        if b != r {
            let show = |o: &Out| match o {
                Ok(v) => format!("{} bytes", v.len()),
                Err(c) => format!("code {c}"),
            };
            self.fail(i, what, format!("blood {} / rust {}", show(b), show(r)));
        }
    }

    /// The same, of answers that are no bytes (none of them secret).
    pub fn same_as<T: PartialEq + std::fmt::Debug>(&mut self, i: u64, what: &str, b: T, r: T) {
        self.compared += 1;
        if b != r {
            self.fail(i, what, format!("blood {b:?} / rust {r:?}"));
        }
    }

    /// Something that must hold whatever the two sides say.
    pub fn must(&mut self, i: u64, what: &str, ok: bool) {
        self.compared += 1;
        if !ok {
            self.fail(i, what, "does not hold".into());
        }
    }

    pub fn done(self) {
        let notes: Vec<String> = self.notes.iter().map(|(w, n)| format!("{w}={n}")).collect();
        println!(
            "{}: cases={} compared={} mismatches={} seed={:#x} first={}\n    {}",
            self.name, self.ran, self.compared, self.mismatches, self.seed ^ self.salt, self.first, notes.join(" ")
        );
        for b in self.bad.iter().take(20) {
            println!("  MISMATCH {b}");
        }
        assert_eq!(self.mismatches, 0, "{}: {} mismatches", self.name, self.mismatches);
    }
}

pub fn label(o: &Out) -> String {
    match o {
        Ok(_) => "ok".into(),
        Err(c) if *c <= -10000 => "e_count".into(),
        Err(c) => format!("e{}", -c),
    }
}

/// xoshiro256** seeded by splitmix64: the cases, not a secret.
pub struct Rng([u64; 4]);

impl Rng {
    pub fn new(seed: u64) -> Self {
        let mut z = seed;
        let mut next = || {
            z = z.wrapping_add(0x9e37_79b9_7f4a_7c15);
            let mut x = z;
            x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
            x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
            x ^ (x >> 31)
        };
        Rng([next(), next(), next(), next()])
    }

    /// The generator of case `i` under `seed`: any case replays alone.
    pub fn for_case(seed: u64, i: u64) -> Self {
        Rng::new(seed ^ i.wrapping_mul(0xd6e8_feb8_6659_fd93).rotate_left(17))
    }

    pub fn u64(&mut self) -> u64 {
        let s = &mut self.0;
        let r = s[1].wrapping_mul(5).rotate_left(7).wrapping_mul(9);
        let t = s[1] << 17;
        s[2] ^= s[0];
        s[3] ^= s[1];
        s[1] ^= s[2];
        s[0] ^= s[3];
        s[2] ^= t;
        s[3] = s[3].rotate_left(45);
        r
    }

    /// 0..=max.
    pub fn upto(&mut self, max: u64) -> u64 {
        ((self.u64() as u128 * (max as u128 + 1)) >> 64) as u64
    }

    /// True once in `n`.
    pub fn one_in(&mut self, n: u64) -> bool {
        self.upto(n - 1) == 0
    }

    pub fn pick<'a, T>(&mut self, of: &'a [T]) -> &'a T {
        &of[self.upto(of.len() as u64 - 1) as usize]
    }

    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = vec![0u8; n];
        for c in v.chunks_mut(8) {
            let w = self.u64().to_le_bytes();
            c.copy_from_slice(&w[..c.len()]);
        }
        v
    }

    /// 0..=max bytes.
    pub fn some(&mut self, max: u64) -> Vec<u8> {
        let n = self.upto(max) as usize;
        self.bytes(n)
    }

    pub fn array<const N: usize>(&mut self) -> [u8; N] {
        self.bytes(N).try_into().unwrap()
    }
}
