//! Speed of the site rules beside vulti-core's sites.rs, each side looping
//! inside itself (bench-hosts.sh; reports/crypto/quick.md). Both ask the same
//! `psl` crate, Blood through the C function every caller of it must give.
//! Then what is as short. Median of 31 runs in turns, and the ratio of the fastest.
use std::hint::black_box;
use std::time::Instant;
use vq_quick::{make, Gen, rust};
use vulti_core::quick::{shared_item, SoftwareDeviceKey};

extern "C" {
    fn vqb_hosts(what: i64, hosts: *const u8, len: usize, times: u64) -> u64;
    fn vqb_small(what: i64, input: *const u8, len: usize, times: u64) -> u64;
}

/// Microseconds go by in turns: the medians, and the ratio of the fastest.
fn row(name: &str, each: usize, blood: &dyn Fn(usize) -> u64, rust: &dyn Fn(usize) -> u64) {
    assert_eq!(blood(1), rust(1), "{name}");
    let time = |f: &dyn Fn(usize) -> u64, times: usize| {
        let t = Instant::now();
        black_box(f(times));
        t.elapsed().as_secs_f64() * 1e9 / (times * each) as f64
    };
    let times = (1e6 / (time(rust, 100) * each as f64)).max(1.0) as usize;
    let (mut x, mut y) = (vec![], vec![]);
    for _ in 0..31 {
        x.push(time(blood, times));
        y.push(time(rust, times));
    }
    x.sort_by(f64::total_cmp);
    y.sort_by(f64::total_cmp);
    println!("{name:<44} {:>9.0} {:>9.0} {:>6.2} {:>8.2}", x[15], y[15], x[15] / y[15], x[0] / y[0]);
}

fn main() {
    let sets: [(&str, &[&str]); 6] = [
        ("sites", &["github.com", "login.bank.co.uk", "www.example.org", "Accounts.Google.com", "mail.proton.me.", "a.b.c.example.com.au"]),
        ("shared hosting", &["acme.okta.com", "www.zendesk.com", "me.wordpress.com", "x.eu.auth0.com"]),
        ("names alone", &["localhost", "nas", "163", "printer-2"]),
        ("IPv4", &["10.0.0.1", "192.168.1.10", "127.1", "0x7f.0.0.1", "10.0.0.01"]),
        ("IPv6", &["[::1]", "2001:db8::8a2e:370:7334", "::ffff:10.0.0.1", "fe80:0:0:0:1:2:3:4"]),
        ("no hosts", &["bank..com", "a b.com", "http://x.com", "", "b\u{fc}cher.de"]),
    ];
    println!("{:<44} {:>9} {:>9} {:>6} {:>8}", "nanoseconds per host", "Blood", "Rust", "ratio", "fastest");
    for (what, name) in [(1, "normalize_host"), (2, "released_site"), (3, "site_of_login"), (5, "clean_alt_hosts"), (6, "(the list alone)")] {
        for (set, hosts) in &sets {
            let text = hosts.join("\n");
            let owned: Vec<String> = hosts.iter().map(|h| h.to_string()).collect();
            let blood = |times: usize| unsafe { vqb_hosts(what, text.as_ptr(), text.len(), times as u64) };
            let rust = |times: usize| {
                let mut sum = 0;
                for _ in 0..times {
                    if what == 5 {
                        sum += vulti_core::vault::clean_alt_hosts(&owned[0], black_box(&owned)).iter().map(String::len).sum::<usize>();
                        continue;
                    }
                    for h in black_box(&owned) {
                        sum += match what {
                            1 => vulti_core::sites::normalize_host(h).ok(),
                            2 => vulti_core::sites::released_site(h),
                            3 => vulti_core::sites::site_of_login(h),
                            _ => psl::domain_str(h).map(str::to_owned),
                        }.map_or(0, |s| s.len());
                    }
                }
                sum as u64
            };
            row(&format!("{name}: {set}"), hosts.len(), &blood, &rust);
        }
    }
    let mut g = Gen(5);
    let item = serde_json::to_vec(&make::item(&mut g)).unwrap();
    let key = g.key();
    let small = |what: i64, input: &[u8], times: usize| unsafe { vqb_small(what, input.as_ptr(), input.len(), times as u64) };
    row("shared_item, read and written", 1, &|n| small(1, &item, n), &|n| {
        (0..n).map(|_| {
            let it = serde_json::from_slice(black_box(&item)).unwrap();
            serde_json::to_vec(&shared_item(&it).unwrap()).unwrap().len() as u64
        }).sum()
    });
    row("SoftwareDeviceKey: generate", 1, &|n| small(2, &key, n), &|n| {
        (0..n).map(|_| { black_box(rust::key_generate(black_box(&key)).unwrap()); 32 }).sum()
    });
    row("SoftwareDeviceKey: from_bytes, to_bytes", 1, &|n| small(3, &key, n), &|n| {
        (0..n).map(|_| { black_box(SoftwareDeviceKey::from_bytes(*black_box(&key)).unwrap().to_bytes()); 32 }).sum()
    });
}
