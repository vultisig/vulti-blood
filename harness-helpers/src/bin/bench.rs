//! Start-up (from the spawn to the first answer) and peak memory of a helper:
//! median of 9, after one run that does not count.
//!   bench PROGRAM INPUT [ARG...]   INPUT: line | frame | none (until it ends) | a file to send first
use std::io::{Read, Write};
use std::os::unix::process::ExitStatusExt;
use std::process::Stdio;

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let dir = vb_helpers::scratch("b");
    let program = std::path::PathBuf::from(&a[0]);
    let input: Vec<u8> = match a[1].as_str() {
        "line" => b"{\"id\":1}\n".to_vec(),
        "frame" => b"\x02\0\0\0{}".to_vec(),
        "none" => vec![],
        file => std::fs::read(file).unwrap(),
    };
    let (mut ms, mut mib, mut foot) = (vec![], vec![], vec![]);
    for i in 0..10 {
        let mut c = vb_helpers::proc::command(&program, &dir, &dir.join("none.sock"));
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
        let footprint = vb_helpers::proc::footprint(child.id());
        drop(stdin);
        let mut status = 0;
        let mut u: libc::rusage = unsafe { std::mem::zeroed() };
        unsafe { libc::wait4(child.id() as i32, &mut status, 0, &mut u) };
        let status = std::process::ExitStatus::from_raw(status);
        assert!(status.success(), "{status:?}");
        if i > 0 {
            ms.push(took);
            mib.push(u.ru_maxrss as f64 / 1048576.0);
            foot.push(footprint);
        }
    }
    for v in [&mut ms, &mut mib, &mut foot] {
        v.sort_by(f64::total_cmp);
    }
    println!("{}: first answer {:.2} ms ({:.2} to {:.2}), peak resident {:.2} MiB, footprint {:.2} MiB", program.file_name().unwrap().to_string_lossy(), ms[4], ms[0], ms[8], mib[4], foot[4]);
    std::fs::remove_dir_all(dir).unwrap();
}
