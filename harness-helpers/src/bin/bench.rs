//! Start-up (from the spawn to the first answer) and peak memory of a helper:
//! median of 9, after one run that does not count.
//!   bench relays   the Blood relays beside the Rust `vulti-relay`, in turn: from
//!                  the spawn to the first answer, and a message there and back
//!   bench PROGRAM INPUT [ARG...]   INPUT: line | frame | none (until it ends) | a file to send first
use std::io::{Read, Write};
use std::os::unix::process::ExitStatusExt;
use std::process::Stdio;
use vb_helpers::{app::{Act, App}, bin, proc, scratch};

/// What `relays` compares: a Blood program, its arguments and vulti-relay's,
/// and whether it speaks lines (MCP) or frames (a browser's host).
const RELAYS: [(&str, &[&str], bool); 2] = [("blood-mcp", &["mcp"], true), ("blood-native_host", &[], false)];

struct Running {
    child: std::process::Child,
    lines: bool,
    room: Vec<u8>,
}

impl Running {
    fn start(program: &str, args: &[&str], lines: bool, dir: &std::path::Path) -> Running {
        let mut c = proc::command(&bin(program), dir, &dir.join("app.sock"));
        c.args(args).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::null());
        Running { child: c.spawn().unwrap(), lines, room: vec![0; 1 << 20] }
    }

    /// A message, and its whole answer read.
    fn ask(&mut self, message: &[u8]) -> usize {
        self.child.stdin.as_mut().unwrap().write_all(message).unwrap();
        let out = self.child.stdout.as_mut().unwrap();
        let mut n = 0;
        loop {
            let got = out.read(&mut self.room[n..]).unwrap();
            assert!(got > 0, "no answer");
            n += got;
            let whole = if self.lines {
                self.room[n - 1] == b'\n'
            } else {
                n >= 4 && n == 4 + u32::from_le_bytes(self.room[..4].try_into().unwrap()) as usize
            };
            if whole {
                return n;
            }
        }
    }

    fn end(mut self) {
        drop(self.child.stdin.take());
        assert!(self.child.wait().unwrap().success());
    }
}

fn message(lines: bool, id: usize, n: usize) -> Vec<u8> {
    let m = format!(r#"{{"jsonrpc":"2.0","id":{id},"method":"tools/call","params":{{"name":"x","a":"{}"}}}}"#, "a".repeat(n));
    if lines { (m + "\n").into_bytes() } else { [&(m.len() as u32).to_le_bytes()[..], m.as_bytes()].concat() }
}

fn relays() {
    let dir = scratch("r");
    // The answer is as long as what was asked.
    let mut app = App::with(&dir.join("app.sock"), |f| Act::Reply(f.to_vec()));
    app.start();
    println!("microseconds, median (fastest)\n| | Rust vulti-relay | Blood | ratio of medians (of fastest) |\n|---|---|---|---|");
    for (blood, args, lines) in RELAYS {
        let sides = [("vulti-relay", args), (blood, &[][..])];
        let row = |what: &str, mut t: [Vec<f64>; 2]| {
            t.iter_mut().for_each(|v| v.sort_by(f64::total_cmp));
            let [(rm, rf), (bm, bf)] = [0, 1].map(|i| (t[i][t[i].len() / 2], t[i][0]));
            println!("| {blood}: {what} | {rm:.1} ({rf:.1}) | {bm:.1} ({bf:.1}) | {:.2} ({:.2}) |", bm / rm, bf / rf);
        };
        let first = message(lines, 1, 10);
        let mut t = [vec![], vec![]];
        for _ in 0..201 {
            for (i, (program, args)) in sides.iter().enumerate() {
                let began = std::time::Instant::now();
                let mut r = Running::start(program, args, lines, &dir);
                r.ask(&first);
                t[i].push(began.elapsed().as_secs_f64() * 1e6);
                r.end();
            }
        }
        row("start to first answer", t);
        for (what, n, calls) in [("100 bytes there and back", 20, 200), ("10 KB", 10_000, 100), ("900 KB", 900_000, 5)] {
            let mut both = sides.map(|(program, args)| Running::start(program, args, lines, &dir));
            let mut t = [vec![], vec![]];
            for run in 0..64 {
                for (i, r) in both.iter_mut().enumerate() {
                    let began = std::time::Instant::now();
                    for id in 0..calls {
                        r.ask(&message(lines, id, n));
                    }
                    if run > 2 {
                        t[i].push(began.elapsed().as_secs_f64() * 1e6 / calls as f64);
                    }
                }
            }
            row(what, t);
            both.into_iter().for_each(Running::end);
        }
    }
    std::fs::remove_dir_all(dir).unwrap();
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a[0] == "relays" {
        return relays();
    }
    let dir = scratch("b");
    let program = std::path::PathBuf::from(&a[0]);
    let input: Vec<u8> = match a[1].as_str() {
        "line" => b"{\"id\":1}\n".to_vec(),
        "frame" => b"\x02\0\0\0{}".to_vec(),
        "none" => vec![],
        file => std::fs::read(file).unwrap(),
    };
    let (mut ms, mut mib, mut foot) = (vec![], vec![], vec![]);
    for i in 0..10 {
        let mut c = proc::command(&program, &dir, &dir.join("none.sock"));
        if let Ok(path) = std::env::var("VB_BENCH_PATH") {
            c.env("PATH", path);
        }
        c.args(&a[2..]).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::null());
        let began = std::time::Instant::now();
        let mut child = c.spawn().unwrap();
        let mut stdin = child.stdin.take().unwrap();
        stdin.write_all(&input).unwrap();
        let mut b = [0; 4096];
        let n = child.stdout.as_mut().unwrap().read(&mut b).unwrap();
        assert!(n > 0 || a[1] == "none", "no answer");
        let took = began.elapsed().as_secs_f64() * 1e3;
        // What Activity Monitor calls memory, while it runs.
        let footprint = proc::footprint(child.id());
        drop(stdin);
        let mut status = 0;
        let mut u: libc::rusage = unsafe { std::mem::zeroed() };
        unsafe { libc::wait4(child.id() as i32, &mut status, 0, &mut u) };
        let status = std::process::ExitStatus::from_raw(status);
        assert!(status.success(), "{status:?}");
        if i > 0 {
            ms.push(took);
            // Bytes on macOS, KiB on Linux.
            mib.push(u.ru_maxrss as f64 / if cfg!(target_os = "macos") { 1048576.0 } else { 1024.0 });
            foot.push(footprint);
        }
    }
    for v in [&mut ms, &mut mib, &mut foot] {
        v.sort_by(f64::total_cmp);
    }
    println!("{}: first answer {:.2} ms ({:.2} to {:.2}), peak resident {:.2} MiB, footprint {:.2} MiB", program.file_name().unwrap().to_string_lossy(), ms[4], ms[0], ms[8], mib[4], foot[4]);
    std::fs::remove_dir_all(dir).unwrap();
}
