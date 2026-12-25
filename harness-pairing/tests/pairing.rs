//! blood/pairing against vulti-core's pairing.rs: whole handshakes, wrong and
//! forged messages, sessions, offers, rosters, identities.
//!
//! Every case comes from (VPR_SEED, its number) alone, so a failure replays:
//!     VPR_SEED=<seed> VPR_FIRST=<case> VPR_CASES=1 cargo test --offline --release --test pairing <test> -- --nocapture
//! VPR_PERCENT scales every count (100: the counts of the report). Each test
//! runs its cases on VPR_JOBS threads (4): give cargo --test-threads=1.

use vpr_pairing::*;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

#[derive(Default)]
struct Run {
    seed: u64,
    compared: u64,
    refused: u64,
    mismatches: u64,
    bad: Vec<String>,
    notes: std::collections::BTreeMap<String, u64>,
}

fn said(c: i64) -> &'static str {
    match c {
        BAD_POINT => "BadPoint", MALFORMED => "Malformed", HANDSHAKE_FAILED => "HandshakeFailed", UNKNOWN_DEVICE => "UnknownDevice",
        DECRYPT => "Decrypt", DEVICE_KEY => "DeviceKey", NO_RANDOM => "NoRandom", REFUSED => "the identity's own", TRAPPED => "TRAPPED",
        BAD_ARG => "BAD_ARG", TOO_SMALL => "TOO_SMALL", _ => "OTHER",
    }
}

impl Run {
    fn count(&mut self, what: &str) {
        *self.notes.entry(what.into()).or_default() += 1;
    }
    fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 10 {
            self.bad.push(format!("case {i} (VPR_SEED={:#x} VPR_FIRST={i} VPR_CASES=1): {what}: {detail}", self.seed));
        }
    }
    /// The same bytes or the same refusal. Of a difference only lengths and
    /// codes are printed, and where it starts.
    fn same(&mut self, i: u64, what: &str, b: &Out, r: &Out) -> bool {
        self.compared += 1;
        self.count(what);
        if let Err(c) = r {
            self.refused += 1;
            self.count(&format!("{what}: refused, {}", said(*c)));
        }
        if b == r {
            return true;
        }
        let show = |o: &Out| match o {
            Ok(v) => format!("{} bytes", v.len()),
            Err(c) => format!("{} ({c})", said(*c)),
        };
        let at = match (b, r) {
            (Ok(x), Ok(y)) => format!(", first difference at {:?}", x.iter().zip(y).position(|(a, b)| a != b)),
            _ => String::new(),
        };
        self.fail(i, what, format!("blood {} (trap {}), rust {}{at}", show(b), blood::last_trap(), show(r)));
        false
    }
    /// As `same`, and the same count of random bytes taken.
    fn drawn(&mut self, i: u64, what: &str, b: &(Out, u64), r: &(Out, u64)) -> bool {
        if b.1 != r.1 {
            self.fail(i, what, format!("random bytes taken: blood {}, rust {}", b.1, r.1));
        }
        self.same(i, what, &b.0, &r.0) && b.1 == r.1
    }
    fn check(&mut self, i: u64, what: &str, ok: bool) {
        self.compared += 1;
        self.count(what);
        if !ok {
            self.fail(i, what, "not as expected".into());
        }
    }
}

fn run(name: &str, cases: u64, case: impl Fn(&mut Run, u64, &mut Rng) + Sync) {
    // The salt is the name's, so that no two tests have the same cases.
    let salt = name.bytes().fold(0xcbf2_9ce4_8422_2325u64, |h, b| (h ^ b as u64).wrapping_mul(0x100_0000_01b3));
    let seed = env("VPR_SEED", 0x5650_522d_7061_6972);
    let first = env("VPR_FIRST", 0);
    let cases = env("VPR_CASES", (cases * env("VPR_PERCENT", 100)).div_ceil(100));
    let next = std::sync::atomic::AtomicU64::new(first);
    let mut all = Run { seed, ..Run::default() };
    let parts: Vec<Run> = std::thread::scope(|s| {
        let hs: Vec<_> = (0..env("VPR_JOBS", 4))
            .map(|_| {
                std::thread::Builder::new().stack_size(16 << 20).spawn_scoped(s, || {
                    let mut run = Run { seed, ..Run::default() };
                    loop {
                        let i = next.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                        if i >= first + cases {
                            return run;
                        }
                        case(&mut run, i, &mut Rng::for_case(seed ^ salt, i));
                    }
                }).unwrap()
            })
            .collect();
        hs.into_iter().map(|h| h.join().expect("a worker panicked")).collect()
    });
    for p in parts {
        all.compared += p.compared;
        all.refused += p.refused;
        all.mismatches += p.mismatches;
        all.bad.extend(p.bad);
        p.notes.into_iter().for_each(|(k, n)| *all.notes.entry(k).or_default() += n);
    }
    println!("{name}: {cases} cases from {first} (seed {seed:#x}), {} comparisons, {} refusals among them, {} mismatches", all.compared, all.refused, all.mismatches);
    for (k, n) in &all.notes {
        println!("    {k}: {n}");
    }
    for b in all.bad.iter().take(20) {
        println!("  MISMATCH {b}");
    }
    assert!(all.mismatches == 0 && all.compared > 0, "{name}: {} mismatches", all.mismatches);
}

