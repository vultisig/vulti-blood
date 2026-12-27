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
    let one = vulti_core::vault::Credential { username: "jo".into(), password: "pw".into(), ..Default::default() };
    let cred = serde_json::to_vec(&one).unwrap();
    println!("{:<44} {:>10} {:>10} {:>7} {:>8}", "microseconds per call", "Blood", "Rust", "ratio", "fastest");
    let row = |name: &str, times: usize, b: &dyn Fn(), r: &dyn Fn()| {
        let one = |f: &dyn Fn()| { let t = Instant::now(); for _ in 0..times { f() } t.elapsed().as_secs_f64() * 1e6 / times as f64 };
        let (mut x, mut y) = (vec![], vec![]);
        one(b); one(r);
        for _ in 0..15 { x.push(one(b)); y.push(one(r)); }
        x.sort_by(f64::total_cmp); y.sort_by(f64::total_cmp);
        println!("{name:<44} {:>10.2} {:>10.2} {:>7.2} {:>8.2}", x[7], y[7], x[7] / y[7], x[0] / y[0]);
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
    // The rest of what is public. The site rules are in bench-hosts.sh: a call
    // of theirs is shorter than what this one's buffers take.
    both("put, the same store", 30, PUT, &store, b"site7.com", &serde_json::to_vec(&[&one]).unwrap(), b"");
    both("upsert_edit, the same store", 30, UPSERT_EDIT, &store, b"site7.com", &cred, b"kim");
    both("find_with_files, the same store", 50, FIND_WITH_FILES, &store, b"site7", b"", b"");
    both("add_decoys, 10", 200, ADD_DECOYS, &store, &10u64.to_le_bytes(), b"", b"");
    let held: Vec<_> = (0..10).map(|i| {
        let mut e = login(&mut g, i);
        let mut p = make::passkey(&mut g);
        p.rp_id = e.host.clone();
        e.passkey = Some(p);
        e
    }).collect();
    let with_keys = rust::call(REBUILD, dev, b"", &make::packed(&held), b"", &none, &random).unwrap().1;
    both("passkeys, a store of 10", 50, PASSKEYS, &with_keys, b"site7.com", b"", b"");
    let recent = make::packed_texts(&["id3", "id9"]);
    both("rebuild_ranked, 10 logins", 5, REBUILD_RANKED, b"", &ten, &recent, &none);
    both("find_in_entries_ranked, 100 entries", 50, FIND_IN_ENTRIES_RANKED, b"", &hundred, &recent, b"site7");
    let item = serde_json::to_vec(&make::item(&mut g)).unwrap();
    both("shared_item", 2000, SHARED_ITEM, b"", &item, b"", b"");
    row("SoftwareDeviceKey: generate", 2000, &|| { blood::key_generate(&random).unwrap(); }, &|| { rust::key_generate(&random).unwrap(); });
    let peer = rust::key(3, &g.key(), b"").unwrap();
    for (name, what, times) in [("SoftwareDeviceKey: from_bytes, to_bytes", 1, 5000), ("SoftwareDeviceKey: public_key, compressed", 2, 100),
        ("SoftwareDeviceKey: public_key, whole", 3, 100), ("SoftwareDeviceKey: ecdh", 4, 100)] {
        row(name, times, &|| { blood::key(what, &k, &peer).unwrap(); }, &|| { rust::key(what, &k, &peer).unwrap(); });
    }
    // Files, whose names and labels are wiped. No key operation in either.
    let files = make::packed(&(0..100).map(|i| vulti_core::vault::Entry {
        id: format!("f{i}"), file: Some(vulti_core::blob::FileRef { label: format!("Tax return {i}"), name: format!("return-{i}.pdf"), ..Default::default() }), ..Default::default()
    }).collect::<Vec<_>>());
    both("find in 100 files, no key operation", 50, FIND_IN_ENTRIES, b"", &files, b"", b"tax return 7");
    both("key_operations, 100 files", 50, KEY_OPERATIONS, b"", &files, b"", b"");
    // A large vault: what is kept in order must not be put there one by one.
    let many = list(&mut g, 10_000);
    let draws = g.bytes(24 * 20_100 + 328 * 40);
    row("key_operations, 10,000 entries", 1, &|| { blood::call(KEY_OPERATIONS, dev, b"", &many, b"", b"", &draws).unwrap(); },
        &|| { rust::call(KEY_OPERATIONS, dev, b"", &many, b"", b"", &draws).unwrap(); });
    row("rebuild, 10,000 logins", 1, &|| { blood::call(REBUILD, dev, b"", &many, b"", &none, &draws).unwrap(); },
        &|| { rust::call(REBUILD, dev, b"", &many, b"", &none, &draws).unwrap(); });
}
