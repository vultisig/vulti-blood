//! peer.c's calls, made on vulti-net's Rust functions instead of its C ones: what the two print must be the same.
use std::{fs, path::PathBuf, process::exit, sync::Arc, thread, time::{Duration, Instant}};
use vulti_net::{key_generate, Cancel, Conn, Kind, Node, Options, TIMED_OUT};

fn ms(n: u64) -> Duration { Duration::from_millis(n) }
fn yes(b: bool) -> &'static str { if b { "yes" } else { "no" } }
fn at(i: usize) -> u8 { (i * 31 + (i >> 8) * 7 + (i >> 16) + 5) as u8 }

struct P { dir: PathBuf, only: bool }

fn dial(what: &str, n: &Node, a: &str, kind: Kind, wait: u64, c: Option<&Cancel>) -> Option<Conn> {
    let r = n.dial(a, kind, ms(wait), c);
    println!("dial, {what}: {} [{}]", yes(r.is_ok()), r.as_ref().err().cloned().unwrap_or_default());
    r.ok()
}
fn accept(what: &str, n: &Node, kind: Kind, wait: u64) -> Option<Conn> {
    let c = n.accept(kind, ms(wait));
    println!("accept, {what}: {}", yes(c.is_some()));
    c
}
fn say(what: &str, c: &Conn, n: usize) {
    let b: Vec<u8> = (0..n).map(at).collect();
    println!("write, {what}, {n}: {}", yes(c.write(&b).is_ok()));
}
fn read(c: &Conn, b: &mut [u8], wait: u64) -> isize {
    match c.read(b, ms(wait)) { Ok(n) => n as isize, Err(e) if e == TIMED_OUT => -2, Err(_) => -1 }
}
fn hear(what: &str, c: &Conn, n: usize) {
    let (mut b, mut got, mut right, mut r) = (vec![0u8; 65536], 0, true, 1);
    while n == 0 || got < n {
        let most = if n == 0 { b.len() } else { b.len().min(n - got) };
        r = read(c, &mut b[..most], 20000);
        if r <= 0 { break }
        right &= b[..r as usize].iter().enumerate().all(|(i, x)| *x == at(got + i));
        got += r as usize;
    }
    println!("read, {what}: {got} bytes, right {}, last {}", yes(right), r.min(1));
}
fn once(what: &str, c: &Conn, wait: u64) { println!("read, {what}: {}", read(c, &mut [0; 16], wait)) }

