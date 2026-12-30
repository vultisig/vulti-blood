//! Speed of the two sides on the same work, one thread. Needs the library
//! with the benchmark in it (run-bench.sh).
//!
//! What an operation works on is made before the clock starts, on both sides
//! (bench/seam_bench.blood), and what it changes is copied while the clock
//! stands, so a row is the operation's own time. Each row: batches of a few
//! milliseconds, one of Blood then one of Rust, `VY_ROUNDS` times (25); the
//! fastest batch and the median of each.
//!
//!   bench [part of a name]...
use std::hint::black_box;
use std::time::Instant;
use vulti_core::sync::*;
use vulti_core::vault::Entry;
use vy_sync::*;

extern "C" {
    fn vy_bench(
        op: i64, reps: u64, s: *const u8, sl: usize, v: *const u8, vl: usize, log: *const u8, ll: usize, a: *const u8, al: usize, b: *const u8,
        bl: usize,
    ) -> i64;
    fn blood_last_trap_code() -> i32;
}

/// The clock of one side: `Some`: running since; the sum of what it ran.
type Clock = (Option<Instant>, f64);

thread_local! {
    static CLOCK: std::cell::Cell<Clock> = const { std::cell::Cell::new((None, 0.0)) };
}

fn tick(how: i32) {
    let now = Instant::now();
    let (since, sum) = CLOCK.get();
    let sum = sum + since.map_or(0.0, |s| (now - s).as_secs_f64());
    CLOCK.set(match how {
        1 => (Some(Instant::now()), 0.0),
        2 => (Some(Instant::now()), sum),
        _ => (None, sum),
    });
}

#[no_mangle]
pub extern "C" fn vy_host_tick(how: i32) -> i32 {
    tick(how);
    0
}

struct Bench {
    only: Vec<String>,
    rounds: usize,
    slow: Vec<String>,
}

impl Bench {
    /// `rust` runs its work `n` times between `tick(1)` and `tick(0)`.
    fn row(&mut self, name: &str, mut blood: impl FnMut(u64), mut rust: impl FnMut(u64)) {
        if !self.only.is_empty() && !self.only.iter().any(|o| name.contains(o.as_str())) {
            return;
        }
        let timed = |f: &mut dyn FnMut(u64), n: u64| {
            f(n);
            CLOCK.get().1
        };
        let reps = |f: &mut dyn FnMut(u64)| {
            timed(f, 1);
            let mut n = 1;
            while timed(f, n) < 0.002 && n < 1 << 24 {
                n *= 2;
            }
            n
        };
        let (nb, nr) = (reps(&mut blood), reps(&mut rust));
        let (mut b, mut r): (Vec<f64>, Vec<f64>) =
            (0..self.rounds).map(|_| (timed(&mut blood, nb) * 1e6 / nb as f64, timed(&mut rust, nr) * 1e6 / nr as f64)).unzip();
        b.sort_by(f64::total_cmp);
        r.sort_by(f64::total_cmp);
        let m = self.rounds / 2;
        let ratio = b[m] / r[m];
        if ratio > 1.0 {
            self.slow.push(format!("{name} {ratio:.2}"));
        }
        let us = |x: f64| if x < 1.0 { format!("{x:.4}") } else { format!("{x:.2}") };
        println!("| {name} | {} | {} | {:.2} | {} | {} | {ratio:.2} |", us(b[0]), us(r[0]), b[0] / r[0], us(b[m]), us(r[m]));
    }
}

fn looped<T>(mut f: impl FnMut() -> T) -> impl FnMut(u64) {
    move |n| {
        tick(1);
        for _ in 0..n {
            black_box(f());
        }
        tick(0);
    }
}

/// `f` of what `make` makes, `make` not timed.
fn made<A, T>(mut make: impl FnMut() -> A, mut f: impl FnMut(A) -> T) -> impl FnMut(u64) {
    move |n| {
        tick(1);
        for _ in 0..n {
            tick(0);
            let a = make();
            tick(2);
            let out = black_box(f(a));
            tick(0);
            drop(out);
            tick(2);
        }
        tick(0);
    }
}

