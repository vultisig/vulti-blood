//! diff [sessions] [threads] [seed]: random sessions through both.
//! WILD=1: every other message broken somewhere.
//! diff again <session>: one, by the number a report gave.
use vb_agent_blood::{drive::{drive, Tally}, gen::Gen};

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let n = |i: usize, d: u64| a.get(i).and_then(|s| s.strip_prefix("0x").map_or(s.parse().ok(), |h| u64::from_str_radix(h, 16).ok())).unwrap_or(d);
    let mut all = Tally::default();
    if a.first().is_some_and(|a| a == "again") {
        all = drive(Gen::again(n(1, 0)), 1).unwrap_or_else(|e| panic!("{e}"));
    } else {
        let (sessions, threads, seed) = (n(0, 1000), n(1, 4), n(2, 1));
        let runs: Vec<_> = (0..threads)
            .map(|t| {
                let mut gen = Gen::new(seed.wrapping_mul(1_000_003).wrapping_add(t));
                gen.wild = std::env::var_os("WILD").is_some();
                let work = move || drive(gen, sessions / threads + (t < sessions % threads) as u64);
                std::thread::Builder::new().stack_size(64 << 20).spawn(work).unwrap()
            })
            .collect();
        for r in runs {
            match r.join().expect("a thread") {
                Ok(t) => all.add(t),
                Err(e) => all.mismatches.push(e),
            }
        }
    }
    for m in all.mismatches.iter().take(4) {
        println!("---- {m}\n");
    }
    println!("sessions {}  steps {}  messages {}  pages {} ({} filled)  steps while a call waited {}", all.sessions, all.steps, all.messages, all.pages, all.fills, all.between);
    println!("questions {:?}\ncalls of the core by Blood {}  passwords looked for {}", all.questions, all.core_calls, all.secrets_looked_for);
    let (ok, no) = all.tools.values().fold((0, 0), |s, t| (s.0 + t.0, s.1 + t.1));
    println!("tool calls answered {} ({ok} done, {no} refused), {} different refusals", ok + no, all.said.len());
    for (k, (ok, no)) in &all.tools {
        println!("  {k:<26} done {ok:>8}  refused {no:>8}");
    }
    if std::env::var_os("SAID").is_some() {
        all.said.iter().for_each(|s| println!("  {}", s.chars().take(150).collect::<String>()));
    }
    println!("MISMATCHES {}", all.mismatches.len());
    std::process::exit(!all.mismatches.is_empty() as i32);
}
