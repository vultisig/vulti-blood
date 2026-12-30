//! A helper as a child process: its own environment, stdin fed in pieces,
//! stdout read as it comes.
use std::io::{Read, Write};
use std::path::Path;
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

type Shared = Arc<(Mutex<(Vec<u8>, bool)>, Condvar)>;

pub struct Helper {
    program: std::ffi::OsString,
    child: Child,
    stdin: Option<ChildStdin>,
    out: Shared,
    reader: Option<JoinHandle<()>>,
}

#[derive(Debug, Clone, PartialEq)]
pub struct Ended {
    pub out: Vec<u8>,
    pub code: Option<i32>,
}

/// `program` with only `env`; home is `dir`/home. `socket` is given under both
/// names a helper may read.
pub fn command(program: &Path, dir: &Path, socket: &Path) -> Command {
    assert!(socket.starts_with(dir), "the socket is the run's own");
    let mut c = Command::new(program);
    c.env_clear()
        .env("HOME", dir.join("home"))
        .env("CFFIXED_USER_HOME", dir.join("home"))
        .env("TMPDIR", dir)
        .env("VULTI_AGENT_SOCKET", socket)
        .env("VULTI_BROWSER_SOCKET", socket)
        .current_dir(dir);
    c
}

impl Helper {
    pub fn start(c: &mut Command) -> Helper {
        let mut child = c.stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::inherit()).spawn().expect("the helper starts");
        let mut from = child.stdout.take().unwrap();
        let out: Shared = Default::default();
        let to = out.clone();
        let reader = std::thread::spawn(move || {
            let mut buf = vec![0; 1 << 16];
            loop {
                let n = from.read(&mut buf).unwrap_or(0);
                let Ok(mut o) = to.0.lock() else { return };
                o.0.extend_from_slice(&buf[..n]);
                o.1 = n == 0;
                to.1.notify_all();
                if n == 0 {
                    return;
                }
            }
        });
        Helper { program: c.get_program().into(), stdin: child.stdin.take(), child, out, reader: Some(reader) }
    }
    pub fn pid(&self) -> u32 {
        self.child.id()
    }
    /// False when the helper no longer reads.
    pub fn send(&mut self, bytes: &[u8]) -> bool {
        self.stdin.as_mut().unwrap().write_all(bytes).is_ok()
    }
    /// Waits until `text` is in what came out from `from` on; panics after 25 s.
    pub fn wait_for(&self, text: &[u8], from: usize) -> usize {
        self.wait(|o| o.len() >= from && o[from..].windows(text.len()).any(|w| w == text), &String::from_utf8_lossy(text))
    }
    /// Whether `text` is in what came out from `from` on within `ms`.
    pub fn came(&self, text: &[u8], from: usize, ms: u64) -> bool {
        let end = Instant::now() + Duration::from_millis(ms);
        let mut o = self.out.0.lock().unwrap();
        loop {
            if o.0.len() >= from && o.0[from..].windows(text.len()).any(|w| w == text) {
                return true;
            }
            let Some(left) = end.checked_duration_since(Instant::now()) else { return false };
            o = self.out.1.wait_timeout(o, left).unwrap().0;
        }
    }
    pub fn wait_len(&self, n: usize) -> usize {
        self.wait(|o| o.len() >= n, "length")
    }
    fn wait(&self, done: impl Fn(&[u8]) -> bool, what: &str) -> usize {
        let end = Instant::now() + Duration::from_secs(25);
        let mut o = self.out.0.lock().unwrap();
        loop {
            if done(&o.0) {
                return o.0.len();
            }
            assert!(!o.1, "the helper ended before {what:?}");
            let left = end.checked_duration_since(Instant::now()).unwrap_or_else(|| {
                let tail = o.0.len().saturating_sub(600);
                panic!("no {what:?} from {:?} in 25 s; the last of {} bytes: {}", self.program, o.0.len(), String::from_utf8_lossy(&o.0[tail..]))
            });
            o = self.out.1.wait_timeout(o, left).unwrap().0;
        }
    }
    pub fn wait_out(&self, done: impl Fn(&[u8]) -> bool, what: &str) {
        self.wait(done, what);
    }
    pub fn out_from(&self, at: usize) -> Vec<u8> {
        self.out.0.lock().unwrap().0[at..].to_vec()
    }
    pub fn out_len(&self) -> usize {
        self.out.0.lock().unwrap().0.len()
    }
    /// Closes stdin and waits for the end; a helper that hangs is killed and that panics.
    pub fn end(mut self) -> Ended {
        drop(self.stdin.take());
        let end = Instant::now() + Duration::from_secs(20);
        let status = loop {
            if let Some(s) = self.child.try_wait().unwrap() {
                break s;
            }
            assert!(Instant::now() < end, "the helper does not end at EOF");
            std::thread::sleep(Duration::from_micros(300));
        };
        self.reader.take().unwrap().join().unwrap();
        let out = std::mem::take(&mut self.out.0.lock().unwrap().0);
        Ended { out, code: status.code() }
    }
}

impl Drop for Helper {
    /// No helper outlives its run, whatever failed.
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

/// What Activity Monitor calls a process's memory, in MiB.
#[cfg(target_os = "macos")]
pub fn footprint(pid: u32) -> f64 {
    let mut i: libc::rusage_info_v2 = unsafe { std::mem::zeroed() };
    let r = unsafe { libc::proc_pid_rusage(pid as i32, libc::RUSAGE_INFO_V2, &mut i as *mut _ as *mut libc::rusage_info_t) };
    if r == 0 { i.ri_phys_footprint as f64 / 1048576.0 } else { f64::NAN }
}

/// Linux has no such number. The nearest: the memory the process has written
/// itself, held or swapped out. Not to be set beside the Mac's.
#[cfg(target_os = "linux")]
pub fn footprint(pid: u32) -> f64 {
    let Ok(s) = std::fs::read_to_string(format!("/proc/{pid}/smaps_rollup")) else { return f64::NAN };
    let kib = |name: &str| s.lines().find_map(|l| l.strip_prefix(name)?.trim().strip_suffix("kB")?.trim().parse::<f64>().ok());
    match (kib("Anonymous:"), kib("Swap:")) {
        (Some(a), Some(b)) => (a + b) / 1024.0,
        _ => f64::NAN,
    }
}
