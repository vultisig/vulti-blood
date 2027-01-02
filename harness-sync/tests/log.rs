//! The log and what is sent of it: JSON, packed bytes, sketches, `split`,
//! `apply`, `merge_from`, and `mend` (by way of `resolve`, which mends first
//! and then finds no such record).
use std::collections::BTreeMap;
use vulti_core::sync::*;
use vy_sync::logs::{self, Parts, Pool};
use vy_sync::run::{run, Tally};
use vy_sync::*;

struct State {
    v: Vault,
    vj: Vec<u8>,
    pool: Pool,
}

fn state(r: &mut Rng) -> State {
    let setup = Setup::new(r);
    let v = Vault::create(setup.group(), &setup.k, r);
    let other = Vault::create(setup.group(), &setup.k, r);
    let pool = Pool::new(&v, &other, r);
    State { vj: v.json(), v, pool }
}

fn said(t: &mut Tally, what: &str, a: &Answer) {
    t.count(&format!("{what}_{}", if a.code < 0 { format!("e{}", -a.code) } else { a.code.to_string() }));
}

fn both(t: &mut Tally, what: &str, call: Call, rust: Answer) {
    t.same(what, &blood::call(call), &rust);
    said(t, what, &rust);
}

/// JSON of each kind read and written, some of it damaged.
#[test]
fn json_read_and_written() {
    run("json_read_and_written", 1, 60_000, state, |st, r, t| {
        let p = logs::parts(r, &st.pool, 20);
        let small = Parts { batches: if r.one_in(4) { p.batches.clone() } else { Default::default() }, ..p };
        let (mut l, mut s, mut d) = (small.log_json(), logs::to_json(&small.log().summary()), logs::to_json(&small.delta(r)));
        for x in [&mut l, &mut s, &mut d] {
            match r.below(4) {
                0 => *x = gen::damage(r, x),
                1 => *x = gen::reshape(r, x),
                _ => {}
            }
        }
        both(t, "log", Call { op: 1, log: &l, ..Default::default() }, some(serde_json::from_slice::<VaultLog>(&l).ok().map(|x| log_json(&x))));
        both(t, "summary", Call { op: 2, a: &s, ..Default::default() }, some(serde_json::from_slice::<Summary>(&s).ok().map(|x| logs::to_json(&x))));
        both(t, "delta", Call { op: 3, a: &d, ..Default::default() }, some(serde_json::from_slice::<Delta>(&d).ok().map(|x| logs::to_json(&x))));
    });
}

/// A record's text of every length, and in most of them one thing that is no lowercase hex of whole bytes: kept and written as it was.
#[test]
fn hex_and_what_is_none() {
    run("hex_and_what_is_none", 20, 200_000, state, |_, r, t| {
        let mut all = BTreeMap::new();
        for i in 0..1 + r.below(8) {
            let n = if r.one_in(3) { 2 * r.below(40) } else { r.below(300) } as usize;
            let mut text: Vec<String> = (0..n).map(|_| r.pick(&b"0123456789abcdef"[..]).to_owned() as char).map(String::from).collect();
            if n > 0 && !r.one_in(4) {
                let at = if r.one_in(3) { n - 1 - r.below(n.min(33) as u64) as usize } else { r.below(n as u64) as usize };
                text[at] = match r.below(6) {
                    0 => ((b'A' + r.below(26) as u8) as char).into(),
                    1 => r.pick(&["/", ":", "`", "g", "@", "G", "\u{7f}", "\u{80}", "é", "ｆ"]).to_string(),
                    2 => "\\u0061".into(),
                    3 => "\\u0041".into(),
                    4 => format!("\\u{:04x}", r.below(256)),
                    _ => ((b' ' + r.below(95) as u8) as char).to_string().replace(['"', '\\'], "~"),
                };
                t.count("with one that is none");
            } else if n % 2 == 1 {
                t.count("of half a byte");
            } else {
                t.count("whole");
            }
            all.insert(format!("{i:064x}"), text.concat());
        }
        let mut list: Vec<String> = all.iter().map(|(k, v)| format!("\"{k}\":\"{v}\"")).collect();
        if r.one_in(20) {
            let no_text = r.pick(&["12345678", "1200", "true", "null", "[]", "{}", "[\"ab\"]", "1.5"]).to_string();
            list.push(format!("\"{}\":{no_text}", "f".repeat(64)));
            t.count("a value that is no text");
        }
        let l = format!("{{\"records\":{{{}}},\"retired\":{{}}}}", list.join(",")).into_bytes();
        both(t, "log", Call { op: 1, log: &l, ..Default::default() }, some(serde_json::from_slice::<VaultLog>(&l).ok().map(|x| log_json(&x))));
    });
}

