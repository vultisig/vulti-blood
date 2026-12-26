//! Short secret texts after a call into the Blood library. Blood keeps a text
//! of up to 23 bytes that it clones in the value itself, and a move leaves
//! its bytes where they were (blood/merge/entry.blood, "copying"): lists of
//! entries that grow or are sorted left passwords in freed memory. Here 150
//! logins have one 16 letter password, and one 16 letter code secret; the
//! writable memory off the stack is searched when all has ended. Linux.
#![cfg(target_os = "linux")]
use std::io::{Read, Seek, SeekFrom};
use vulti_core::sync::VaultLog;
use vulti_core::totp::Totp;
use vulti_core::vault::Entry;
use vy_sync::sessions::{blood, Op};
use vy_sync::*;
use zeroize::{Zeroize, Zeroizing};

const AAD: &[u8] = b"vulti/entry/v1";
/// Masked, so that the search does not find its own.
const PASSWORD: [u8; 16] = masked(b"Zq7e5503Kw1x8826");
const CODE: [u8; 16] = masked(b"JBSWY3DPEHPK3PXP");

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
fn short_texts() {
    let mut r = Rng::for_case(7, 7);
    let setup = Setup::new(&mut r);
    let v = Vault::create(setup.group(), &setup.k, &mut r);
    let mut log = VaultLog::default();
    for i in 0..150u64 {
        // Two versions of each, of one date for some; and saves of a locked device.
        for n in 0..2 {
            let code = plain(&CODE);
            let e = Entry {
                id: format!("id{i}"),
                host: format!("s{i}.com"),
                username: "al".into(),
                password: plain(&PASSWORD).to_string(),
                updated_at: 100 + n * (i % 2),
                quick: n == 1,
                totp: Some(Totp::from_secret(&code, "X", "al").unwrap()),
                ..Entry::default()
            };
            let json = Zeroizing::new(serde_json::to_string(&e).unwrap());
            log.add(&v.seal_authored(&json, AAD, &mut r));
        }
        if i % 5 == 0 {
            let e = Entry { host: format!("new{}.com", i % 3), username: format!("u{i}"), password: plain(&PASSWORD).to_string(), updated_at: 90 + i, ..Entry::default() };
            log.add(&v.public.seal_entry(&e, &mut r).unwrap());
        }
    }
    // The Rust side leaves some of its own, so the library runs in a program that never had them.
    let file = std::env::temp_dir().join(format!("vy-short-{}", std::process::id()));
    std::fs::write(&file, pieces([v.secret(), v.json(), log_json(&log)])).unwrap();
    let ran = std::process::Command::new(std::env::current_exe().unwrap())
        .args(["--exact", "in_a_program_of_its_own", "--ignored", "--nocapture"])
        .env("VY_SHORT", &file)
        .output()
        .unwrap();
    std::fs::remove_file(&file).unwrap();
    let said = String::from_utf8_lossy(&ran.stdout);
    println!("{said}");
    // The line that broken.py reads: a place where one is left is a mismatch.
    let left: Vec<bool> = said.lines().filter_map(|l| l.strip_suffix(" left")).map(|l| !l.ends_with(": 0")).collect();
    println!("short_texts: cases=2 compared={} mismatches={}", left.len(), left.iter().filter(|x| **x).count());
    assert!(ran.status.success() && said.contains("copies: code: 0 left"), "{said}{}", String::from_utf8_lossy(&ran.stderr));
}

#[test]
#[ignore = "run by short_texts"]
fn in_a_program_of_its_own() {
    let all = std::fs::read(std::env::var("VY_SHORT").unwrap()).unwrap();
    let mut rest = &all[..];
    let mut next = || {
        let n = u32::from_be_bytes(rest[..4].try_into().unwrap()) as usize;
        let one = rest[4..4 + n].to_vec();
        rest = &rest[4 + n..];
        one
    };
    let (secret, public, json) = (next(), next(), next());
    let control = plain(&PASSWORD);
    assert_eq!(copies(&PASSWORD), 1, "the search finds one that is there");
    drop(control);
    assert_eq!(copies(&PASSWORD), 0);
    let mut left = 0;
    for (name, op) in [("reconcile", Op::Reconcile), ("copies", Op::Copies)] {
        let mut a = blood(&secret, &public, &json, false, &op, 1000, &mut Rng::for_case(7, 8));
        assert_eq!(a.code, 1, "{name}");
        assert!(copies(&PASSWORD) >= 150, "{name}: it read the logins");
        a.body.zeroize();
        for (what, m) in [("password", &PASSWORD), ("code", &CODE)] {
            let n = copies(m);
            println!("{name}: {what}: {n} left");
            left += n;
        }
    }
    assert_eq!(left, 0);
}
