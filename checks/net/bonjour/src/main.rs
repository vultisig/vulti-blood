//! vn-bonjour SEED ROUNDS [bench]: random messages, read and written by both,
//! then the same messages damaged.
use simple_dns::{Packet, SimpleDnsError};
use vn_bonjour::*;

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let (seed, rounds): (u64, usize) = (a[1].parse().unwrap(), a[2].parse().unwrap());
    if a.get(3).is_some() {
        return bench(seed);
    }
    let mut r = Rng(seed);
    let (mut read_same, mut written_same, mut damaged_same, mut both_refuse) = (0u64, 0u64, 0u64, 0u64);
    let (mut looser, mut wrong) = ([0u64; 4], 0u64);
    let mut say = |what: &str, d: &[u8], why: &str| {
        wrong += 1;
        if wrong <= 5 {
            println!("MISMATCH {what}: {why}\n  {:02x?}", &d[..d.len().min(400)]);
        }
    };
    for round in 0..rounds {
        let mut hard: Vec<Vec<u8>> = (0..4).map(|_| edge(&mut r)).collect();
        let p = if round % 100 == 99 { long(&mut r) } else { message(&mut r) };
        let packed = p.build_bytes_vec_compressed().unwrap();
        let plain = p.build_bytes_vec().unwrap();
        for d in [&packed, &plain] {
            match dump(d) {
                None => say("read", d, "refused"),
                Some(x) => match same(d, &x, &Packet::parse(d).unwrap()) {
                    Ok(()) => read_same += 1,
                    Err(e) => say("read", d, &e),
                },
            }
            // Whichever form it came in, it is written as the reference writes it.
            match recode(d) {
                Some(x) if x == packed => written_same += 1,
                x => say("written", d, &format!("{x:02x?}")),
            }
        }
        for _ in 0..8 {
            let mut d = if r.below(2) == 0 { packed.clone() } else { plain.clone() };
            for _ in 0..1 + r.below(3) {
                let at = r.below(d.len());
                match r.below(6) {
                    0 => d[at] = r.next() as u8,
                    1 => d[at] ^= 1 << r.below(8),
                    2 => d.truncate(at.max(1)),
                    3 => d[at] = 0xC0,
                    4 => d.insert(at, r.next() as u8),
                    _ => { d.remove(at); if d.is_empty() { d.push(0) } }
                }
            }
            hard.push(d);
        }
        for d in hard {
            match (dump(&d), Packet::parse(&d)) {
                (Some(x), Ok(p)) => match same(&d, &x, &p) {
                    Ok(()) => damaged_same += 1,
                    Err(e) => say("damaged", &d, &e),
                },
                (None, Err(_)) => both_refuse += 1,
                (None, Ok(_)) => say("damaged", &d, "only the Blood refused"),
                // The Blood is looser on purpose in three things: the
                // reserved header bit (RFC 6762 18.10 says to ignore it),
                // classes and question types the reference has no name for,
                // and the inside of record types it does not use.
                (Some(_), Err(SimpleDnsError::InvalidHeaderData)) => looser[0] += 1,
                (Some(_), Err(SimpleDnsError::InvalidClass(_))) => looser[1] += 1,
                (Some(_), Err(SimpleDnsError::InvalidQType(_))) => looser[2] += 1,
                (Some(x), Err(e)) => {
                    if has_other_type(&x) { looser[3] += 1 } else { say("damaged", &d, &format!("only the reference refused: {e:?}")) }
                }
            }
        }
    }
    println!("seed {seed}: read {read_same} same, written {written_same} same; damaged and edges: {damaged_same} same, {both_refuse} refused by both, \
              looser on purpose: reserved bit {}, class {}, question type {}, a type not used {}; MISMATCHES {wrong}", looser[0], looser[1], looser[2], looser[3]);
    std::process::exit((wrong > 0) as i32);
}

/// Whether a dump holds a record of a type the reference reads and the Blood
/// keeps as bytes.
fn has_other_type(d: &[u8]) -> bool {
    raw_types(d).iter().any(|t| ![1, 12, 16, 28, 33, 47].contains(t) && *t < 65000)
}

fn bench(seed: u64) {
    let mut r = Rng(seed);
    let all: Vec<Vec<u8>> = (0..2000).map(|_| message(&mut r).build_bytes_vec_compressed().unwrap()).collect();
    let time = |f: &mut dyn FnMut(&[u8]) -> usize| {
        (0..15).map(|_| {
            let t = std::time::Instant::now();
            let mut n = 0;
            for d in &all { n += f(d); }
            std::hint::black_box(n);
            t.elapsed().as_nanos() as f64 / all.len() as f64
        }).fold(f64::MAX, f64::min)
    };
    let b = time(&mut |d| read(d) as usize);
    let s = time(&mut |d| Packet::parse(d).map_or(0, |p| p.answers.len()));
    println!("read: Blood {b:.0} ns, reference (borrows its input) {s:.0} ns, ratio {:.2}", b / s);
    // Owned names and data, as the Blood gives them.
    let o = time(&mut |d| Packet::parse(d).map_or(0, |p| {
        p.answers.into_iter().chain(p.name_servers).chain(p.additional_records).map(|x| x.into_owned()).collect::<Vec<_>>().len()
    }));
    println!("read into owned records: Blood {b:.0} ns, reference {o:.0} ns, ratio {:.2}", b / o);
    let mut out = vec![0u8; 1 << 20];
    let b = time(&mut |d| recode_into(d, &mut out));
    let s = time(&mut |d| Packet::parse(d).unwrap().build_bytes_vec_compressed().unwrap().len());
    println!("read and write: Blood {b:.0} ns, reference {s:.0} ns, ratio {:.2}", b / s);
}