/// Summaries and deltas packed, and packed bytes read, good and damaged.
#[test]
fn packed() {
    run("packed", 2, 60_000, state, |st, r, t| {
        let wrong = *r.pick(&[0, 0, 5]);
        let p = logs::parts(r, &st.pool, wrong);
        let (s, d) = (p.log().summary(), p.delta(r));
        both(t, "summary_pack", Call { op: 13, a: &logs::to_json(&s), ..Default::default() }, some(s.pack()));
        both(t, "delta_pack", Call { op: 15, a: &logs::to_json(&d), ..Default::default() }, some(d.pack()));
        let hurt = |r: &mut Rng, b: Option<Vec<u8>>| {
            let mut b = b.unwrap_or_else(|| r.bytes(40));
            if r.one_in(2) {
                for _ in 0..1 + r.below(2) {
                    let at = r.below(b.len() as u64) as usize;
                    // Mostly in the counts, which are near the front.
                    let at = if r.one_in(2) { at.min(r.below(12) as usize) } else { at };
                    match r.below(4) {
                        0 => b.truncate(at),
                        1 => b.push(r.next() as u8),
                        2 => b[at] = b[at].wrapping_add(1),
                        _ => b[at] ^= 1 << r.below(8),
                    }
                    if b.is_empty() {
                        break;
                    }
                }
            }
            b
        };
        let (a, b) = (hurt(r, s.pack()), hurt(r, d.pack()));
        both(t, "summary_unpack", Call { op: 14, a: &a, ..Default::default() }, res(Summary::unpack(&a).map(|x| logs::to_json(&x))));
        both(t, "delta_unpack", Call { op: 16, a: &b, ..Default::default() }, res(Delta::unpack(&b).map(|x| logs::to_json(&x))));
    });
}

