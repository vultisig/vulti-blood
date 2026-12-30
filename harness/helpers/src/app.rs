//! A fake Vulti app at a Unix socket: takes frames and answers each by a rule
//! that depends only on the frame, so both helpers meet the same app.
use crate::hash;
use std::io::{Read, Write};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::JoinHandle;

pub const MAX: usize = 1 << 20;

/// The seed of an app that answers everything with an empty frame.
pub const QUIET: u64 = u64::MAX;

/// What the app does with one frame.
#[derive(Clone, Debug, PartialEq)]
pub enum Act {
    Reply(Vec<u8>),
    /// The reply in pieces of this size, the thread giving way between them.
    Slowly(Vec<u8>, usize),
    Close,
    /// A header that claims this much, then this many bytes, then closed.
    Broken(u32, usize),
    /// This, with a header that claims a little more, then closed.
    CutShort(Vec<u8>),
    /// Part of the header only.
    HeaderPart(usize),
}

/// The rule: seeded, but for frames that hold `sync-`, which are echoed.
pub fn act(seed: u64, frame: &[u8]) -> Act {
    if seed == QUIET {
        return Act::Reply(vec![]);
    }
    let h = hash(seed, frame);
    let mut r = vb_kit::Rng::new(h);
    if frame.windows(5).any(|w| w == b"sync-") {
        return Act::Reply([b"{\"echo\":", frame, b"}"].concat());
    }
    match r.below(20) {
        0 => Act::Close,
        1 => Act::Broken(1000, r.below(1000) as usize),
        2 => Act::Broken([MAX as u32 + 1, u32::MAX, 0x7fff_ffff][r.below(3) as usize], 0),
        3 => Act::HeaderPart(r.below(4) as usize),
        4..=6 => Act::Reply(vec![]),
        7..=9 => {
            let n = 1 + r.below(300) as usize;
            Act::Slowly(reply(&mut r, n), 1 + r.below(7) as usize)
        }
        10 => Act::Reply(reply(&mut r, MAX - (h % 3) as usize)),
        11 => {
            let n = r.below(200_000) as usize;
            Act::Slowly(reply(&mut r, n), 9001)
        }
        _ => {
            let n = r.below(600) as usize;
            Act::Reply(reply(&mut r, n))
        }
    }
}

/// Any bytes at all but a line break: a relay does not look at them.
fn reply(r: &mut vb_kit::Rng, n: usize) -> Vec<u8> {
    let mut v = r.bytes(n);
    v.iter_mut().filter(|b| **b == b'\n').for_each(|b| *b = b'.');
    v
}

#[derive(Default)]
pub struct Seen {
    /// Every byte of each connection.
    pub connections: Vec<Vec<u8>>,
}

type Rule = Arc<dyn Fn(&[u8]) -> Act + Send + Sync>;

pub struct App {
    path: PathBuf,
    rule: Rule,
    seen: Arc<Mutex<Seen>>,
    up: Option<(Arc<AtomicBool>, JoinHandle<()>)>,
}

impl App {
    pub fn new(path: &Path, seed: u64) -> App {
        App::with(path, move |frame| act(seed, frame))
    }
    pub fn with(path: &Path, rule: impl Fn(&[u8]) -> Act + Send + Sync + 'static) -> App {
        App { path: path.into(), rule: Arc::new(rule), seen: Default::default(), up: None }
    }
    pub fn start(&mut self) {
        assert!(self.up.is_none());
        let listener = UnixListener::bind(&self.path).expect("the fake app's socket");
        let stop = Arc::new(AtomicBool::new(false));
        let (halt, seen, rule) = (stop.clone(), self.seen.clone(), self.rule.clone());
        let t = std::thread::spawn(move || {
            let mut open = Vec::new();
            loop {
                let (s, _) = listener.accept().expect("accept");
                if halt.load(Ordering::SeqCst) {
                    break;
                }
                let i = {
                    let mut all = seen.lock().unwrap();
                    all.connections.push(vec![]);
                    all.connections.len() - 1
                };
                let (seen, rule) = (seen.clone(), rule.clone());
                // The connection ends by being closed, not by a shutdown with the
                // descriptor kept: on macOS a shutdown right after a write can
                // leave the other end's read waiting for ever.
                let s = Arc::new(s);
                let kept = Arc::downgrade(&s);
                open.push((kept, std::thread::spawn(move || serve(&s, i, seen, rule))));
            }
            drop(listener);
            for (s, t) in open {
                if let Some(s) = s.upgrade() {
                    let _ = s.shutdown(std::net::Shutdown::Both);
                }
                t.join().unwrap();
            }
        });
        self.up = Some((stop, t));
    }
    /// The app quits: its socket first, then what it had open.
    pub fn stop(&mut self) {
        if let Some((stop, t)) = self.up.take() {
            stop.store(true, Ordering::SeqCst);
            let _ = UnixStream::connect(&self.path);
            t.join().unwrap();
            let _ = std::fs::remove_file(&self.path);
        }
    }
    pub fn finish(mut self) -> Vec<Vec<u8>> {
        self.stop();
        std::mem::take(&mut self.seen.lock().unwrap().connections)
    }
}

impl Drop for App {
    fn drop(&mut self) {
        self.stop();
    }
}

fn serve(mut s: &UnixStream, i: usize, seen: Arc<Mutex<Seen>>, rule: Rule) {
    loop {
        let mut head = [0u8; 4];
        if s.read_exact(&mut head).is_err() {
            return;
        }
        let n = u32::from_le_bytes(head) as usize;
        let mut body = vec![0; n.min(MAX + 1)];
        let whole = s.read_exact(&mut body).is_ok();
        {
            let mut all = seen.lock().unwrap();
            let c = &mut all.connections[i];
            c.extend_from_slice(&head);
            c.extend_from_slice(&body);
            if !whole {
                c.extend_from_slice(b"<cut>");
                return;
            }
        }
        let framed = |b: &[u8]| [&(b.len() as u32).to_le_bytes()[..], b].concat();
        let sent = match rule(&body) {
            Act::Reply(b) => s.write_all(&framed(&b)).is_ok(),
            Act::Slowly(b, step) => framed(&b).chunks(step).all(|p| {
                std::thread::yield_now();
                s.write_all(p).is_ok()
            }),
            Act::Close => false,
            Act::Broken(claims, n) => {
                let _ = s.write_all(&[&claims.to_le_bytes()[..], &vec![b'x'; n]].concat());
                false
            }
            Act::CutShort(b) => {
                let _ = s.write_all(&[&(b.len() as u32 + 9).to_le_bytes()[..], &b].concat());
                false
            }
            Act::HeaderPart(n) => {
                let _ = s.write_all(&vec![1; n]);
                false
            }
        };
        if !sent {
            return;
        }
    }
}
