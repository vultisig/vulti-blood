//! The handle table with many threads at it, and when it is full. One test:
//! it counts every handle there is.

mod common;
use common::*;
use std::sync::atomic::{AtomicU64, Ordering};
use vulti_crypto::*;

#[test]
fn the_table_holds_under_many_threads_and_when_full() {
    marks();
    full();
    let start = vc_live();
    crowd();
    assert_eq!(vc_live(), start, "a handle was left or lost");
    one_hash_from_many();
}

/// What a trap leaves behind is this thread's, since the mark.
fn marks() {
    let old = secret(0, &[1; 32]);
    let mark = vc_mark() as u64;
    let (a, b) = (secret(0, &[1; 32]), secret(1, &[1; 32]));
    let theirs = std::thread::spawn(|| secret(0, &[1; 32])).join().unwrap();
    assert_eq!(vc_release(b), 0);
    assert_eq!(vc_release_since(mark), 1);
    assert_eq!(vc_release(a), VC_BAD_HANDLE);
    assert_eq!(vc_release(old), 0, "older than the mark");
    assert_eq!(vc_release(theirs), 0, "another thread's");
    assert_eq!(vc_live(), 0);
}

fn full() {
    let mut all: Vec<u64> = (0..4096).map(|_| secret(0, &[1; 32])).collect();
    assert_eq!(vc_live(), 4096);
    assert_eq!(vc_file_key_random(), VC_FULL);
    assert_eq!(vc_sha256_new(), VC_FULL);
    // Room for one is made by releasing one; its number is new.
    let gone = all.pop().unwrap();
    assert_eq!(vc_release(gone), 0);
    let new = handle(vc_file_key_random());
    assert_ne!(new, gone);
    assert_eq!(vc_release(gone), VC_BAD_HANDLE);
    all.push(new);
    let mut seen = std::collections::HashSet::new();
    assert!(all.iter().all(|h| seen.insert(*h)));
    for h in all {
        assert_eq!(vc_release(h), 0);
    }
    assert_eq!(vc_live(), 0);
}

/// Each thread uses its own keys, one key all share, and keys another thread
/// may release at any moment: a call then answers rightly or says the handle
/// is none, and nothing else.
fn crowd() {
    let shared = secret(0, &[7; 32]);
    let sealed = xseal(shared, b"a", b"for all").unwrap();
    let passed: Vec<AtomicU64> = (0..8).map(|_| AtomicU64::new(0)).collect();
    let raced = AtomicU64::new(0);
    std::thread::scope(|s| {
        for t in 0..8usize {
            let (passed, sealed, raced) = (&passed, &sealed, &raced);
            s.spawn(move || {
                for i in 0..3000usize {
                    let k = secret(0, &[t as u8; 32]);
                    let plain = [t as u8, i as u8, (i >> 8) as u8];
                    let c = xseal(k, b"", &plain).unwrap();
                    assert_eq!(xopen(k, b"", &c), Ok(plain.to_vec()));
                    assert_eq!(xopen(shared, b"a", sealed), Ok(b"for all".to_vec()));
                    // Handed on; whoever takes the last one releases it.
                    let old = passed[i % 8].swap(k, Ordering::AcqRel);
                    if old != 0 {
                        assert_eq!(vc_release(old), 0);
                        assert_eq!(vc_release(old), VC_BAD_HANDLE);
                    }
                    match xseal(k, b"", &plain) {
                        Ok(c) => assert_eq!(c.len(), 43),
                        Err(e) => {
                            assert_eq!(e, VC_BAD_HANDLE);
                            raced.fetch_add(1, Ordering::Relaxed);
                        }
                    }
                }
            });
        }
    });
    for p in &passed {
        assert_eq!(vc_release(p.load(Ordering::Acquire)), 0);
    }
    assert_eq!(vc_release(shared), 0);
    println!("24,000 rounds, {} calls on a handle just released elsewhere", raced.into_inner());
}

/// A hash is one at a time: no update is lost, and one thread finishes it.
fn one_hash_from_many() {
    let h = handle(vc_sha256_new());
    std::thread::scope(|s| {
        for _ in 0..8 {
            s.spawn(move || {
                for _ in 0..1000 {
                    assert_eq!(unsafe { vc_sha256_update(h, b"x".as_ptr(), 1) }, 0);
                }
            });
        }
    });
    let done: Vec<_> = std::thread::scope(|s| {
        let all: Vec<_> = (0..8).map(|_| s.spawn(move || out(32, |o, n| unsafe { vc_sha256_finish(h, o, n) }))).collect();
        all.into_iter().map(|t| t.join().unwrap()).collect()
    });
    let want = out(32, |o, n| unsafe { vc_sha256([b'x'; 8000].as_ptr(), 8000, o, n) }).unwrap();
    assert_eq!(done.iter().filter(|r| **r == Ok(want.clone())).count(), 1);
    assert_eq!(done.iter().filter(|r| **r == Err(VC_BAD_HANDLE)).count(), 7);
}
