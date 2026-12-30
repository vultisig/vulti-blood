//! Start-up, memory and time a call takes, of the Blood agent and of the core's.
//! Both have the same vault in memory and the core's own rules of sites and
//! health; only the tools differ, and for Blood the seam to the core as well.
use std::time::Instant;
use vb_agent_blood::{book::{Book, Vault}, core::Core, oracle::{Oracle, Said, Went}, run, wire::Fields, Host};
use vulti_core::vault::Entry;

const NOW: u64 = 1_700_000_000_000;

fn book(n: usize) -> Book {
    let entry = |i: usize| Entry {
        id: format!("e{i:031}"), host: format!("site{i}.example"), username: "me".into(), password: format!("pass-{i}-word-{}", i * 7919), notes: "2FA by text".into(),
        updated_at: 1_690_000_000, ..Entry::default()
    };
    let mut b = Book { vaults: vec![Vault { name: "A".into(), session: 0, entries: (0..n).map(entry).collect(), waiting: vec![], last: 0 }], ..Book::default() };
    b.unlock(0);
    b
}

fn ids(n: usize) -> Vec<String> {
    (0..n).map(|i| format!("e{i:031}")).collect()
}

fn tool(name: &str, args: &str) -> String {
    format!(r#"{{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{{"name":"{name}","arguments":{args}}}}}"#)
}

/// What is sent, after the access.
fn work(what: &str, i: usize) -> String {
    match what {
        "init" => r#"{"id":1,"method":"initialize"}"#.into(),
        "tools/list" => r#"{"id":1,"method":"tools/list"}"#.into(),
        "note" => tool("vulti_note", &format!(r#"{{"login_id":"e{:031}","replace":"n{i}","was":"{}"}}"#, 0, if i == 0 { "2FA by text".into() } else { format!("n{}", i - 1) })),
        _ => tool("vulti_list_logins", "{}"),
    }
}

struct Blood {
    core: Core,
    what: String,
    logins: usize,
    calls: usize,
    at: usize,
    began: Instant,
}

impl Host for Blood {
    fn call(&mut self, name: &str, a: &[&[u8]]) -> Vec<u8> {
        if name != "desk.next" {
            return self.core.call(name, a);
        }
        self.at += 1;
        let i = self.at;
        if i > 3 {
            assert!(a[0] == b"reply" && !a[1].windows(14).any(|w| w == b"\"isError\":true"), "an answer");
        }
        match i {
            1 => Fields::of("message").add(tool("vulti_request_access", r#"{"reason":"x"}"#)).num(NOW).0,
            2 => Fields::of("answer").num(1).add(ids(self.logins).iter().fold(Fields::of("ok").num(30), Fields::add).0).num(NOW).0,
            _ if i - 3 < self.calls => {
                if i == 3 {
                    self.began = Instant::now();
                }
                Fields::of("message").add(work(&self.what, i - 3)).num(NOW).0
            }
            _ => {
                println!("{:.4}", self.began.elapsed().as_secs_f64() * 1e6 / self.calls as f64);
                Fields::of("stop").0
            }
        }
    }
}

fn one(side: &str, what: &str, logins: usize, calls: usize) {
    if side == "blood" {
        let mut core = Core::default();
        core.book = book(logins);
        return run(Box::new(Blood { core, what: what.into(), logins, calls, at: 0, began: Instant::now() })).unwrap();
    }
    let mut o = Oracle::new(book(logins), NOW);
    let send = |o: &mut Oracle, s: String| o.begin(o.tools.frame(s.as_bytes()));
    send(&mut o, tool("vulti_request_access", r#"{"reason":"x"}"#));
    o.answer(0, &Said::Choice(ids(logins), 30));
    let began = Instant::now();
    for i in 0..calls {
        let Went::Reply(r) = send(&mut o, work(what, i)) else { panic!("an answer") };
        assert!(!r.windows(14).any(|w| w == b"\"isError\":true"));
    }
    println!("{:.4}", began.elapsed().as_secs_f64() * 1e6 / calls as f64);
}

/// This program, to be run again so that its last line on stderr tells the most
/// memory it had: its footprint on macOS, what was resident on Linux.
fn timed() -> std::process::Command {
    let me = std::env::current_exe().unwrap();
    if !cfg!(target_os = "macos") {
        return std::process::Command::new(me);
    }
    let mut c = std::process::Command::new("/usr/bin/time");
    c.arg("-l").arg(me);
    c
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a.len() == 4 {
        one(&a[0], &a[1], a[2].parse().unwrap(), a[3].parse().unwrap());
        if let Some(l) = std::fs::read_to_string("/proc/self/status").ok().as_ref().and_then(|s| s.lines().find(|l| l.starts_with("VmHWM:"))) {
            let kib: u64 = l.split_whitespace().nth(1).unwrap().parse().unwrap();
            eprintln!("{} peak memory footprint", kib * 1024);
        }
        return;
    }
    let median = |mut v: Vec<f64>| {
        v.sort_by(f64::total_cmp);
        (v[v.len() / 2], v[0], v[v.len() - 1])
    };
    for (what, logins, calls) in [("init", 1, 1), ("init", 1, 20_000), ("tools/list", 1, 5_000), ("list", 1, 5_000), ("list", 300, 200), ("note", 300, 300)] {
        // In turn, as a machine that changes its speed then does so for both.
        let mut all: [[Vec<f64>; 3]; 2] = Default::default();
        for i in 0..22 {
            for (side, [whole, each, peak]) in ["blood", "rust"].into_iter().zip(&mut all) {
                let t = Instant::now();
                let out = timed().args([side, what, &logins.to_string(), &calls.to_string()]).output().unwrap();
                assert!(out.status.success());
                if i == 0 {
                    continue;
                }
                whole.push(t.elapsed().as_secs_f64() * 1e3);
                each.push(String::from_utf8_lossy(&out.stdout).trim().parse().unwrap());
                let err = String::from_utf8_lossy(&out.stderr).into_owned();
                let line = err.lines().find(|l| l.contains("peak memory footprint")).unwrap();
                peak.push(line.split_whitespace().next().unwrap().parse::<f64>().unwrap() / 1048576.0);
            }
        }
        let all = all.map(|side| side.map(median));
        for (side, [w, e, p]) in ["blood", "rust"].into_iter().zip(all) {
            println!("{what:<10} {logins:>3} logins x{calls:<6} {side:<5} a call {:>9.2} us ({:.2} to {:.2})  program {:>7.2} ms  peak {:.2} MiB", e.0, e.1, e.2, w.0, p.0);
        }
        println!("{:>30} blood / rust, a call: {:.2} of the medians, {:.2} of the fastest", "", all[0][1].0 / all[1][1].0, all[0][1].1 / all[1][1].1);
    }
}
