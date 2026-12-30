//! blood/seal's kept.blood against vulti-core's frost.rs `seal_kept` and
//! `open_kept` (reports/crypto/sshroot.md): the same random bytes, the same
//! device keys, the same bytes or the same refusal. A case comes from
//! (VS_SEED, its number) alone; VS_FIRST and VS_CASES replay one, VS_PERCENT
//! scales the counts.
//!
//! Nothing here prints a key or a share: a mismatch is named by its case.
use std::collections::BTreeMap;
use vs_seal::*;
use vulti_core::frost;
use vulti_core::quick::DeviceKey;
use vulti_core::{Error, PublicKey};

extern "C" {
    fn vs_seal_kept(
        to: *const u8, tl: usize, s: *const u8, sl: usize, r: *const u8, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize,
    ) -> i64;
    fn vs_open_kept(ctx: u64, to: *const u8, tl: usize, s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i64;
}

/// As vs_seal::blood's: a pattern first, and the trap code after.
fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
    let mut o = vec![0xa5u8; cap];
    let r = f(o.as_mut_ptr(), cap);
    if blood::last_trap() != 0 {
        return Err(TRAPPED);
    }
    if r < 0 {
        return Err(r);
    }
    o.truncate(r as usize);
    Ok(o)
}

fn b_seal(to: &[u8], share: &[u8], random: &[u8]) -> (Out, u64) {
    let mut used = [0u8; 8];
    let u = used.as_mut_ptr();
    let o = out(share.len() + 49, |o, ol| unsafe {
        vs_seal_kept(to.as_ptr(), to.len(), share.as_ptr(), share.len(), random.as_ptr(), random.len(), o, ol, u, 8)
    });
    (o, u64::from_le_bytes(used))
}

fn b_open(ctx: u64, own: &[u8], sealed: &[u8]) -> Out {
    out(sealed.len(), |o, ol| unsafe { vs_open_kept(ctx, own.as_ptr(), own.len(), sealed.as_ptr(), sealed.len(), o, ol) })
}

fn key(b: &[u8]) -> Result<PublicKey, i64> {
    PublicKey::from_sec1_bytes(b).map_err(|_| BAD_POINT)
}

fn r_seal(to: &[u8], share: &[u8], random: &[u8]) -> (Out, u64) {
    let to = match key(to) {
        Ok(p) => p,
        Err(c) => return (Err(c), 0),
    };
    let mut rng = rust::Given::new(random);
    let r = frost::seal_kept(&to, share, &mut rng).map_err(rust::code);
    (if rng.dry { Err(NO_RANDOM) } else { r }, rng.at as u64)
}

struct HostKey(u64);

impl DeviceKey for HostKey {
    fn ecdh(&self, peer: &PublicKey) -> vulti_core::Result<[u8; 32]> {
        use p256::elliptic_curve::sec1::ToSec1Point;
        let mut x = [0u8; 32];
        if host::ecdh(self.0, peer.to_sec1_point(false).as_bytes(), &mut x) != 0 {
            return Err(Error::DeviceKey(String::new()));
        }
        Ok(x)
    }
}

fn r_open(ctx: u64, own: &[u8], sealed: &[u8]) -> Out {
    frost::open_kept(&HostKey(ctx), &key(own)?, sealed).map_err(rust::code)
}

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

#[derive(Default)]
struct Tally {
    ran: u64,
    compared: u64,
    mismatches: u64,
    bad: Vec<String>,
    notes: BTreeMap<String, u64>,
}

impl Tally {
    fn must(&mut self, i: u64, what: &str, ok: bool) {
        self.compared += 1;
        if !ok {
            self.mismatches += 1;
            self.bad.push(format!("case {i}: {what}"));
        }
    }
    /// The same bytes or the same refusal; of a difference, only the codes.
    fn same(&mut self, i: u64, what: &str, b: &Out, r: &Out) {
        let show = |o: &Out| o.as_ref().map(|v| v.len()).map_err(|c| *c);
        let what = if b == r { String::new() } else { format!("{what}: blood {:?} / rust {:?}", show(b), show(r)) };
        self.must(i, &what, b == r);
    }
    fn count(&mut self, what: String) {
        *self.notes.entry(what).or_default() += 1;
    }
}

/// Every case once, shared among the machine's threads.
fn each(name: &str, salt: u64, cases: u64, f: impl Fn(&mut Tally, &mut Rng, u64) + Sync) {
    let seed = env("VS_SEED", 0x5653_2d4b_4550_5400);
    let first = env("VS_FIRST", 0);
    let cases = env("VS_CASES", (cases * env("VS_PERCENT", 100)).div_ceil(100));
    let next = std::sync::atomic::AtomicU64::new(first);
    let threads = std::thread::available_parallelism().map_or(1, |n| n.get());
    let mut all = Tally::default();
    std::thread::scope(|s| {
        let work: Vec<_> = (0..threads)
            .map(|_| {
                s.spawn(|| {
                    let mut t = Tally::default();
                    loop {
                        let i = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                        if i >= first + cases {
                            return t;
                        }
                        f(&mut t, &mut Rng::for_case(seed ^ salt, i), i);
                        t.ran += 1;
                    }
                })
            })
            .collect();
        for w in work {
            let t = w.join().unwrap();
            all.ran += t.ran;
            all.compared += t.compared;
            all.mismatches += t.mismatches;
            all.bad.extend(t.bad);
            for (k, n) in t.notes {
                *all.notes.entry(k).or_default() += n;
            }
        }
    });
    let notes: Vec<String> = all.notes.iter().map(|(k, n)| format!("{k}={n}")).collect();
    println!("{name}: cases={} compared={} mismatches={} seed={seed:#x} first={first}\n    {}", all.ran, all.compared, all.mismatches, notes.join(" "));
    for b in all.bad.iter().take(20) {
        println!("  MISMATCH {b}");
    }
    assert_eq!(all.ran, cases);
    assert_eq!(all.mismatches, 0);
}