/// Random bytes for one step; sometimes the first draw of 48 is no scalar.
fn stream(r: &mut Rng) -> Vec<u8> {
    let mut s = Vec::new();
    while r.chance(6) {
        s.extend_from_slice(&[0xff; 48]);
    }
    s.extend(r.bytes(400));
    s
}

/// `f` with the bytes Rust drew, to the byte: Blood must need no more. And,
/// now and then, that with one fewer it fails.
fn exactly(run: &mut Run, i: u64, r: &mut Rng, random: &[u8], used: u64, f: &dyn Fn(&[u8]) -> (Out, u64)) -> (Out, u64) {
    let out = f(&random[..used as usize]);
    if used > 0 && out.0.is_ok() && r.chance(8) {
        run.check(i, "one random byte fewer: NoRandom", f(&random[..used as usize - 1]).0 == Err(NO_RANDOM));
    }
    out
}

fn msg_of<T>(r: &(Result<(Vec<u8>, T), i64>, u64)) -> (Out, u64) {
    (r.0.as_ref().map(|x| x.0.clone()).map_err(|e| *e), r.1)
}

/// Pins with `who` among them: decoys before and after.
fn pins(r: &mut Rng, who: &Who) -> Vec<Vec<u8>> {
    let mut v: Vec<Vec<u8>> = (0..r.upto(2)).map(|_| Who::new(r).pin()).collect();
    let at = r.upto(v.len() as u64) as usize;
    v.insert(at, who.pin());
    v
}

fn text_of(r: &mut Rng) -> Vec<u8> {
    let n = *r.pick(&[0usize, 0, 1, 15, 16, 17, 63, 64, 65, 100, 255, 256, 1000]);
    r.bytes(n)
}

/// Messages both ways between a Blood session and a Rust one on each end,
/// the four of them kept in step; some lost, some twice, some changed.
fn talk(run: &mut Run, i: u64, r: &mut Rng, blood: [&mut Vec<u8>; 2], rust: [&mut rust::Session; 2]) {
    let [ba, bb] = blood;
    let [ra, rb] = rust;
    for _ in 0..1 + r.upto(5) {
        let there = r.chance(2);
        let (from, to, rfrom, rto) = if there { (&mut *ba, &mut *bb, &mut *ra, &mut *rb) } else { (&mut *bb, &mut *ba, &mut *rb, &mut *ra) };
        let plain = text_of(r);
        let (b, x) = (blood::seal(from, &plain), rust::seal(rfrom, &plain));
        run.same(i, "seal", &b, &x);
        let Ok(mut c) = x else { continue };
        match r.upto(9) {
            0 => continue, // lost: the next fails to open
            1 => {
                let at = r.upto(c.len() as u64 - 1) as usize;
                c[at] ^= 1 << r.upto(7);
            }
            2 => c.truncate(r.upto(c.len() as u64) as usize),
            3 => c.push(0),
            4 => {
                // Back at who sent it.
                run.same(i, "open, reflected", &blood::open(from, &c), &rust::open(rfrom, &c));
            }
            _ => {}
        }
        for _ in 0..if r.chance(6) { 2 } else { 1 } {
            run.same(i, "open", &blood::open(to, &c), &rust::open(rto, &c));
        }
    }
}

