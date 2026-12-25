//! Speed of blood/quick beside vulti-core's quick.rs (reports/crypto/quick.md).
//! Both sides are driven through the same call, bytes in and bytes out, so
//! both read and write the same JSON. Median of 15 runs, taken in turns.
use std::time::Instant;
use vq_quick::*;

fn main() {
    let mut g = Gen(1);
    let k = g.key();
    let dev = Dev::Soft(&k);
    let login = |g: &mut Gen, i: usize| vulti_core::vault::Entry {
        id: format!("id{i}"), host: format!("site{i}.com"), username: make::word(g), password: make::word(g), quick: true, ..Default::default()
    };
    let list = |g: &mut Gen, n: usize| make::packed(&(0..n).map(|i| login(g, i)).collect::<Vec<_>>());
    let (ten, hundred) = (list(&mut g, 10), list(&mut g, 100));
    let random = g.bytes(24 * 400 + 328 * 40);
    let none = 0u64.to_le_bytes();
    let store = rust::call(REBUILD, dev, b"", &hundred, b"", &none, &random).unwrap().1;
    let cred = serde_json::to_vec(&vulti_core::vault::Credential { username: "jo".into(), password: "pw".into(), ..Default::default() }).unwrap();
    println!("{:<44} {:>10} {:>10} {:>7}", "microseconds per call", "Blood", "Rust", "ratio");
    let row = |name: &str, times: usize, b: &dyn Fn(), r: &dyn Fn()| {
        let one = |f: &dyn Fn()| { let t = Instant::now(); for _ in 0..times { f() } t.elapsed().as_secs_f64() * 1e6 / times as f64 };
        let (mut x, mut y) = (vec![], vec![]);
        one(b); one(r);
        for _ in 0..15 { x.push(one(b)); y.push(one(r)); }
        x.sort_by(f64::total_cmp); y.sort_by(f64::total_cmp);
        println!("{name:<44} {:>10.1} {:>10.1} {:>7.2}", x[7], y[7], x[7] / y[7]);
    };
    let dst = b"vulti/quick/v1/P256_XMD:SHA-256_SSWU_RO_";
    row("blind_slot (one key operation)", 100, &|| { blood::blind_slot(dev, b"name:github", dst, b"t", b"k", -1).unwrap(); },
        &|| { rust::blind(dev, b"name:github", dst, b"t", b"k", -1).unwrap(); });
    let both = |name: &str, times: usize, op: i64, s: &[u8], a: &[u8], b: &[u8], c: &[u8]| row(name, times,
        &|| { blood::call(op, dev, s, a, b, c, &random).unwrap(); }, &|| { rust::call(op, dev, s, a, b, c, &random).unwrap(); });
    both("get, store of 100 logins", 50, GET, &store, b"site7.com", b"", b"");
    both("find by name, the same store", 50, FIND, &store, b"site7", b"", b"");
    both("upsert, the same store", 30, UPSERT, &store, b"site7.com", &cred, b"");
    both("read and write that store", 200, STORE, &store, b"", b"", b"");
    both("rebuild, 10 logins", 5, REBUILD, b"", &ten, b"", &none);
    both("rebuild, 100 logins", 1, REBUILD, b"", &hundred, b"", &none);
    both("find in 100 entries, no key operation", 50, FIND_IN_ENTRIES, b"", &hundred, b"", b"site7");
    both("key_operations, 100 entries", 50, KEY_OPERATIONS, b"", &hundred, b"", b"");
    both("normalize_host", 5000, NORMALIZE_HOST, b"", b"login.bank.co.uk", b"", b"");
}