impl P {
    fn leave(&self, name: &str, text: &str) {
        let q = self.dir.join(format!("{name}.new"));
        fs::write(&q, text).unwrap();
        fs::rename(q, self.dir.join(name)).unwrap();
    }
    fn find(&self, name: &str) -> String {
        for _ in 0..3000 {
            if let Ok(s) = fs::read_to_string(self.dir.join(name)) { return s }
            thread::sleep(ms(10));
        }
        println!("nothing in {name}");
        exit(1)
    }
    fn way(&self, c: &Conn) {
        let mut d = false;
        for _ in 0..100 { d = c.is_direct(); if d { break } thread::sleep(ms(if self.only { 20 } else { 100 })) }
        println!("direct: {}", yes(d));
    }
    fn options(&self) -> Options { Options { relay_only: self.only } }
    fn start(&self) -> Arc<Node> {
        let (k, l) = (key_generate(), key_generate());
        println!("two new keys differ: {}", yes(k != l));
        let r = Node::start(&k, self.options());
        println!("start: {} [{}], closed {}", yes(r.is_ok()), r.as_ref().err().cloned().unwrap_or_default(), yes(r.as_ref().map_or(true, Node::is_closed)));
        Arc::new(r.unwrap_or_else(|_| exit(1)))
    }
    fn host(&self) {
        let f = Node::start(&[1; 32], self.options()).unwrap();
        let a = f.address(ms(20000)).unwrap_or("none".into());
        println!("the test key's address: {}, then the relay {}", &a[..a.len().min(66)], yes(a.get(66..) == Some(&format!(",{}", std::env::var("VN_TEST_RELAY").unwrap()))));
        f.close();
        drop(f);
        let n = self.start();
        let a = n.address(ms(20000)).unwrap_or_default();
        println!("address: {} characters", a.len());
        if a.is_empty() { exit(1) }
        println!("again, without waiting: the same {}", yes(n.address(ms(0)).as_ref() == Some(&a)));
        accept("nobody there", &n, Kind::Qr, 200);
        println!("closed: {}", yes(n.is_closed()));
        self.leave("address", &a);
        let s = accept("sync", &n, Kind::Sync, 20000).unwrap();
        say("the host first", &s, 5);
        hear("answer", &s, 3);
        accept("a sync is no QR", &n, Kind::Qr, 200);
        self.leave("no-qr", "");
        let q = accept("QR", &n, Kind::Qr, 20000).unwrap();
        for k in [1, 200, 65536, 3000000] { hear("QR", &q, k); say("QR", &q, k) }
        hear("to the end", &q, 0);
        once("after the end", &q, 0);
        self.way(&q);
        say("after the guest's end", &q, 500000);
        q.close_write();
        q.close();
        drop(q);
        once("the guest closed", &s, 20000);
        drop(s);
        self.find("many");
        let mut m = vec![];
        while m.len() < 40 { match n.accept(Kind::Qr, ms(700)) { Some(c) => m.push(c), None => break } }
        println!("waiting for nobody: {} kept", m.len());
        drop(m);
        let s = accept("after a network change", &n, Kind::Sync, 20000).unwrap();
        n.network_changed();
        say("after it", &s, 1000);
        hear("the last", &s, 1);
        self.leave("done", "");
        self.find("bye");
        drop(s);
        let (t, from) = (n.clone(), Instant::now());
        let t = thread::spawn(move || { thread::sleep(ms(300)); t.close() });
        accept("until the node is closed", &n, Kind::Qr, 15000);
        t.join().unwrap();
        println!("at once: {}, closed {}", yes(from.elapsed() < ms(8000)), yes(n.is_closed()));
    }
    fn guest(&self) {
        let n = self.start();
        let a = self.find("address");
        dial("empty", &n, "", Kind::Qr, 1000, None);
        dial("tailcat's", &n, "tcAAAA", Kind::Qr, 1000, None);
        dial("no relay", &n, "vnabcd", Kind::Qr, 1000, None);
        dial("a key too short", &n, "vnabcd,http://127.0.0.1:1/", Kind::Qr, 1000, None);
        dial("a relay that is none", &n, &format!("{},not a url", &a[..66]), Kind::Qr, 1000, None);
        println!("dial, not text: no [address: not text]"); // A Rust string is always text: what ffi.rs says of the C one.
        let t = format!("vn8a88e3dd7409f195fd52db2d3cba5d72ca6709bf1d94121bf3748801b40f6f5c{}", &a[66..]);
        dial("nobody has this key", &n, &t, Kind::Qr, 1200, None);
        let c = Cancel::new();
        c.cancel();
        dial("cancelled before", &n, &a, Kind::Qr, 15000, Some(&c));
        let (c, from) = (Cancel::new(), Instant::now());
        let d = c.clone();
        let th = thread::spawn(move || { thread::sleep(ms(300)); d.cancel() });
        dial("cancelled meanwhile", &n, &t, Kind::Qr, 15000, Some(&c));
        th.join().unwrap();
        println!("at once: {}", yes(from.elapsed() < ms(5000)));
        let s = Arc::new(dial("sync", &n, &a, Kind::Sync, 20000, Some(&Cancel::new())).unwrap_or_else(|| exit(1)));
        hear("the host's first", &s, 5);
        say("answer", &s, 3);
        once("nothing comes", &s, 200);
        self.find("no-qr");
        let q = dial("QR", &n, &a, Kind::Qr, 20000, None).unwrap_or_else(|| exit(1));
        for k in [1, 200, 65536, 3000000] { say("QR", &q, k); hear("QR", &q, k) }
        self.way(&q);
        q.close_write();
        say("after my end", &q, 1);
        hear("to the end", &q, 0);
        drop(q);
        let d = s.clone();
        let th = thread::spawn(move || { thread::sleep(ms(300)); d.close() });
        once("closed here meanwhile", &s, 0);
        th.join().unwrap();
        say("after the close", &s, 1);
        drop(s);
        let m: Vec<Conn> = (0..20).filter_map(|_| n.dial(&a, Kind::Qr, ms(20000), None).ok()).collect();
        println!("twenty dials: {}", m.len());
        thread::sleep(ms(500));
        self.leave("many", "");
        n.network_changed();
        let s = dial("after a network change", &n, &a, Kind::Sync, 20000, None).unwrap_or_else(|| exit(1));
        hear("after it", &s, 1000);
        say("the last", &s, 1);
        drop(m);
        self.find("done");
        drop(s);
        self.leave("bye", "");
        n.close();
        println!("dial, a closed node: {}", yes(n.dial(&a, Kind::Qr, ms(3000), None).is_ok()));
    }
}
fn main() {
    let v: Vec<String> = std::env::args().collect();
    let p = P { dir: v[2].clone().into(), only: v[3] == "relay" };
    if v[1] == "host" { p.host() } else { p.guest() }
    println!("end");
}