/// 20,000 whole handshakes: the offer, the response, the finish, what each
/// session shows, the state between the steps (one case in four, against the
/// copy of pairing.rs), and messages both ways.
#[test]
fn handshakes() {
    run("handshakes", 20_000, |run, i, r| {
        let (a, b) = (Who::new(r), Who::new(r));
        let purpose = 1 + r.upto(5) as u8;
        let (pa, pb) = (pins(r, &a), pins(r, &b));
        let a_allows = allowed(if r.chance(3) { None } else { Some(&pb) });
        let b_allows = allowed(if r.chance(3) { None } else { Some(&pa) });
        let peek = i % 4 == 0;

        let s = stream(r);
        let (ri, used) = rust::new(purpose, &a, &s);
        let ri = ri.unwrap();
        let bi = exactly(run, i, r, &s, used, &|x| blood::new(purpose, &a, x));
        let offer = ri.offer().to_bytes();
        if !run.drawn(i, "Initiator::new: the offer", &(bi.0.clone().map(|v| v[..OFFER].to_vec()), bi.1), &(Ok(offer.clone()), used)) {
            return;
        }
        let bi = bi.0.unwrap();
        if used > 80 {
            run.count("  a draw that is no scalar thrown away");
        }
        let ci = peek.then(|| copy::new(purpose, &a, &s).0.unwrap());
        if let Some(c) = &ci {
            run.same(i, "the initiator's state", &Ok(bi.clone()), &Ok(c.peek()));
        }

        let s = stream(r);
        let rr = rust::respond(&offer, &b, &b_allows, &s);
        let br = exactly(run, i, r, &s, rr.1, &|x| blood::respond(&offer, &b, &b_allows, x));
        let split = |x: &(Out, u64)| (x.0.clone().map(|v| two(&v).0), x.1);
        if !run.drawn(i, "Responder::respond: the response", &split(&br), &msg_of(&rr)) {
            return;
        }
        let (response, rr) = rr.0.unwrap();
        let br = two(&br.0.unwrap()).1;
        let cr = peek.then(|| copy::respond(&offer, &b, &b_allows, &s).0.unwrap().1);
        if let Some(c) = &cr {
            run.same(i, "the responder's state", &Ok(br.clone()), &Ok(c.peek()));
        }

        let s = stream(r);
        let rf = rust::finish(ri, &a, &response, &a_allows, &s);
        let bf = exactly(run, i, r, &s, rf.1, &|x| blood::finish(&bi, &a, &response, &a_allows, x));
        if !run.drawn(i, "Initiator::finish: the message", &split(&bf), &msg_of(&rf)) {
            return;
        }
        let (finish, mut ra) = rf.0.unwrap();
        let mut ba = two(&bf.0.unwrap()).1;
        run.same(i, "the initiator's session: purpose, id, peer, code", &Ok(ba[..SESSION - 80].to_vec()), &Ok(rust::shown(&ra)));

        let rc = rust::complete(rr, &finish);
        let bc = blood::complete(&br, &finish);
        let shown = bc.clone().map(|v| v[..SESSION - 80].to_vec());
        if !run.same(i, "Responder::complete: purpose, id, peer, code", &shown, &rc.as_ref().map(rust::shown).map_err(|e| *e)) {
            return;
        }
        let (mut rb, mut bb) = (rc.unwrap(), bc.unwrap());
        run.check(i, "both ends show the same code and each other's pin", ra.code == rb.code && rust::pin_bytes(&rust::Pin::of(&ra)) == b.pin() && rust::pin_bytes(&rust::Pin::of(&rb)) == a.pin());
        talk(run, i, r, [&mut ba, &mut bb], [&mut ra, &mut rb]);
    });
}

fn flip(r: &mut Rng, m: &mut [u8], from: usize, to: usize) {
    let at = from + r.upto((to - from) as u64 - 1) as usize;
    if r.chance(2) {
        m[at] ^= 1 << r.upto(7);
    } else {
        m[at] = r.u64() as u8;
    }
}

/// A 33- or 49-byte point that may be none: another good one, a changed x,
/// every first byte.
fn point(r: &mut Rng, m: &mut [u8]) {
    match r.upto(5) {
        0 => {
            let k = forge::scalar(r);
            let p = if m.len() == 49 { forge::public(&k) } else { Who::new(r).public().to_vec() };
            m.copy_from_slice(&p);
        }
        1 => m[0] ^= 1,
        2 => m[0] = r.upto(7) as u8,
        3 => m[1..].fill(0xff),
        4 => m.fill(0),
        _ => flip(r, m, 1, m.len()),
    }
}

/// The signed end of a message from `at` on (ML-DSA key, tag, ML-DSA
/// signature, DER), one part changed.
fn signed_end(r: &mut Rng, m: &mut Vec<u8>, at: usize) {
    let (tag, sig, der) = (at + PQ, at + PQ + 32, at + PQ + 32 + PQ_SIG);
    if m.len() <= der + 8 || p256::ecdsa::Signature::from_der(&m[der..]).is_err() {
        // Changed before: only a byte of what is left.
        let n = m.len();
        return flip(r, m, at, n);
    }
    match r.upto(8) {
        0 => flip(r, m, at, tag),
        1 => flip(r, m, tag, sig),
        2..=3 => flip(r, m, sig, der),
        4 => {
            let n = m.len();
            flip(r, m, der, n)
        }
        5 => {
            // The other signature that verifies: taken, as from a device
            // that gives a high s.
            let t = forge::twin(&m[der..]);
            m.truncate(der);
            m.extend(t);
        }
        6 => m.push(r.u64() as u8),
        7 => m.truncate(der + r.upto((m.len() - der) as u64) as usize),
        _ => {
            let n = r.upto(80) as usize;
            m.truncate(der);
            m.extend(r.bytes(n));
        }
    }
}