fn main() {
    let only: Vec<String> = std::env::args().skip(1).collect();
    let mut bench = Bench { only, rounds: run::env("VY_ROUNDS", 25) as usize, slow: vec![] };
    let r = &mut Rng::for_case(1, 1);
    let setup = Setup::new(r);
    let v = Vault::create(setup.group(), &setup.k, r);
    let (vj, s) = (v.json(), v.secret());
    let blood = |op: i64, reps: u64, log: &[u8], a: &[u8], b: &[u8]| {
        let code = up::with(&mut Rng::raw(1), || unsafe {
            vy_bench(
                op, reps, s.as_ptr(), s.len(), vj.as_ptr(), vj.len(), log.as_ptr(), log.len(), a.as_ptr(), a.len(), b.as_ptr(), b.len(),
            )
        });
        assert_eq!((code, unsafe { blood_last_trap_code() }), (1, 0), "operation {op}");
    };
    println!("| Operation | Blood µs, fastest | Rust µs | ratio | Blood µs, median | Rust µs | ratio |\n|---|---|---|---|---|---|---|");

    // 1,500 records of 1.6 KB and 1,000 retired, as a vault in use holds.
    let mut p = logs::Parts::default();
    for _ in 0..1500 {
        let b = r.bytes(1600);
        p.records.insert(logs::id_of(&b), hex::encode(b));
    }
    let mut ids: Vec<String> = (0..1000).map(|_| hex::encode(r.bytes(32))).collect();
    ids.sort();
    for some in ids.chunks(250) {
        let (b, batch) = logs::sign(&v.keys, some.to_vec(), r);
        p.retired.extend(some.iter().map(|id| (id.clone(), format!("b:{b}"))));
        p.batches.insert(b, batch);
    }
    let log = p.log();
    let lj = log_json(&log);
    let mut half = p.clone();
    let mut i = 0;
    half.records.retain(|_, _| {
        i += 1;
        i % 2 == 0
    });
    half.retired.retain(|_, v| *v != format!("b:{}", p.batches.keys().next().unwrap()));
    half.batches.pop_first();
    let half = half.log();
    let hj = log_json(&half);
    let (sum, delta) = (half.summary(), log.delta_for(&half.summary()));
    let (sj, dj, sp, dp) = (logs::to_json(&sum), logs::to_json(&delta), sum.pack().unwrap(), delta.pack().unwrap());
    let salt = [5u8; 16];
    let (sk, theirs) = (log.sketch(salt), half.sketch(salt));
    let (kp, tp) = (sk.pack(), theirs.pack());
    let one = r.bytes(1600);
    let parse = |b: &[u8]| serde_json::from_slice::<VaultLog>(b).unwrap();
    bench.row("VaultLog from JSON, 5 MB", |n| blood(1, n, &lj, &[], &[]), looped(|| parse(&lj)));
    bench.row("VaultLog to JSON", |n| blood(2, n, &lj, &[], &[]), looped(|| serde_json::to_string(&log).unwrap()));
    let mut l = log.clone();
    bench.row("add", |n| blood(3, n, &lj, &one, &[]), looped(|| l.add(&one)));
    bench.row("summary", |n| blood(4, n, &lj, &[], &[]), looped(|| log.summary()));
    bench.row("delta_for, half", |n| blood(5, n, &lj, &sj, &[]), looped(|| log.delta_for(&sum)));
    bench.row("fingerprint", |n| blood(6, n, &lj, &[], &[]), looped(|| log.fingerprint()));
    bench.row("sketch", |n| blood(7, n, &lj, &[], &[]), looped(|| log.sketch(salt)));
    bench.row("Sketch::pack", |n| blood(8, n, &lj, &[], &[]), looped(|| sk.pack()));
    bench.row("Sketch::unpack", |n| blood(9, n, &[], &kp, &[]), looped(|| Sketch::unpack(&kp).unwrap()));
    bench.row("delta_for_sketch, half", |n| blood(10, n, &lj, &tp, &[]), looped(|| log.delta_for_sketch(&theirs)));
    bench.row("apply, 750 records, 1 batch", |n| blood(11, n, &hj, &dj, &[]), made(|| half.clone(), |mut l| (l.apply(&v.public, &delta).unwrap(), l)));
    bench.row("merge_from, the same", |n| blood(12, n, &hj, &lj, &[]), made(|| half.clone(), |mut l| (l.merge_from(&v.public, &log).unwrap(), l)));
    bench.row("Summary::pack", |n| blood(14, n, &[], &sj, &[]), looped(|| sum.pack()));
    bench.row("Summary::unpack", |n| blood(15, n, &[], &sp, &[]), looped(|| Summary::unpack(&sp).unwrap()));
    bench.row("Delta::pack", |n| blood(16, n, &[], &dj, &[]), looped(|| delta.pack()));
    bench.row("Delta::unpack", |n| blood(17, n, &[], &dp, &[]), looped(|| Delta::unpack(&dp).unwrap()));
    bench.row("Delta::split, 900 KB", |n| blood(18, n, &[], &dj, &[]), made(|| delta.clone(), |d| d.split(900_000)));
    bench.row("Delta from JSON", |n| blood(19, n, &[], &dj, &[]), looped(|| serde_json::from_slice::<Delta>(&dj).unwrap()));

    bench.row("Summary from JSON", |n| blood(41, n, &[], &sj, &[]), looped(|| serde_json::from_slice::<Summary>(&sj).unwrap()));
    bench.row("Summary to JSON", |n| blood(42, n, &[], &sj, &[]), looped(|| serde_json::to_string(&sum).unwrap()));
    bench.row("Delta to JSON", |n| blood(43, n, &[], &dj, &[]), looped(|| serde_json::to_string(&delta).unwrap()));
    bench.row("len, version, batch_count", |n| blood(44, n, &lj, &[], &[]), looped(|| black_box(black_box(&log).len()) as u64 + black_box(log.version()) + black_box(log.batch_count()) as u64));

    let mut e = Entry {
        id: "a1b2c3d4".into(),
        host: "login.example.com".into(),
        username: "someone@example.com".into(),
        password: "a password of 24 letters".into(),
        updated_at: 1_700_000_000,
        created_at: 1_600_000_000,
        edit_of: Some("someone".into()),
        ..Entry::default()
    };
    let ej = json(&e);
    bench.row("edit_changes", |n| blood(20, n, &[], &ej, &[]), looped(|| edit_changes(black_box(&e))));
    bench.row("accepted_save_id", |n| blood(21, n, &[], &ej, &[]), looped(|| accepted_save_id(&e, b"sealed")));
    bench.row("proposal_key", |n| blood(22, n, &[], &ej, &[]), looped(|| proposal_key(&e)));
    bench.row("names_released_site", |n| blood(23, n, &[], &ej, &[]), looped(|| names_released_site(&e)));
    bench.row("accepted_entry_id", |n| blood(25, n, &[], &ej, &[]), looped(|| accepted_entry_id(b"sealed")));

    let note = Entry { item: serde_json::from_str(r#"{"kind":"note","title":"t"}"#).unwrap(), changes: vec!["title".into(), "notes".into()], ..e.clone() };
    let (nj, c) = (json(&note), edit_changes(&note));
    bench.row("note_edit", |n| blood(24, n, &[], &nj, &[]), looped(|| note_edit(black_box(&note))));
    bench.row("Changes::names", |n| blood(26, n, &[], &nj, &[]), looped(|| black_box(c).names()));

    // The same on 64 entries of the differential's own, a new one each time.
    let many: Vec<Entry> = (0..64)
        .map(|_| {
            let x = gen::entry(r);
            if r.below(2) == 0 { gen::edited(r, &x) } else { x }
        })
        .collect();
    let mj = many.iter().flat_map(|e| { let j = json(e); [(j.len() as u32).to_be_bytes().to_vec(), j].concat() }).collect::<Vec<u8>>();
    let all: Vec<Changes> = many.iter().map(edit_changes).collect();
    fn turns<'a, X, T: 'a>(xs: &'a [X], f: impl Fn(&'a X) -> T + 'a) -> impl FnMut(u64) + 'a {
        let mut i = 0;
        looped(move || {
            i = (i + 1) & 63;
            f(&xs[i])
        })
    }
    bench.row("(the loop alone), 64 in turn", |n| blood(125, n, &[], &mj, &[]), turns(&many, |e| e.updated_at));
    bench.row("edit_changes, 64 in turn", |n| blood(120, n, &[], &mj, &[]), turns(&many, edit_changes));
    bench.row("accepted_save_id, 64 in turn", |n| blood(121, n, &[], &mj, &[]), turns(&many, |e| accepted_save_id(e, b"sealed")));
    bench.row("proposal_key, 64 in turn", |n| blood(122, n, &[], &mj, &[]), turns(&many, proposal_key));
    bench.row("names_released_site, 64 in turn", |n| blood(123, n, &[], &mj, &[]), turns(&many, names_released_site));
    bench.row("note_edit, 64 in turn", |n| blood(124, n, &[], &mj, &[]), turns(&many, |e| note_edit(e).is_some()));
    bench.row("Changes::names, 64 in turn", |n| blood(126, n, &[], &mj, &[]), turns(&all, |c| c.names()));

    // A vault of 200 logins, tidy; a locked change of one of them.
    e.edit_of = None;
    let mut real = VaultLog::default();
    for i in 0..200 {
        let x = Entry { id: format!("id{i}"), host: format!("site{i}.org"), updated_at: 50, created_at: 50, ..e.clone() };
        assert!(real.add(&v.session.seal_entry(&v.public, &x, r).unwrap()));
    }
    v.session.reconcile(&v.public, &mut real, 100, r).unwrap();
    let rj = log_json(&real);
    let save = Entry { id: "s".into(), host: "site7.org".into(), password: "another password".into(), updated_at: 90, ..e.clone() };
    let sealed = v.public.seal_entry(&save, r).unwrap();
    let record = logs::id_of(&sealed);
    let mut held = real.clone();
    held.add(&sealed);
    v.session.reconcile(&v.public, &mut held, 100, r).unwrap();
    let again = {
        let k = setup.k;
        let (at, group) = (v.m, setup.group());
        move || {
            // A new session of the same vault, whose secret is drawn first.
            let _ = at;
            let (_, u) = vulti_core::vault::VaultPublic::create(&group, &k, &mut Rng::raw(9)).unwrap();
            u
        }
    };
    // Its own log, so that the session made each time is this vault's.
    let own = {
        let mut m = [0; 32];
        Rng::raw(9).fill(&mut m);
        let w = Vault::create(setup.group(), &setup.k, &mut Rng::raw(9));
        let mut log = VaultLog::default();
        for i in 0..200 {
            let x = Entry { id: format!("id{i}"), host: format!("site{i}.org"), updated_at: 50, created_at: 50, ..e.clone() };
            assert!(log.add(&w.session.seal_entry(&w.public, &x, r).unwrap()));
        }
        w.session.reconcile(&w.public, &mut log, 100, r).unwrap();
        (w, log)
    };
    let (w, wl) = &own;
    let (wj, ws, wlj) = (w.json(), w.secret(), log_json(wl));
    let fresh = |reps: u64| {
        let code = up::with(&mut Rng::raw(1), || unsafe {
            vy_bench(30, reps, ws.as_ptr(), ws.len(), wj.as_ptr(), wj.len(), wlj.as_ptr(), wlj.len(), [].as_ptr(), 0, [].as_ptr(), 0)
        });
        assert_eq!((code, unsafe { blood_last_trap_code() }), (1, 0));
    };
    bench.row(
        "reconcile, 200 records, a new session",
        fresh,
        made(|| (again(), wl.clone()), |(u, mut l)| (u.reconcile(&w.public, &mut l, 100, &mut Rng::raw(1)).unwrap(), l, u)),
    );
    let rr = || Rng::raw(1);
    bench.row(
        "reconcile, 200 records, all read before",
        |n| blood(31, n, &rj, &[], &[]),
        made(|| real.clone(), |mut l| (v.session.reconcile(&v.public, &mut l, 100, &mut rr()).unwrap(), l)),
    );
    bench.row(
        "reconcile, and a save that waits",
        |n| blood(32, n, &rj, &sealed, &[]),
        made(|| held.clone(), |mut l| (v.session.reconcile(&v.public, &mut l, 100, &mut rr()).unwrap(), l)),
    );
    bench.row(
        "reconcile_copies, all read before",
        |n| blood(36, n, &rj, &sealed, &[]),
        made(|| held.clone(), |mut l| (v.session.reconcile_copies(&v.public, &mut l, 100, &mut rr()).unwrap(), l)),
    );
    let keep = |_: &Entry, _: &[Entry]| None;
    bench.row(
        "reconcile_merging, all read before",
        |n| blood(37, n, &rj, &sealed, b"id7"),
        made(|| held.clone(), |mut l| (v.session.reconcile_merging(&v.public, &mut l, 100, &mut rr(), Some(&Merge { id: "id7", merge: &keep })).unwrap(), l)),
    );
    for (op, name, how) in [
        (33, "resolve, Reject", Resolution::Reject),
        (34, "resolve, AddAsNew", Resolution::AddAsNew),
        (35, "resolve, Update", Resolution::Update { entry_id: "id7".into() }),
    ] {
        v.session.reconcile(&v.public, &mut held.clone(), 100, r).unwrap();
        bench.row(
            name,
            |n| blood(op, n, &rj, &sealed, b"id7"),
            made(|| held.clone(), |mut l| (v.session.resolve(&v.public, &mut l, &record, how.clone(), 101, &mut rr()).unwrap(), l)),
        );
    }
    println!("\nOver 1.00 by the median: {}", if bench.slow.is_empty() { "none".into() } else { bench.slow.join("; ") });
}