/// Lists that no device sends: ids out of order, one of them twice with
/// another value. A set keeps one, a map the last.
#[test]
fn twice_and_out_of_order() {
    run("twice_and_out_of_order", 7, 40_000, |r| (0..6).map(|_| hex::encode(r.bytes(32))).collect::<Vec<_>>(), |ids, r, t| {
        let list = |r: &mut Rng| -> Vec<(String, String)> { (0..r.below(9)).map(|_| (r.pick(ids).clone(), r.pick(ids).clone())).collect() };
        let (a, b) = (list(r), list(r));
        let packed = |all: &[(String, String)], both: bool| {
            let mut out = (all.len() as u32).to_be_bytes().to_vec();
            for (id, v) in all {
                out.extend(hex::decode(id).unwrap());
                if both {
                    out.extend(hex::decode(v).unwrap());
                }
            }
            out
        };
        let s = [vec![PACKED_SUMMARY], packed(&a, false), packed(&b, false)].concat();
        both(t, "summary_unpack", Call { op: 14, a: &s, ..Default::default() }, res(Summary::unpack(&s).map(|x| logs::to_json(&x))));
        let d = [vec![PACKED_DELTA], vec![0; 4], packed(&a, true), vec![0; 4]].concat();
        both(t, "delta_unpack", Call { op: 16, a: &d, ..Default::default() }, res(Delta::unpack(&d).map(|x| logs::to_json(&x))));
        let names = |l: &[(String, String)]| l.iter().map(|x| format!("{:?}", x.0)).collect::<Vec<_>>().join(",");
        let sj = format!(r#"{{"records":[{}],"retired":[{}]}}"#, names(&a), names(&b));
        both(t, "summary", Call { op: 2, a: sj.as_bytes(), ..Default::default() }, some(serde_json::from_str::<Summary>(&sj).ok().map(|x| logs::to_json(&x))));
        let map = a.iter().map(|(i, v)| format!(r#""{i}":"b:{v}""#)).collect::<Vec<_>>().join(",");
        let dj = format!(r#"{{"records":[],"retired":{{{map}}}}}"#);
        both(t, "delta", Call { op: 3, a: dj.as_bytes(), ..Default::default() }, some(serde_json::from_str::<Delta>(&dj).ok().map(|x| logs::to_json(&x))));
        // Bytes that are no UTF-8 in one of the ids (every quote starts or ends
        // one, or a name).
        for (op, what, doc) in [(1, "log", &dj), (2, "summary", &sj), (3, "delta", &dj)] {
            let mut b = doc.replace("\"records\":[]", if op == 1 { "\"records\":{}" } else { "\"records\":[]" }).into_bytes();
            let hex: Vec<usize> = (0..b.len()).filter(|&i| b[i].is_ascii_digit()).collect();
            if hex.is_empty() {
                continue;
            }
            let at = *r.pick(&hex);
            let bad: &[u8] = *r.pick(&[&b"\xff"[..], b"\xc3", b"\xed\xa0\x80", b"\xc0\x80", b"\xf5\x80\x80\x80", b"\xc3\xa9"]);
            b.splice(at..at + 1, bad.iter().copied());
            let rust = match op {
                1 => serde_json::from_slice::<VaultLog>(&b).ok().map(|x| log_json(&x)),
                2 => serde_json::from_slice::<Summary>(&b).ok().map(|x| logs::to_json(&x)),
                _ => serde_json::from_slice::<Delta>(&b).ok().map(|x| logs::to_json(&x)),
            };
            both(t, what, Call { op, log: &b, a: &b, ..Default::default() }, some(rust));
        }
        both(t, "split", Call { op: 17, n: 300, a: dj.as_bytes(), ..Default::default() }, yes(pieces(serde_json::from_str::<Delta>(&dj).unwrap().split(300).iter().map(logs::to_json))));
    });
}

/// What a log says of itself, and what it has that another lacks.
#[test]
fn summaries_and_sketches() {
    run("summaries_and_sketches", 3, 60_000, state, |st, r, t| {
        let (wa, wb) = (r.below(8), r.below(8));
        let (a, b) = (logs::parts(r, &st.pool, wa).log(), logs::parts(r, &st.pool, wb).log());
        let (aj, salt) = (log_json(&a), <[u8; 16]>::try_from(r.bytes(16)).unwrap());
        let c = Call { log: &aj, ..Default::default() };
        both(t, "summary", Call { op: 5, ..c }, yes(logs::to_json(&a.summary())));
        both(t, "delta_for", Call { op: 6, a: &logs::to_json(&b.summary()), ..c }, yes(logs::to_json(&a.delta_for(&b.summary()))));
        let counts = [a.len() as u64, a.version(), a.batch_count() as u64].map(u64::to_be_bytes).concat();
        both(t, "counts", Call { op: 7, ..c }, flag(a.is_empty(), [counts, a.fingerprint().to_vec()].concat()));
        let (sa, sb) = (a.sketch(salt), b.sketch(salt));
        both(t, "sketch", Call { op: 8, a: &salt, ..c }, yes([pieces([sa.pack()]), sa.fingerprint().to_vec()].concat()));
        both(t, "delta_for_sketch", Call { op: 9, a: &sb.pack(), ..c }, yes(logs::to_json(&a.delta_for_sketch(&sb))));
        let mut s = sa.pack();
        for _ in 0..r.below(3) {
            let at = r.below(s.len() as u64) as usize;
            match r.below(5) {
                0 => s.truncate(at),
                1 => s.push(0),
                2 if s.len() > 49 => s[at.max(49)..].iter_mut().take(4).for_each(|b| *b = 0xff),
                3 if s.len() > 52 => s[52] = s[52].wrapping_add(1),
                _ => s[at] ^= 1 << r.below(8),
            }
            if s.is_empty() {
                break;
            }
        }
        both(t, "sketch_unpack", Call { op: 18, a: &s, ..c }, res(Sketch::unpack(&s).map(|x| x.pack())));
    });
}

#[test]
fn split() {
    run("split", 4, 12_000, state, |st, r, t| {
        let wrong = *r.pick(&[0, 10]);
        let d = logs::parts(r, &st.pool, wrong).delta(r);
        let max = match r.below(6) {
            0 => r.below(200),
            1 => u64::MAX,
            2 => 7_000 + r.below(8_000),
            3 => 60_000 + r.below(100_000),
            _ => r.below(logs::to_json(&d).len() as u64 + 200),
        };
        // A part for each of a huge batch's retirements would be 100 MB.
        let max = if max < 20_000 && d.batches.values().any(|b| b.ids.len() > 1000) { max + 20_000 } else { max };
        let parts = d.clone().split(max as usize);
        t.count(if parts.len() == 1 { "one_part" } else { "several_parts" });
        both(t, "split", Call { op: 17, n: max, a: &logs::to_json(&d), ..Default::default() }, yes(pieces(parts.iter().map(logs::to_json))));
    });
}

fn applied(a: Applied) -> Vec<u8> {
    [a.records_added as u64, a.records_retired as u64].map(u64::to_be_bytes).concat()
}

/// What another device sent, taken in or refused; the log after either.
#[test]
fn applying() {
    run("applying", 5, 40_000, state, |st, r, t| {
        let w = *r.pick(&[0, 0, 3, 15]);
        let mine = if r.one_in(3) { 4 } else { 0 };
        let own = logs::parts(r, &st.pool, mine);
        let mut other = logs::parts(r, &st.pool, w);
        // Few enough batches that checking them does not take the time of all.
        while other.batches.len() > 6 && !r.one_in(40) {
            other.batches.pop_first();
        }
        let sent = other.batches.clone();
        if !r.one_in(12) {
            other.retired.retain(|_, v| v.strip_prefix("b:").is_none_or(|b| sent.contains_key(b) || own.batches.contains_key(b)));
        }
        let (mut log, d) = (own.log(), other.delta(r));
        let before = log_json(&log);
        let done = log.apply(&st.v.public, &d);
        t.count(if log_json(&log) == before { "unchanged" } else { "changed" });
        both(t, "apply", Call { op: 10, v: &st.vj, log: &before, a: &logs::to_json(&d), ..Default::default() }, with_log(&log, false, done.map(applied)));

        let mut log = own.log();
        let theirs = Parts { batches: sent, ..other }.log();
        let done = log.merge_from(&st.v.public, &theirs);
        both(t, "merge_from", Call { op: 11, v: &st.vj, log: &before, a: &log_json(&theirs), ..Default::default() }, with_log(&log, false, done.map(applied)));
    });
}

/// A damaged log put right.
#[test]
fn mending() {
    run("mending", 6, 12_000, state, |st, r, t| {
        let w = *r.pick(&[0, 5, 20]);
        let mut p = logs::parts(r, &st.pool, w);
        while p.batches.len() > 6 && !r.one_in(30) {
            p.batches.pop_first();
        }
        let mut log = p.log();
        let before = log_json(&log);
        let none = st.v.session.resolve(&st.v.public, &mut log, "", Resolution::Reject, 1, r);
        t.must("no such record", none == Err(vulti_core::Error::NoSuchRecord));
        t.count(if log_json(&log) == before { "unchanged" } else { "changed" });
        both(t, "mend", Call { op: 12, v: &st.vj, log: &before, ..Default::default() }, with_log(&log, true, Ok(vec![])));
        // Once for each time it is read.
        both(t, "mended", Call { op: 12, mended: true, v: &st.vj, log: &before, ..Default::default() }, with_log(&p.log(), true, Ok(vec![])));
    });
}