/// Pins that may not have `who`, or not right.
fn odd_pins(r: &mut Rng, who: &Who) -> Vec<u8> {
    let mut v = pins(r, who);
    let at = v.iter().position(|p| *p == who.pin()).unwrap();
    match r.upto(6) {
        0 => return allowed(None),
        1 => return allowed(Some(&[])),
        2 => {
            v.remove(at);
        }
        3 => flip(r, &mut v[at], 33, PIN),
        4 => {
            // The same P-256 key twice: the first counts.
            let mut other = who.pin();
            other[33..].copy_from_slice(&Who::new(r).pin()[33..]);
            v.insert(if r.chance(2) { at } else { at + 1 }, other);
        }
        _ => {}
    }
    allowed(Some(&v))
}

/// 60,000 handshakes with something wrong in the first, second or third
/// message, in who is allowed or in the device's own keys: the same answer,
/// after the same count of random bytes.
#[test]
fn wrong() {
    run("wrong", 60_000, |run, i, r| {
        let (mut a, mut b) = (Who::new(r), Who::new(r));
        let step = r.upto(9);
        if r.chance(8) {
            // A device that shows another's P-256 key.
            let other = Who::new(r).public();
            if r.chance(2) { a.claim = Some(other) } else { b.claim = Some(other) }
        }
        let purpose = 1 + r.upto(5) as u8;
        let mut s = stream(r);
        if step == 0 {
            // Making the offer: a device that fails, a scalar of zero.
            a.fail = r.upto(3) as u8;
            if r.chance(4) { s[..48].fill(0) }
            let (ri, used) = rust::new(purpose, &a, &s);
            let bi = blood::new(purpose, &a, &s);
            run.drawn(i, "new", &(bi.0.map(|v| v[..OFFER].to_vec()), bi.1), &(ri.map(|x| x.offer().to_bytes()), used));
            return;
        }
        let ri = rust::new(purpose, &a, &s).0.unwrap();
        let bi = blood::new(purpose, &a, &s).0.unwrap();
        let mut offer = ri.offer().to_bytes();
        let split = |x: &(Out, u64)| (x.0.clone().map(|v| two(&v).0), x.1);
        let mut b_allows = allowed(None);
        s = stream(r);
        if step <= 3 {
            // The offer or the answer to it. (What is changed here and still
            // answered fails at the finish.)
            match r.upto(9) {
                0 => flip(r, &mut offer, 0, 2),
                1 => flip(r, &mut offer, 2, 18),
                2 => point(r, &mut offer[18..51]),
                3 => point(r, &mut offer[51..100]),
                4 => flip(r, &mut offer, 100, 116),
                5 => offer.truncate(r.upto(116) as usize),
                6 => b.fail = r.upto(3) as u8,
                7 => s[..48].fill(0),
                _ => b_allows = odd_pins(r, &a),
            }
        }
        let rr = rust::respond(&offer, &b, &b_allows, &s);
        let br = blood::respond(&offer, &b, &b_allows, &s);
        if !run.drawn(i, "respond", &split(&br), &msg_of(&rr)) || rr.0.is_err() {
            return;
        }
        let (mut response, rr) = rr.0.unwrap();
        let br = two(&br.0.unwrap()).1;
        let mut a_allows = allowed(None);
        s = stream(r);
        if (4..=6).contains(&step) {
            match r.upto(9) {
                0 => point(r, &mut response[..33]),
                1 => point(r, &mut response[33..82]),
                2 => flip(r, &mut response, 82, RESPONSE_FIXED),
                3..=5 => signed_end(r, &mut response, RESPONSE_FIXED),
                6 => {
                    let n = *r.pick(&[0, 1, 33, 82, RESPONSE_FIXED - 1, RESPONSE_FIXED, RESPONSE_FIXED + 1, RESPONSE_FIXED + PQ + 32 + PQ_SIG, RESPONSE_FIXED + PQ + 32 + PQ_SIG + 1]);
                    response.truncate(n);
                }
                7 => a.fail = r.upto(3) as u8,
                8 => {
                    // One recorded from another session.
                    let k = forge::scalar(r);
                    let other = forge::offer(purpose, &a, &k, r);
                    response = rust::respond(&other, &b, &allowed(None), &r.bytes(400)).0.unwrap().0;
                }
                _ => a_allows = odd_pins(r, &b),
            }
        }
        let rf = rust::finish(ri, &a, &response, &a_allows, &s);
        let bf = blood::finish(&bi, &a, &response, &a_allows, &s);
        if !run.drawn(i, "finish", &split(&bf), &msg_of(&rf)) || rf.0.is_err() {
            return;
        }
        let mut finish = rf.0.unwrap().0;
        match r.upto(7) {
            0 => flip(r, &mut finish, 0, CT),
            1..=4 => signed_end(r, &mut finish, CT),
            5 => {
                let n = *r.pick(&[0, 1, CT - 1, CT, CT + 1, CT + PQ + 32 + PQ_SIG, CT + PQ + 32 + PQ_SIG + 1]);
                finish.truncate(n);
            }
            _ => {}
        }
        let rc = rust::complete(rr, &finish).map(|s| rust::shown(&s));
        run.same(i, "complete", &blood::complete(&br, &finish).map(|v| v[..SESSION - 80].to_vec()), &rc);
    });
}

