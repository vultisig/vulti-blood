//! Each operation of a passkey, Blood against Rust, on the same inputs: the
//! median of VPK_RUNS runs (default 15), both sides timed one after the other
//! in each. Both go through src/lib.rs, so both pay for reading the passkey's
//! JSON and framing the answer.
use std::hint::black_box;
use std::time::Instant;
use vpk_passkey::*;

fn time(iters: u64, f: &dyn Fn()) -> f64 {
    let t = Instant::now();
    for _ in 0..iters {
        f();
    }
    t.elapsed().as_nanos() as f64 / iters as f64 / 1000.0
}

fn median(v: &mut [f64]) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

fn main() {
    let runs: usize = std::env::var("VPK_RUNS").map_or(15, |v| v.parse().unwrap());
    let mut r = Rng::new(9);
    let mut random = r.bytes(48);
    random[0] &= 0x7f;
    let handle = r.bytes(16);
    let j = rust::create("login.example.com", &handle, "jo@example.com", "Jo", 7, &random).0.unwrap();
    let hash = r.bytes(32);
    let logins: Vec<Vec<u8>> = (0..100)
        .map(|i| format!(r#"{{"id":"{i:04}","host":"site{i}.example.com","username":"jo","password":"pw","notes":"","quick":true,"updated_at":1}}"#).into_bytes())
        .collect();
    let list = list(&logins);
    let domains = rust::domains(&list);
    type Op<'a> = (&'a str, u64, Box<dyn Fn() + 'a>, Box<dyn Fn() + 'a>);
    macro_rules! op {
        ($name:expr, $n:expr, $b:expr, $r:expr) => {
            ($name, $n, Box::new(|| { black_box($b).ok(); }), Box::new(|| { black_box($r).ok(); }))
        };
    }
    let ops: Vec<Op> = vec![
        op!("create", 5_000, blood::create("login.example.com", &handle, "jo@example.com", "Jo", 7, black_box(&random)), rust::create("login.example.com", &handle, "jo@example.com", "Jo", 7, black_box(&random)).0),
        op!("read and write its JSON", 5_000, blood::json(black_box(&j)), rust::json(black_box(&j))),
        op!("public key (COSE)", 100, blood::public(COSE, black_box(&j)), rust::public(COSE, black_box(&j))),
        op!("register", 40, blood::register(black_box(&j), &hash), rust::register(black_box(&j), &hash)),
        op!("assert (sign in)", 100, blood::assert(black_box(&j), &hash), rust::assert(black_box(&j), &hash)),
        op!("folds, 100 logins", 100, blood::folds(black_box(&list), &domains), rust::folds(black_box(&list))),
    ];
    // One operation of one side, over and over, for a profiler.
    if let [_, side, name, n] = &std::env::args().collect::<Vec<_>>()[..] {
        let op = ops.iter().find(|o| o.0.starts_with(name.as_str())).expect("no such operation");
        time(n.parse().unwrap(), if side == "blood" { &op.2 } else { &op.3 });
        return;
    }
    println!("| Operation | Blood | Rust | Blood / Rust |\n|---|---|---|---|");
    for (name, n, b, rs) in &ops {
        let (mut tb, mut tr) = (vec![], vec![]);
        for _ in 0..runs {
            tb.push(time(*n, b));
            tr.push(time(*n, rs));
        }
        let (b, r) = (median(&mut tb), median(&mut tr));
        println!("| {name} | {b:.1} µs | {r:.1} µs | {:.2} |", b / r);
    }
}
