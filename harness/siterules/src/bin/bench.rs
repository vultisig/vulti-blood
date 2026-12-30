//! Every function of sites.rs beside the Blood port, nanoseconds a text: 61 runs
//! of each side in turn (bench.sh). Both ask the same `psl` crate, Blood through
//! the C function that whoever runs it gives.
use std::hint::black_box;
use std::time::Instant;
use vs_siterules::OPS;
use vulti_core::sites as v;

extern "C" {
    fn vsb_loop(op: i64, text: *const u8, n: usize, times: u64) -> u64;
}

fn one(op: usize, s: &str) -> usize {
    let n = |t: Option<String>| t.map_or(0, |t| t.len());
    match op {
        1 => n(v::normalize_host(s).ok()),
        2 => n(v::released_site(s)),
        3 => n(v::site_of_login(s)),
        7 => v::trim(s).len(),
        8 => v::lower(s).len(),
        9 => v::fold(s).len(),
        10 => v::clean(s).len(),
        11 => n(v::typed_host(s)),
        12 => n(v::lookup(s)),
        13 => v::without_www(s).len(),
        14 => v::to_store(s).len(),
        15 => v::key(s).len(),
        16 => {
            let l = v::labels(s);
            l.shown.len() + l.name.len() + l.key.len()
        }
        17 => n(v::query(s)),
        18 => v::from_text(s).map_or(0, str::len),
        _ => unreachable!(),
    }
}

fn main() {
    let sets: [(&str, &[usize], &[&str]); 5] = [
        ("hosts", &[1, 2, 3, 7, 8, 9, 10, 13, 14, 15, 16, 17], &["github.com", "login.bank.co.uk", "www.example.org", "Accounts.Google.com", "acme.okta.com", "10.0.0.1"]),
        ("addresses", &[7, 8, 10, 11, 12, 14, 17], &["https://www.Bank.com:443/login?x=1", "https://me:pw@login.bank.co.uk/", "http://[2001:db8::1]:8443/x", "github.com/vultisig", " https://accounts.google.com/signin/v2 "]),
        ("not ASCII", &[7, 8, 9, 10, 11, 16, 17], &["https://B\u{fc}cher.example/\u{e4}", "\u{A0}bank.com\u{200B}", "ΟΔΟΣ", "Straße 1"]),
        ("names typed", &[17], &["github", "Tax return", "bank"]),
        ("shared text", &[18], &["Sign in to your bank https://login.bank.co.uk/start?x=1 now", "no address in here at all", "HTTP://a.com"]),
    ];
    println!("nanoseconds, median (fastest)\n\n| | texts | Rust | Blood | ratio of medians (of fastest) |\n|---|---|---|---|---|");
    for (set, ops, texts) in sets {
        let joined = texts.join("\n");
        for &op in ops {
            let blood = |times: u64| unsafe { vsb_loop(op as i64, joined.as_ptr(), joined.len(), times) };
            let rust = |times: u64| (0..times).map(|_| black_box(texts).iter().map(|s| one(op, s) as u64).sum::<u64>()).sum::<u64>();
            assert_eq!(blood(2), rust(2), "{} of {set}", OPS[op]);
            let clock = |f: &dyn Fn(u64) -> u64, n: u64| {
                let t = Instant::now();
                black_box(f(n));
                t.elapsed().as_nanos() as f64 / (n * texts.len() as u64) as f64
            };
            let n = (1e6 / (clock(&rust, 200) * texts.len() as f64)).clamp(5.0, 1e6) as u64;
            let mut t = [vec![], vec![]];
            for _ in 0..61 {
                t[0].push(clock(&rust, n));
                t[1].push(clock(&blood, n));
            }
            t.iter_mut().for_each(|v| v.sort_by(f64::total_cmp));
            let [(rm, rf), (bm, bf)] = [0, 1].map(|i| (t[i][30], t[i][0]));
            println!("| {} | {set} | {rm:.0} ({rf:.0}) | {bm:.0} ({bf:.0}) | {:.2} ({:.2}) |", OPS[op], bm / rm, bf / rf);
        }
    }
}