/// 40,000 messages with two or more things wrong at once: which refusal
/// comes first is the order of the checks, and that is compared. (`wrong`
/// alone did not notice a pin looked for after the tag.)
#[test]
fn order() {
    run("order", 40_000, |run, i, r| {
        let (mut a, mut b) = (Who::new(r), Who::new(r));
        let split = |x: &(Out, u64)| (x.0.clone().map(|v| two(&v).0), x.1);
        let k = forge::scalar(r);
        let mut offer = forge::offer(1, &a, &k, r);
        let s = stream(r);
        match r.upto(2) {
            0 => {
                // respond: the offer, the pins, the device.
                if r.chance(2) { point(r, &mut offer[18..51]) }
                if r.chance(2) { point(r, &mut offer[51..100]) }
                if r.chance(4) { offer[1] = r.upto(8) as u8 }
                if r.chance(4) { offer[0] = r.upto(4) as u8 }
                b.fail = r.upto(3) as u8;
                let allows = odd_pins(r, &a);
                let mut s = s;
                if r.chance(3) { s[..48].fill(0) }
                run.drawn(i, "respond", &split(&blood::respond(&offer, &b, &allows, &s)), &msg_of(&rust::respond(&offer, &b, &allows, &s)));
            }
            1 => {
                // finish: the response's points, KEM key and signed end, the
                // pins, the device.
                let s1 = stream(r);
                let ri = rust::new(1, &a, &s1).0.unwrap();
                let bi = blood::new(1, &a, &s1).0.unwrap();
                let ek = bad_ek(r);
                let mut m = forge::response(&ri.offer().to_bytes(), &b, r.chance(2).then_some(&ek[..]), None, r);
                if r.chance(5) { point(r, &mut m[..33]) }
                if r.chance(5) { point(r, &mut m[33..82]) }
                if r.chance(2) { signed_end(r, &mut m, RESPONSE_FIXED) }
                if r.chance(4) { signed_end(r, &mut m, RESPONSE_FIXED) }
                a.fail = r.upto(3) as u8;
                let allows = if r.chance(2) { allowed(None) } else { odd_pins(r, &b) };
                run.drawn(i, "finish", &split(&blood::finish(&bi, &a, &m, &allows, &s)), &msg_of(&rust::finish(ri, &a, &m, &allows, &s)));
            }
            _ => {
                // complete: the pin's ML-DSA key, the ciphertext, the end.
                let mut p = a.pin();
                if r.chance(2) { flip(r, &mut p, 33, PIN) }
                let allows = if r.chance(4) { allowed(None) } else { allowed(Some(&[p])) };
                let rr = rust::respond(&offer, &b, &allows, &s).0.unwrap();
                let br = two(&blood::respond(&offer, &b, &allows, &s).0.unwrap()).1;
                let mut m = forge::finish(&offer, &k, &a, &rr.0, None, r);
                if r.chance(3) { flip(r, &mut m, 0, CT) }
                if r.chance(2) { signed_end(r, &mut m, CT) }
                if r.chance(3) { signed_end(r, &mut m, CT) }
                run.same(i, "complete", &blood::complete(&br, &m).map(|v| v[..SESSION - 80].to_vec()), &rust::complete(rr.1, &m).map(|s| rust::shown(&s)));
            }
        }
    });
}

/// A KEM key with one of its numbers not below q.
fn bad_ek(r: &mut Rng) -> Vec<u8> {
    let mut ek = libcrux_ml_kem::mlkem768::generate_key_pair(r.bytes(64).try_into().unwrap()).pk().to_vec();
    let at = 3 * r.upto(383) as usize;
    let v = *r.pick(&[3329u64, 3330, 4095, 3328]);
    if r.chance(2) {
        ek[at] = v as u8;
        ek[at + 1] = (ek[at + 1] & 0xf0) | (v >> 8) as u8;
    } else {
        ek[at + 1] = (ek[at + 1] & 0x0f) | ((v as u8 & 15) << 4);
        ek[at + 2] = (v >> 4) as u8;
    }
    ek
}