fn label(o: &Out) -> String {
    o.as_ref().map_or_else(|c| format!("e{}", -c), |_| "ok".into())
}

fn device(rng: &mut Rng) -> (Vec<u8>, Vec<u8>, u64) {
    let mut sk = rng.bytes(32);
    sk[0] &= 0x7f;
    let pk = rust::public_of_secret(&sk).unwrap();
    let ctx = host::add(host::Key::Software(sk.clone().try_into().unwrap()));
    (sk, pk, ctx)
}

/// The same blob from the same random bytes; each side opens the other's.
#[test]
fn kept_round_trips() {
    each("kept_round_trips", 1, 50_000, |t, rng, i| {
        let (_, pk, ctx) = device(rng);
        // The core gives it a share's JSON; to this code it is any bytes.
        let most = if rng.one_in(8) { 2000 } else { 400 };
        let share = rng.some(most);
        let mut random = rng.bytes(32 * 4);
        // Blocks thrown away, the scalar zero, a generator that runs dry.
        match rng.upto(20) {
            0 | 1 => random[..32].fill(0xff),
            2 => random[..32].fill(0),
            3 => random.truncate(rng.upto(31) as usize),
            4 => random[..32].copy_from_slice(&ORDER),
            _ => {}
        }
        let (b, r) = (b_seal(&pk, &share, &random), r_seal(&pk, &share, &random));
        t.count(format!("seal_{}", label(&b.0)));
        t.same(i, "seal_kept", &b.0, &r.0);
        if r.0 != Err(NO_RANDOM) {
            t.must(i, "random bytes taken", b.1 == r.1);
        }
        // It is seal.rs's seal under this label and no other.
        t.same(i, "seal under the label", &rust::seal(&pk, b"vulti/ssh-root/v1", &share, &random).0, &b.0);
        if let (Ok(b), Ok(r)) = (b.0, r.0) {
            t.must(i, "blood opens rust's", b_open(ctx, &pk, &r).as_ref() == Ok(&share));
            t.must(i, "one question", host::calls(ctx) == 1);
            t.must(i, "rust opens blood's", r_open(ctx, &pk, &b).as_ref() == Ok(&share));
            t.must(i, "one question", host::calls(ctx) == 2);
        }
    });
}

/// What is not a kept share of this device: the same refusal, and the
/// device asked as often.
#[test]
fn kept_refusals() {
    each("kept_refusals", 2, 50_000, |t, rng, i| {
        let (_, mut pk, mut ctx) = device(rng);
        let share = rng.some(200);
        let mut random = rng.bytes(32);
        random[0] &= 0x7f;
        let mut sealed = rust::seal(&pk, b"vulti/ssh-root/v1", &share, &random).0.unwrap();
        let kind = rng.upto(12);
        let flip = |rng: &mut Rng, b: &mut [u8]| {
            let at = rng.upto(b.len() as u64 - 1) as usize;
            b[at] ^= 1 << rng.upto(7);
        };
        match kind {
            0 => {}
            1 => flip(rng, &mut sealed),
            2 => flip(rng, &mut sealed[..33]),
            3 => sealed.truncate(rng.upto(sealed.len() as u64) as usize),
            4 => sealed.truncate(*[0usize, 1, 32, 33, 48, 49].get(rng.upto(5) as usize).unwrap()),
            5 => sealed.extend(rng.bytes(1)),
            6 => {
                // Something else sealed to the same key.
                let aads: [&[u8]; 6] = [rust::SHARE_AAD, rust::DEVICE_PACKAGE_AAD, b"", b"vulti/ssh-root/v2", b"vulti/ssh-root/v", b"vulti/ssh-root/v1\0"];
                sealed = rust::seal(&pk, aads[rng.upto(5) as usize], &share, &random).0.unwrap();
            }
            7 => pk = device(rng).1,
            8 => ctx = device(rng).2,
            9 => ctx = host::add(host::Key::Refusing),
            10 => ctx = host::add(host::Key::Lying(rng.bytes(32).try_into().unwrap())),
            11 => sealed = rng.some(200),
            _ => pk = rng.some(66),
        }
        let b = b_open(ctx, &pk, &sealed);
        let asked = host::calls(ctx);
        let r = r_open(ctx, &pk, &sealed);
        t.count(format!("{kind:02}:{}:asked_{asked}", label(&b)));
        t.same(i, &format!("open_kept, kind {kind}"), &b, &r);
        t.must(i, "asked as often", host::calls(ctx) == 2 * asked);
    });
}
