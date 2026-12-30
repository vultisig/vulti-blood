//! What a session's cache of opened records leaves when it ends. The Rust
//! holds them as `Zeroizing<Entry>` (vault.rs, `Opened`), which writes over
//! every text of an entry, names and sites too, and a `String` lies in a block
//! of its own, so nothing of it stays. Blood keeps a text of up to 23 bytes that
//! it clones in the value itself, and a list that grows leaves it behind. Here
//! 150 records with one of each name are read into the cache; the writable
//! memory off the stack is searched when the session has ended. Linux.
#![cfg(target_os = "linux")]
use std::io::{Read, Seek, SeekFrom};
use vulti_core::vault::Entry;
use vv_vault::*;
use zeroize::Zeroizing;

const NAMES: [(&str, [u8; 16]); 5] = [
    ("id", masked(b"Zq7e5503Kw1x8826")),
    ("host", masked(b"kq7w55vjzx81.com")),
    ("username", masked(b"Yt4r9917Lm2v6603")),
    ("label", masked(b"Bn6u3341Hs8c7719")),
    ("other site", masked(b"pd3m88gktr40.org")),
];

const fn masked(t: &[u8; 16]) -> [u8; 16] {
    let mut m = *t;
    let mut i = 0;
    while i < 16 {
        m[i] ^= 0x5a;
        i += 1;
    }
    m
}

fn plain(m: &[u8; 16]) -> Zeroizing<String> {
    Zeroizing::new(m.iter().map(|b| (b ^ 0x5a) as char).collect())
}

/// How often `m` stands in writable memory off the stack.
fn copies(m: &[u8; 16]) -> usize {
    let maps = std::fs::read_to_string("/proc/self/maps").unwrap();
    let mut mem = std::fs::File::open("/proc/self/mem").unwrap();
    let mut buf = Zeroizing::new(vec![0u8; 1 << 20]);
    let own = buf.as_ptr() as u64..buf.as_ptr() as u64 + buf.len() as u64;
    let mut n = 0;
    for l in maps.lines().filter(|l| l.contains(" rw") && !l.contains("[stack") && !l.contains("[v")) {
        let (a, b) = l.split(' ').next().unwrap().split_once('-').unwrap();
        let (mut at, end) = (u64::from_str_radix(a, 16).unwrap(), u64::from_str_radix(b, 16).unwrap());
        while at < end {
            // What this search itself reads into is passed over.
            if own.contains(&at) {
                at = own.end;
                continue;
            }
            let stop = if at < own.start { end.min(own.start) } else { end };
            let len = (stop - at).min(buf.len() as u64) as usize;
            mem.seek(SeekFrom::Start(at)).unwrap();
            let Ok(got) = mem.read(&mut buf[..len]) else { break };
            n += buf[..got].windows(16).filter(|w| w.iter().zip(m).all(|(x, y)| x ^ 0x5a == *y)).count();
            if len < 32 || at + len as u64 == stop {
                at = stop;
            } else {
                at += len as u64 - 15;
            }
        }
    }
    n
}

#[test]
fn names_in_the_cache() {
    let mut r = Rng::for_case(7, 7);
    let setup = Setup::new(&mut r);
    let v = Vault::create(setup.group(), &setup.k, &mut r);
    let name = |i: usize| plain(&NAMES[i].1).to_string();
    let read: Vec<Vec<u8>> = (0..150u64)
        .map(|i| {
            let e = Entry { id: name(0), host: name(1), username: name(2), label: name(3), alt_hosts: vec![name(4)], updated_at: i, password: "p".into(), ..Entry::default() };
            v.session.seal_entry(&v.public, &e, &mut r).unwrap()
        })
        .collect();
    // The Rust side leaves some of its own, so the library runs in a program that never had them.
    let file = std::env::temp_dir().join(format!("vv-names-{}", std::process::id()));
    std::fs::write(&file, pieces([v.secret(), pieces(&read), read[0].clone()])).unwrap();
    let ran = std::process::Command::new(std::env::current_exe().unwrap())
        .args(["--exact", "in_a_program_of_its_own", "--ignored", "--nocapture"])
        .env("VV_NAMES", &file)
        .output()
        .unwrap();
    std::fs::remove_file(&file).unwrap();
    let said = String::from_utf8_lossy(&ran.stdout);
    println!("{said}");
    let left: Vec<bool> = said.lines().filter_map(|l| l.strip_suffix(" left")).map(|l| !l.ends_with(": 0")).collect();
    println!("names_in_the_cache: cases=1 compared={} mismatches={}", left.len(), left.iter().filter(|x| **x).count());
    assert!(ran.status.success() && left.len() == NAMES.len(), "{said}{}", String::from_utf8_lossy(&ran.stderr));
}

#[test]
#[ignore = "run by names_in_the_cache"]
fn in_a_program_of_its_own() {
    let all = std::fs::read(std::env::var("VV_NAMES").unwrap()).unwrap();
    let mut rest = &all[..];
    let mut next = || {
        let n = u32::from_be_bytes(rest[..4].try_into().unwrap()) as usize;
        let one = rest[4..4 + n].to_vec();
        rest = &rest[4 + n..];
        one
    };
    let (secret, kept, one) = (next(), next(), next());
    let control = plain(&NAMES[0].1);
    assert_eq!(copies(&NAMES[0].1), 1, "the search finds one that is there");
    drop(control);
    // How many records it remembers: the answer has no name in it.
    let a = blood::with(49, 0, &secret, &kept, &[], &[&one]).unwrap();
    assert_eq!(a.1, 150u64.to_be_bytes(), "it read the records");
    let mut left = 0;
    for (name, m) in &NAMES {
        let n = copies(m);
        println!("{name}: {n} left");
        left += n;
    }
    assert_eq!(left, 0);
}