/// 20,000 messages no honest device makes, right in all but one thing, so
/// that the later checks are reached: a KEM key that is none under a good
/// tag and good signatures; another ML-DSA key shown; another's P-256 key
/// shown; the honest one too.
#[test]
fn forged() {
    run("forged", 20_000, |run, i, r| {
        let (a, mut b) = (Who::new(r), Who::new(r));
        let split = |x: &(Out, u64)| (x.0.clone().map(|v| two(&v).0), x.1);
        let other = Who::new(r);
        let kind = r.upto(3);
        let what = ["honest", "a KEM key that may be none", "another's ML-DSA key shown", "another's P-256 key shown"][kind as usize];
        if r.chance(2) {
            if kind == 3 { b.claim = Some(other.public()) }
            let s = stream(r);
            let ri = rust::new(1, &a, &s).0.unwrap();
            let bi = blood::new(1, &a, &s).0.unwrap();
            let ek = bad_ek(r);
            let pq = other.pq().public().0;
            let response = forge::response(&ri.offer().to_bytes(), &b, (kind == 1).then_some(&ek[..]), (kind == 2).then_some(&pq[..]), r);
            // Pinned as it shows itself, or as the P-256 key's owner is.
            let a_allows = match r.upto(2) {
                0 => allowed(None),
                1 => allowed(Some(&[[&b.shown()[..], &response[RESPONSE_FIXED..RESPONSE_FIXED + PQ]].concat()])),
                _ => allowed(Some(&[other.pin(), b.pin()])),
            };
            let s = stream(r);
            let rf = rust::finish(ri, &a, &response, &a_allows, &s);
            let bf = blood::finish(&bi, &a, &response, &a_allows, &s);
            run.drawn(i, &format!("response: {what}"), &split(&bf), &msg_of(&rf));
            return;
        }
        let mut a = a;
        if kind == 3 { a.claim = Some(other.public()) }
        let k = forge::scalar(r);
        let offer = forge::offer(1 + r.upto(5) as u8, &a, &k, r);
        let b_allows = if r.chance(2) { allowed(None) } else { allowed(Some(&[a.pin()])) };
        let s = stream(r);
        let rr = rust::respond(&offer, &b, &b_allows, &s);
        let br = blood::respond(&offer, &b, &b_allows, &s);
        if !run.drawn(i, "respond", &split(&br), &msg_of(&rr)) {
            return;
        }
        let (response, rr) = rr.0.unwrap();
        let pq = other.pq().public().0;
        let what = if kind == 1 { "honest" } else { what };
        let finish = forge::finish(&offer, &k, &a, &response, (kind == 2).then_some(&pq[..]), r);
        let rc = rust::complete(rr, &finish).map(|s| rust::shown(&s));
        run.same(i, &format!("finish: {what}"), &blood::complete(&two(&br.0.unwrap()).1, &finish).map(|v| v[..SESSION - 80].to_vec()), &rc);
    });
}

/// 20,000 sessions at every count of messages, the last ones above all
/// (against the copy of pairing.rs, whose counters can be set).
#[test]
fn counters() {
    // One session, its counters set for each case.
    let mut r = Rng::new(5);
    let (a, b) = (Who::new(&mut r), Who::new(&mut r));
    let (s1, s2, s3) = (r.bytes(400), r.bytes(400), r.bytes(400));
    let none = allowed(None);
    let bi = blood::new(5, &a, &s1).0.unwrap();
    let (response, br) = two(&blood::respond(&bi[..OFFER], &b, &none, &s2).0.unwrap());
    let (finish, ba) = two(&blood::finish(&bi, &a, &response, &none, &s3).0.unwrap());
    let bb = blood::complete(&br, &finish).unwrap();
    run("counters", 20_000, |run, i, r| {
        let mut c = copy::new(5, &a, &s1).0.map(|x| copy::finish(x, &a, &response, &none, &s3).0.unwrap().1).unwrap();
        let mut d = copy::complete(copy::respond(&bi[..OFFER], &b, &none, &s2).0.unwrap().1, &finish).unwrap();
        let (mut x, mut y) = (ba.clone(), bb.clone());
        for _ in 0..20 {
            let n = match r.upto(3) {
                0 => u64::MAX - r.upto(2),
                1 => r.upto(300),
                2 => (1u64 << r.upto(63)).wrapping_add(r.upto(2)).wrapping_sub(1),
                _ => r.u64(),
            };
            let m = if r.chance(8) { n.wrapping_add(1) } else { n };
            for (s, c, send, recv) in [(&mut x, &mut c, n, 7), (&mut y, &mut d, 9, m)] {
                s[2040..2048].copy_from_slice(&send.to_be_bytes());
                s[2080..2088].copy_from_slice(&recv.to_be_bytes());
                c.set_counters(send, recv);
            }
            let plain = text_of(r);
            let (p, q) = (blood::seal(&mut x, &plain), copy::seal(&mut c, &plain));
            run.same(i, "seal", &p, &q);
            // At the last count nothing is sent: what a sender of old would
            // have, sealed by hand below, is refused too.
            let sent = q.unwrap_or_else(|_| {
                use chacha20poly1305::aead::{Aead, KeyInit, Payload};
                let mut nonce = [0u8; 12];
                nonce[4..].copy_from_slice(&u64::MAX.to_be_bytes());
                chacha20poly1305::ChaCha20Poly1305::new_from_slice(&x[2008..2040]).unwrap().encrypt(&nonce.into(), Payload { msg: &plain, aad: &x[1..17] }).unwrap()
            });
            run.same(i, "open", &blood::open(&mut y, &sent), &copy::open(&mut d, &sent));
            let at = |s: &[u8], k: usize| u64::from_be_bytes(s[k..k + 8].try_into().unwrap());
            run.check(i, "the counters after", (at(&x, 2040), at(&x, 2080)) == c.counters() && (at(&y, 2040), at(&y, 2080)) == d.counters());
        }
    });
}

const SPACES: &[&str] = &[" ", "\t", "\n", "\r", "\u{b}", "\u{c}", "\u{85}", "\u{a0}", "\u{1680}", "\u{2003}", "\u{200a}", "\u{200b}", "\u{2028}", "\u{202f}", "\u{205f}", "\u{3000}", "\u{feff}", "\u{1c}", "\u{1f}"];

/// 200,000 offers as bytes and as QR texts, good and damaged: read, written,
/// shown; with and without the link.
#[test]
fn offers() {
    run("offers", 200_000, |run, i, r| {
        // Two good points a case would be most of the time: from a few.
        let mut o = {
            let mut few = Rng::new(r.upto(63));
            let (w, k) = (Who::new(&mut few), forge::scalar(&mut few));
            forge::offer(1 + r.upto(5) as u8, &w, &k, &mut few)
        };
        r.fill(&mut o[2..18]);
        r.fill(&mut o[100..116]);
        if r.chance(2) {
            match r.upto(6) {
                0 => o[0] = r.upto(5) as u8,
                1 => o[1] = r.upto(8) as u8,
                2 => point(r, &mut o[18..51]),
                3 => point(r, &mut o[51..100]),
                4 => o.truncate(r.upto(116) as usize),
                5 => o.push(0),
                _ => flip(r, &mut o, 0, 116),
            }
        }
        for (op, what) in [(1, "from_bytes, to_bytes"), (3, "to_qr"), (4, "Debug")] {
            run.same(i, what, &blood::offer(op, &o), &rust::offer(op, &o));
        }
        let mut t = format!("VULTI1:{}", if r.chance(3) { hex::encode(&o) } else { hex::encode_upper(&o) });
        if r.chance(3) {
            let mut c: Vec<char> = t.chars().collect();
            let at = r.upto(c.len() as u64 - 1) as usize;
            match r.upto(4) {
                0 => c[at] = *r.pick(&['0', 'G', 'g', '/', ':', '@', '`', ' ', '\u{e9}', 'f', 'F', '\0', '\u{ff21}']),
                1 => {
                    c.remove(at);
                }
                2 => c.insert(at, *r.pick(&['0', 'A', ' ', ':'])),
                3 => c.truncate(at),
                _ => {
                    let k = r.upto(6) as usize;
                    c[k] = c[k].to_ascii_lowercase();
                }
            }
            t = c.into_iter().collect();
        }
        if r.chance(8) {
            t = (*r.pick(&["", "VULTI1:", "VULTIK1:00", "WIFI:S:x;;", "vulti1:00", "https://vulti.org/c#", "https://vulti.org/c", "\u{e9}"])).to_owned();
        }
        let linked = rust::offer(5, t.as_bytes());
        run.same(i, "qr_link", &blood::offer(5, t.as_bytes()), &linked);
        if r.chance(2) {
            let head = *r.pick(&["https://vulti.org/c#", "http://vulti.org/c#", "HTTPS://VULTI.ORG/C#", "Http://Vulti.Org/c#", "https://vulti.org/C#", "https://example.com/c#", "https://vulti.org/c", "https://vulti.org/c##", "ftp://vulti.org/c#", "https://vult\u{131}.org/c#"]);
            t = format!("{head}{t}");
        }
        for _ in 0..r.upto(2) {
            t = if r.chance(2) { format!("{}{t}", r.pick(SPACES)) } else { format!("{t}{}", r.pick(SPACES)) };
        }
        run.same(i, "unlink_qr", &blood::offer(6, t.as_bytes()), &rust::offer(6, t.as_bytes()));
        run.same(i, "from_qr", &blood::offer(2, t.as_bytes()), &rust::offer(2, t.as_bytes()));
    });
}

/// 20,000 rosters of 0 to 8 devices, ids and keys given twice among them.
#[test]
fn rosters() {
    let mut few = Rng::new(3);
    let pins: Vec<Vec<u8>> = (0..12).map(|_| Who::new(&mut few).pin()).collect();
    let vaults: Vec<Vec<u8>> = (0..12).map(|_| forge::public(&forge::scalar(&mut few))).collect();
    run("rosters", 20_000, |run, i, r| {
        let roster: Vec<u8> = (0..r.upto(8)).flat_map(|_| {
            let id = if r.chance(4) { r.u64() as u8 } else { r.upto(6) as u8 };
            let mut p = r.pick(&pins).clone();
            if r.chance(4) { p[33..].copy_from_slice(&r.pick(&pins)[33..]) }
            [vec![id], p].concat()
        }).collect();
        let key = &r.pick(&pins)[..33];
        run.same(i, "id_of", &blood::roster(1, &roster, key), &rust::roster(1, &roster, key));
        let me = [r.upto(7) as u8];
        run.same(i, "peers_of", &blood::roster(2, &roster, &me), &rust::roster(2, &roster, &me));
        let vault = r.pick(&vaults);
        run.same(i, "fingerprint", &blood::roster(3, &roster, vault), &rust::roster(3, &roster, vault));
    });
}

/// 10,000 software identities: made from the same random bytes, they show
/// the same keys and sign the same; and any device's pin.
#[test]
fn identities() {
    run("identities", 10_000, |run, i, r| {
        const N: [u8; 32] = [
            0xff, 0xff, 0xff, 0xff, 0, 0, 0, 0, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xbc, 0xe6, 0xfa, 0xad, 0xa7, 0x17, 0x9e, 0x84, 0xf3,
            0xb9, 0xca, 0xc2, 0xfc, 0x63, 0x25, 0x51,
        ];
        let mut s = Vec::new();
        while r.chance(3) {
            s.extend_from_slice(&r.pick(&[[0u8; 32], N, [0xff; 32]])[..]);
        }
        s.extend(r.bytes(96));
        let (soft, used) = rust::generate(&s);
        let made = exactly(run, i, r, &s, used, &|x| blood::generate(x));
        run.check(i, "generate: as many random bytes", made.1 == used);
        if made.1 != used {
            return; // Keys the Rust would not have taken.
        }
        let Ok(k) = made.0 else { return run.fail(i, "generate", "blood refused".into()) };
        let mut who = Who { ec: k[..32].try_into().unwrap(), seed: k[32..].try_into().unwrap(), fail: 0, claim: None };
        let msg = text_of(r);
        run.same(i, "its pin", &blood::identity(1, &who, &[]), &rust::identity(1, &soft, &[]));
        run.same(i, "its ECDSA signature", &blood::identity(2, &who, &msg), &rust::identity(2, &soft, &msg));
        who.fail = r.upto(3) as u8;
        if r.chance(2) { who.claim = Some(Who::new(r).public()) }
        run.same(i, "a device's pin", &blood::identity(1, &who, &[]), &rust::identity(1, &who, &[]));
    });
}

/// Purposes as serde reads and writes them.
#[test]
fn purposes() {
    run("purposes", 20_000, |run, i, r| {
        let name = *r.pick(&["Pair", "Unlock", "Reshare", "Share", "Sync", "Cosign", "pair", "Pairs", "", "Cosig"]);
        let mut j = match r.upto(5) {
            0 => format!("{{\"{name}\":null}}"),
            1 => (*r.pick(&["1", "null", "[]", "{}", "[\"Pair\"]", "{\"Pair\":1}", "{\"Pair\":null,\"Pair\":null}", "\"\\u0050air\"", "{\"\\u0050air\":null}", "0", "{\"Pair\":[]}", "\"P\\ud800\""])).to_owned(),
            _ => format!("\"{name}\""),
        }.into_bytes();
        match r.upto(5) {
            0 if !j.is_empty() => {
                let n = j.len();
                flip(r, &mut j, 0, n)
            }
            1 => {
                let at = r.upto(j.len() as u64) as usize;
                j.insert(at, *r.pick(b" \n\"\\{}:,\xff"))
            }
            _ => {}
        }
        run.same(i, "purpose", &blood::purpose(&j), &rust::purpose(&j));
    });
}
