//! The SSH agent library in Blood against vulti-core's ssh.rs (as hardened on
//! harden-quick) and the reply rule of apple/Shared/Core/SshAgent.swift.
//!   ssh cases | fuzz N SEED | chars | e2e | vectors [write] | serve SOCKET | speed
//! Keys are made here, in memory, for the run; `vh_ssh_*` is the core the
//! library asks (seam/helpers_ssh.h).
#[cfg(not(blood_ssh))]
fn main() {
    panic!("built without the Blood library: harness/helpers/build.sh");
}
#[cfg(blood_ssh)]
fn main() {
    run::main()
}

#[cfg(blood_ssh)]
mod run {
    use ed25519_dalek::Signer as _;
    use sha2::Digest;
    use std::cell::RefCell;
    use std::io::{Read, Write};
    use std::os::fd::IntoRawFd;
    use std::os::unix::net::{UnixListener, UnixStream};
    use std::path::Path;
    use std::process::Command;
    use std::sync::{Mutex, OnceLock};
    use vb_helpers::scratch;
    use vb_kit::Rng;
    use vulti_core::ssh::{self, AgentRequest, Signable, SshUse};

    // ---------------------------------------------------- the library

    extern "C" {
        fn vb_ssh_body_length(a: *const u8, n: usize) -> i32;
        fn vb_ssh_request(a: *const u8, n: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_reply(a: *const u8, n: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_signable(a: *const u8, n: usize, b: *const u8, m: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_key_line(a: *const u8, n: usize, b: *const u8, m: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_key_line_blob(a: *const u8, n: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_fingerprint(a: *const u8, n: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_blob(k: u32, a: *const u8, n: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_signature(k: u32, a: *const u8, n: usize, o: *mut u8, c: usize) -> i32;
        fn vb_ssh_serve(fd: i32) -> i32;
        fn blood_last_trap_msg() -> *const std::ffi::c_char;
    }

    /// Something Blood returned 0 for: a trap.
    #[derive(Debug, PartialEq, Clone)]
    enum Got {
        Bytes(Vec<u8>),
        None,
        Trap,
    }
    fn got(f: impl Fn(*mut u8, usize) -> i32) -> Got {
        thread_local!(static ROOM: RefCell<Vec<u8>> = RefCell::new(vec![0; 1 << 20]));
        ROOM.with_borrow_mut(|room| match f(room.as_mut_ptr(), room.len()) {
            0 => Got::Trap,
            -1 => Got::None,
            n if n > 0 => Got::Bytes(room[..n as usize].to_vec()),
            n => panic!("the library gave {n}"),
        })
    }
    fn one(f: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32, a: &[u8]) -> Got {
        got(|o, c| unsafe { f(a.as_ptr(), a.len(), o, c) })
    }
    fn two(f: unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32, a: &[u8], b: &[u8]) -> Got {
        got(|o, c| unsafe { f(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, c) })
    }
    fn kind(f: unsafe extern "C" fn(u32, *const u8, usize, *mut u8, usize) -> i32, k: u32, a: &[u8]) -> Got {
        got(|o, c| unsafe { f(k, a.as_ptr(), a.len(), o, c) })
    }

    // ---------------------------------------------------- the core it asks

    struct Keys {
        ed: ed25519_dalek::SigningKey,
        ec: p256::ecdsa::SigningKey,
        blobs: [Vec<u8>; 2],
        names: [String; 2],
    }
    static KEYS: OnceLock<Keys> = OnceLock::new();
    /// What was asked to be signed, as the user would be shown it.
    static ASKED: Mutex<Vec<Vec<u8>>> = Mutex::new(Vec::new());
    /// Signs unless the data's hash says that the user declines (never in e2e).
    static DECLINES: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

    fn put(out: &mut Vec<u8>, s: &[u8]) {
        out.extend_from_slice(&(s.len() as u32).to_be_bytes());
        out.extend_from_slice(s);
    }

    fn keys() -> &'static Keys {
        KEYS.get_or_init(|| {
            let mut r = [0u8; 32];
            std::fs::File::open("/dev/urandom").unwrap().read_exact(&mut r).unwrap();
            let ed = ed25519_dalek::SigningKey::from_bytes(&r);
            std::fs::File::open("/dev/urandom").unwrap().read_exact(&mut r).unwrap();
            r[0] &= 0x7f;
            let ec = p256::ecdsa::SigningKey::from_slice(&r).unwrap();
            let point = ec.verifying_key().to_sec1_point(false);
            Keys {
                blobs: [ssh::ed25519_blob(ed.verifying_key().as_bytes()), ssh::ecdsa_p256_blob(point.as_bytes()).unwrap()],
                ed,
                ec,
                names: ["two devices\n".into(), " this\u{7} Mac ".into()],
            }
        })
    }

    /// 64 bytes, or none when declined.
    fn sign(blob: &[u8], data: &[u8]) -> Option<[u8; 64]> {
        let k = keys();
        if DECLINES.load(std::sync::atomic::Ordering::Relaxed) && vb_helpers::hash(3, data) % 4 == 0 {
            return None;
        }
        if blob == k.blobs[0] {
            return Some(k.ed.sign(data).to_bytes());
        }
        assert_eq!(blob, k.blobs[1]);
        let s: p256::ecdsa::Signature = p256::ecdsa::signature::Signer::sign(&k.ec, data);
        Some(s.to_bytes().into())
    }

    unsafe fn slice<'a>(p: *const u8, n: usize) -> &'a [u8] {
        if n == 0 { &[] } else { std::slice::from_raw_parts(p, n) }
    }
    unsafe fn give(b: &[u8], out: *mut u8, cap: usize) -> i64 {
        if b.len() > cap {
            return -2;
        }
        std::ptr::copy_nonoverlapping(b.as_ptr(), out, b.len());
        b.len() as i64
    }
    #[no_mangle]
    unsafe extern "C" fn vh_ssh_keys(out: *mut u8, cap: usize) -> i64 {
        let k = keys();
        let mut b = vec![];
        for i in 0..2 {
            put(&mut b, &k.blobs[i]);
            put(&mut b, k.names[i].as_bytes());
        }
        give(&b, out, cap)
    }
    #[no_mangle]
    unsafe extern "C" fn vh_ssh_on_curve(p: *const u8, n: usize) -> i64 {
        p256::PublicKey::from_sec1_bytes(slice(p, n)).is_ok() as i64
    }
    #[no_mangle]
    unsafe extern "C" fn vh_ssh_sha256(p: *const u8, n: usize, out: *mut u8, cap: usize) -> i64 {
        give(&sha2::Sha256::digest(slice(p, n)), out, cap)
    }
    #[no_mangle]
    unsafe extern "C" fn vh_ssh_sign(k: *const u8, kn: usize, w: *const u8, wn: usize, d: *const u8, n: usize, out: *mut u8, cap: usize) -> i64 {
        ASKED.lock().unwrap().push(slice(w, wn).to_vec());
        match sign(slice(k, kn), slice(d, n)) {
            Some(s) => give(&s, out, cap),
            None => -1,
        }
    }

    // ---------------------------------------------------- the reference

    fn shown(what: &SshUse) -> Vec<u8> {
        let mut b = vec![];
        match what {
            SshUse::Login { user, host_key } => {
                b.push(1);
                put(&mut b, user.as_bytes());
                b.push(host_key.is_some() as u8);
                if let Some(h) = host_key {
                    put(&mut b, h);
                }
            }
            SshUse::Signature { namespace } => {
                b.push(2);
                put(&mut b, namespace.as_bytes());
            }
        }
        b
    }
    fn signable(data: &[u8], key: &[u8]) -> Vec<u8> {
        match Signable::parse(data, key) {
            Ok(s) => shown(s.what()),
            Err(vulti_core::error::Error::NotSignable) => vec![3],
            Err(vulti_core::error::Error::BadSshKey) => vec![4],
            Err(e) => panic!("{e:?}"),
        }
    }
    fn request(body: &[u8]) -> Vec<u8> {
        match ssh::agent_request(body) {
            AgentRequest::Identities => vec![1],
            AgentRequest::Sign { key, data } => {
                let mut b = vec![2];
                put(&mut b, &key);
                put(&mut b, &data);
                b
            }
            AgentRequest::Other => vec![3],
        }
    }
    /// SshAgent.swift's `reply`, and what the user is asked on the way.
    fn reply(body: &[u8]) -> (Vec<u8>, Option<Vec<u8>>) {
        let k = keys();
        match ssh::agent_request(body) {
            AgentRequest::Identities => (ssh::agent_identities(&[(k.blobs[0].clone(), k.names[0].clone()), (k.blobs[1].clone(), k.names[1].clone())]), None),
            AgentRequest::Sign { key, data } => {
                let (Some(i), Ok(s)) = (k.blobs.iter().position(|b| *b == key), Signable::parse(&data, &key)) else {
                    return (ssh::agent_failure(), None);
                };
                let mut ask = vec![];
                put(&mut ask, k.names[i].as_bytes());
                ask.extend(shown(s.what()));
                let Some(raw) = sign(&key, &data) else { return (ssh::agent_failure(), Some(ask)) };
                (ssh::agent_signature(&signature(i as u32 + 1, &raw)), Some(ask))
            }
            AgentRequest::Other => (ssh::agent_failure(), None),
        }
    }
    fn signature(kind: u32, raw: &[u8; 64]) -> Vec<u8> {
        if kind == 1 {
            return ssh::ed25519_signature(raw);
        }
        let der = p256::ecdsa::Signature::from_slice(raw).unwrap().to_der();
        ssh::ecdsa_p256_signature(der.as_bytes()).unwrap()
    }

    // ---------------------------------------------------- comparing

    #[derive(Default)]
    struct Count {
        bad: usize,
        traps: usize,
        /// Of requests to sign, those answered with a signature; of data, those signable.
        signed: usize,
        signable: usize,
        lines: usize,
    }
    impl Count {
        fn check(&mut self, what: &str, input: &[u8], blood: Got, rust: Got) {
            self.traps += (blood == Got::Trap) as usize;
            if blood == Got::Trap && self.traps < 3 {
                println!("trap: {:?}", unsafe { std::ffi::CStr::from_ptr(blood_last_trap_msg()) });
            }
            if blood != rust {
                self.bad += 1;
                if self.bad <= 3 {
                    println!("DIFFERS {what}, input {:.200}\n  blood {:.200}\n  rust  {:.200}", format!("{input:02x?}"), format!("{blood:02x?}"), format!("{rust:02x?}"));
                }
            }
        }
        fn body(&mut self, b: &[u8]) {
            self.check("request", b, one(vb_ssh_request, b), Got::Bytes(request(b)));
            ASKED.lock().unwrap().clear();
            let (answer, asked) = reply(b);
            self.signed += (answer.get(4) == Some(&14)) as usize;
            self.check("reply", b, one(vb_ssh_reply, b), Got::Bytes(answer));
            let was: Vec<Vec<u8>> = std::mem::take(&mut ASKED.lock().unwrap());
            if was != asked.into_iter().collect::<Vec<_>>() {
                self.check("what the user is asked", b, Got::None, Got::Bytes(vec![]));
            }
        }
        fn data(&mut self, d: &[u8], key: &[u8]) {
            let want = signable(d, key);
            self.signable += (want[0] < 3) as usize;
            self.check("signable", d, two(vb_ssh_signable, d, key), Got::Bytes(want));
        }
        fn key(&mut self, blob: &[u8], comment: &str) {
            let line = ssh::authorized_key(blob, comment);
            self.lines += line.is_ok() as usize;
            let want = line.map_or(Got::None, |l| Got::Bytes(l.into_bytes()));
            self.check("key line", blob, two(vb_ssh_key_line, blob, comment.as_bytes()), want);
        }
        fn line(&mut self, line: &str) {
            let want = ssh::authorized_key_blob(line).map_or(Got::None, Got::Bytes);
            self.check("blob of a line", line.as_bytes(), one(vb_ssh_key_line_blob, line.as_bytes()), want);
        }
        fn header(&mut self, h: &[u8]) {
            let b = unsafe { vb_ssh_body_length(h.as_ptr(), h.len()) };
            let r = ssh::agent_body_length(h).map_or(-1, |n| n as i32);
            self.check("header", h, Got::Bytes(b.to_be_bytes().into()), Got::Bytes(r.to_be_bytes().into()));
        }
    }

    // ---------------------------------------------------- speed

    #[cfg(not(ssh_bench))]
    fn speed() {
        panic!("built without the loops: harness/helpers/bench-ssh.sh");
    }

    /// Each function beside vulti-core's, in turn: 61 runs of about a
    /// millisecond, each side in a loop of its own. What Blood asks of the core
    /// goes through C; `reply` does so itself.
    #[cfg(ssh_bench)]
    fn speed() {
        use std::hint::black_box;
        extern "C" {
            fn vbb_ssh(what: u32, a: *const u8, n: usize, b: *const u8, m: usize, times: u64) -> u64;
        }
        let k = keys();
        let mut room = vec![0u8; 1 << 16];
        let (o, c) = (room.as_mut_ptr(), room.len());
        let [ed, ec] = &k.blobs;
        let data = login(32, "git", b"ssh-connection", b"publickey", 1, b"ssh-ed25519", ed, None);
        let bound = login(32, "git", b"ssh-connection", HOST_BOUND, 1, b"ssh-ed25519", ed, Some(ec));
        let signed = sshsig("git", b"", "sha512", 64);
        let ask = sign_request(ed, &data, 0);
        let lines = [ed, ec].map(|b| ssh::authorized_key(b, "me@this Mac").unwrap());
        let point: Vec<u8> = k.ec.verifying_key().to_sec1_point(false).as_bytes().to_vec();
        println!("nanoseconds a call, median (fastest)\n\n| | Rust | Blood | ratio of medians (of fastest) |\n|---|---|---|---|");
        let row = |name: &str, blood: &dyn Fn(u64) -> u64, rust: &dyn Fn() -> usize| {
            let reference = |n: u64| (0..n).fold(0, |s, _| s + rust() as u64);
            assert_eq!(blood(3), reference(3), "{name}: a different answer");
            let clock = |f: &dyn Fn(u64) -> u64, n: u64| {
                let t = std::time::Instant::now();
                black_box(f(n));
                t.elapsed().as_nanos() as f64 / n as f64
            };
            let n = (1e6 / clock(&reference, 50)).clamp(10.0, 1e6) as u64;
            let mut t = [vec![], vec![]];
            for _ in 0..61 {
                t[0].push(clock(&reference, n));
                t[1].push(clock(blood, n));
            }
            t.iter_mut().for_each(|v| v.sort_by(f64::total_cmp));
            let [(rm, rf), (bm, bf)] = [0, 1].map(|i| (t[i][30], t[i][0]));
            println!("| {name} | {rm:.0} ({rf:.0}) | {bm:.0} ({bf:.0}) | {:.2} ({:.2}) |", bm / rm, bf / rf);
        };
        let looped = |name: &str, what: u32, a: &[u8], b: &[u8], rust: &dyn Fn(&[u8], &[u8]) -> usize| {
            row(name, &|n| unsafe { vbb_ssh(what, a.as_ptr(), a.len(), b.as_ptr(), b.len(), n) }, &|| rust(black_box(a), black_box(b)));
        };
        fn str(b: &[u8]) -> &str {
            // SAFETY: the comment and the lines are UTF-8, and Blood's loop has them once.
            unsafe { std::str::from_utf8_unchecked(b) }
        }
        let asked = |b: &[u8]| match ssh::agent_request(b) { AgentRequest::Sign { key, data } => key.len() + data.len(), _ => 0 };
        let shown = |d: &[u8], key: &[u8]| match black_box(Signable::parse(d, key).ok().unwrap()).what() {
            SshUse::Login { user, host_key } => user.len() + host_key.as_ref().map_or(0, |h| h.len()),
            SshUse::Signature { namespace } => namespace.len(),
        };
        let keep = |v: Vec<u8>| black_box(v).len();
        let line = |b: &[u8], c: &[u8]| keep(ssh::authorized_key(b, str(c)).unwrap().into());
        looped("body_length", 0, &[0, 0, 1, 0], b"", &|b, _| ssh::agent_body_length(b).unwrap() as usize);
        looped("request to sign", 1, &ask, b"", &|b, _| asked(b));
        looped("signable, a login", 2, &data, ed, &shown);
        looped("signable, a login bound to its host", 2, &bound, ed, &shown);
        looped("signable, a file", 2, &signed, ed, &shown);
        looped("key_line, Ed25519", 3, ed, b"me@this Mac", &line);
        looped("key_line, P-256", 3, ec, b"me@this Mac", &line);
        looped("key_line, a comment to clean", 3, ed, " J\u{fc}rgens\u{7} Mac \n".as_bytes(), &line);
        looped("key_line_blob, Ed25519", 4, b"", lines[0].as_bytes(), &|_, l| keep(ssh::authorized_key_blob(str(l)).unwrap()));
        looped("key_line_blob, P-256", 4, b"", lines[1].as_bytes(), &|_, l| keep(ssh::authorized_key_blob(str(l)).unwrap()));
        looped("fingerprint", 5, ed, b"", &|b, _| keep(ssh::fingerprint(b).into()));
        looped("blob, Ed25519", 6, &data[..32], b"", &|b, _| keep(ssh::ed25519_blob(b.try_into().unwrap())));
        looped("blob, P-256", 7, &point, b"", &|b, _| keep(ssh::ecdsa_p256_blob(b).unwrap()));
        looped("signature, Ed25519", 8, &[1; 64], b"", &|b, _| keep(ssh::ed25519_signature(b.try_into().unwrap())));
        looped("signature, P-256 (Rust by way of DER)", 9, &[0x81; 64], b"", &|b, _| keep(signature(2, b.try_into().unwrap())));
        looped("nothing but a heap block of 51 bytes", 10, b"", b"", &|_, _| black_box(Vec::<u8>::with_capacity(51)).capacity() / 1000);
        let through = |b: &[u8], n: u64| (0..n).map(|_| unsafe { vb_ssh_reply(b.as_ptr(), b.len(), o, c) } as u64).sum::<u64>();
        row("reply: the keys", &|n| through(&[11], n), &|| keep(reply(&[11]).0));
        row("reply: signs a login", &|n| { let s = through(&ask, n); ASKED.lock().unwrap().clear(); s }, &|| keep(reply(&ask).0));
    }

    // ---------------------------------------------------- inputs

    const HOST_BOUND: &[u8] = b"publickey-hostbound-v00@openssh.com";
    const METHODS: [&[u8]; 5] = [b"publickey", b"publickey", HOST_BOUND, HOST_BOUND, b"password"];

    fn login(session: usize, user: &str, service: &[u8], method: &[u8], has: u8, name: &[u8], key: &[u8], host: Option<&[u8]>) -> Vec<u8> {
        let mut d = Vec::new();
        put(&mut d, &vec![7u8; session]);
        d.push(50);
        put(&mut d, user.as_bytes());
        put(&mut d, service);
        put(&mut d, method);
        d.push(has);
        put(&mut d, name);
        put(&mut d, key);
        if let Some(h) = host {
            put(&mut d, h);
        }
        d
    }
    fn sshsig(namespace: &str, reserved: &[u8], hash: &str, len: usize) -> Vec<u8> {
        let mut d = b"SSHSIG".to_vec();
        put(&mut d, namespace.as_bytes());
        put(&mut d, reserved);
        put(&mut d, hash.as_bytes());
        put(&mut d, &vec![9u8; len]);
        d
    }
    fn sign_request(key: &[u8], data: &[u8], flags: u32) -> Vec<u8> {
        let mut b = vec![13];
        put(&mut b, key);
        put(&mut b, data);
        b.extend_from_slice(&flags.to_be_bytes());
        b
    }

    fn name(r: &mut Rng) -> String {
        const PARTS: [&str; 16] = ["git", "root", "a", "file", "j\u{fc}rgen", "\u{43e}\u{43b}\u{44c}", "\u{7531}", " ", "\u{200b}", "\u{202e}", "\u{ad}", "\n", "\u{85}", "\u{fe0f}", "\u{1f600}", "\u{e0041}"];
        match r.below(12) {
            0 => String::new(),
            1 => "x".repeat(r.range(60, 70) as usize),
            2 => "\u{e9}".repeat(r.range(250, 260) as usize),
            3 => char::from_u32(r.below(0x11_0000) as u32).map_or("q".into(), |c| format!("a{c}b")),
            4 => (0..r.range(1, 4)).map(|_| *r.pick(&PARTS)).collect(),
            _ => PARTS[r.below(7) as usize].into(),
        }
    }
    fn blob(r: &mut Rng) -> Vec<u8> {
        let k = keys();
        match r.below(12) {
            0 => ssh::ed25519_blob(&r.bytes(32).try_into().unwrap()),
            1 => {
                // Of the form, but not on the curve.
                let mut b = k.blobs[1].clone();
                let at = b.len() - 1 - r.below(64) as usize;
                b[at] ^= 1 << r.below(8);
                b
            }
            2 => {
                let mut b = vec![];
                put(&mut b, [&b"ssh-rsa"[..], b"ssh-ed25519", b"ecdsa-sha2-nistp256", b"ecdsa-sha2-nistp384"][r.below(4) as usize]);
                if r.chance(1, 2) {
                    put(&mut b, b"nistp256");
                }
                let n = r.pick(&[31, 32, 33, 64, 65, 33]).to_owned();
                put(&mut b, &r.bytes(n));
                b
            }
            n => k.blobs[n as usize % 2].clone(),
        }
    }
    fn data(r: &mut Rng, key: &[u8]) -> Vec<u8> {
        let user = name(r);
        if r.chance(1, 3) {
            let hash = [("sha256", 32), ("sha512", 64), ("sha256", 64), ("md5", 16), ("sha1", 20)][if r.chance(3, 4) { r.below(2) } else { r.below(5) } as usize];
            return sshsig(&user, if r.chance(1, 15) { b"x" } else { b"" }, hash.0, hash.1);
        }
        let session = if r.chance(4, 5) { 32 } else { r.range(14, 66) as usize };
        let service: &[u8] = if r.chance(14, 15) { b"ssh-connection" } else { b"ssh-userauth" };
        let method = *r.pick(&METHODS);
        let host = blob(r);
        let bound = (method == HOST_BOUND) != r.chance(1, 15);
        let named = if r.chance(9, 10) { key.to_vec() } else { blob(r) };
        let kind = if r.chance(1, 15) { ["ssh-ed25519", "ecdsa-sha2-nistp256", "rsa"][r.below(3) as usize] } else { ssh::key_type(&named).unwrap_or("ssh-ed25519") };
        login(session, &user, service, method, if r.chance(14, 15) { 1 } else { r.below(256) as u8 }, kind.as_bytes(), &named, bound.then_some(&host[..]))
    }
    fn damage(r: &mut Rng, b: &mut Vec<u8>) {
        for _ in 0..r.range(1, 3) {
            if b.is_empty() {
                b.push(r.below(256) as u8);
            }
            let at = r.below(b.len() as u64) as usize;
            match r.below(7) {
                0 => b.truncate(at),
                1 => b[at] = r.below(256) as u8,
                2 => b.insert(at, r.below(256) as u8),
                3 => {
                    b.remove(at);
                }
                4 => b.push(0),
                5 if b.len() >= at + 4 => b[at..at + 4].copy_from_slice(&[[0xff; 4], [0, 0, 0, 0], [0x7f, 0xff, 0xff, 0xff], [0, 0, 0, 1]][r.below(4) as usize]),
                _ => b[at] ^= 1 << r.below(8),
            }
        }
    }

    fn fuzz(n: u64, seed: u64) -> Count {
        DECLINES.store(true, std::sync::atomic::Ordering::Relaxed);
        let mut c = Count::default();
        let mut r = Rng::new(seed);
        for _ in 0..n {
            let key = blob(&mut r);
            match r.below(10) {
                0 => {
                    let k = r.below(200) as usize;
                    c.body(&r.bytes(k))
                }
                1..=4 => {
                    let mut b = match r.below(12) {
                        0 => vec![11],
                        1 => vec![[1, 9, 17, 18, 19, 20, 22, 23, 25, 26, 27][r.below(11) as usize]],
                        _ => {
                            let mut d = data(&mut r, &key);
                            if r.chance(1, 5) {
                                damage(&mut r, &mut d);
                            }
                            sign_request(&key, &d, [0, 2, 4, u32::MAX][r.below(4) as usize])
                        }
                    };
                    if r.chance(1, 3) {
                        damage(&mut r, &mut b);
                    }
                    c.body(&b);
                }
                5..=7 => {
                    let mut d = data(&mut r, &key);
                    if r.chance(1, 3) {
                        damage(&mut r, &mut d);
                    }
                    c.data(&d, &key);
                }
                8 => {
                    let mut k = key;
                    if r.chance(1, 3) {
                        damage(&mut r, &mut k);
                    }
                    let said = [name(&mut r), "\u{2003}".into(), name(&mut r)].concat();
                    c.key(&k, &said);
                    c.check("fingerprint", &k, one(vb_ssh_fingerprint, &k), Got::Bytes(ssh::fingerprint(&k).into_bytes()));
                }
                _ => {
                    let good = ssh::authorized_key(&key, "me@x").unwrap_or("ssh-ed25519 AAAA".into());
                    let mut l = good.into_bytes();
                    if r.chance(2, 3) {
                        damage(&mut r, &mut l);
                    }
                    if r.chance(1, 6) {
                        let at = r.below(l.len() as u64 + 1) as usize;
                        l.insert(at, *r.pick(b"= \t=+/-_"));
                    }
                    c.line(&String::from_utf8_lossy(&l));
                    let h = [[0, 0, 0, 1], [0, 4, 0, 0], [0, 4, 0, 1], (r.next_u64() as u32 >> r.below(32)).to_be_bytes()][r.below(4) as usize];
                    c.header(&h[..if r.chance(1, 20) { r.below(4) as usize } else { 4 }]);
                }
            }
            // The blobs and signatures of the core's own answers.
            if r.chance(1, 10) {
                let raw = keys().ec.clone();
                let msg = r.bytes(8);
                let s: p256::ecdsa::Signature = p256::ecdsa::signature::Signer::sign(&raw, &msg);
                c.check("ECDSA signature", &msg, kind(vb_ssh_signature, 2, &s.to_bytes()), Got::Bytes(signature(2, &s.to_bytes().into())));
                let ed: [u8; 64] = r.bytes(64).try_into().unwrap();
                c.check("Ed25519 signature", &ed, kind(vb_ssh_signature, 1, &ed), Got::Bytes(ssh::ed25519_signature(&ed)));
                let n = r.range(30, 34) as usize;
                let k = r.bytes(n);
                c.check("Ed25519 blob", &k, kind(vb_ssh_blob, 1, &k), <[u8; 32]>::try_from(&k[..]).map_or(Got::None, |k| Got::Bytes(ssh::ed25519_blob(&k))));
                let mut p = keys().blobs[1][39..].to_vec();
                if r.chance(1, 2) {
                    damage(&mut r, &mut p);
                }
                c.check("ECDSA blob", &p, kind(vb_ssh_blob, 2, &p), ssh::ecdsa_p256_blob(&p).map_or(Got::None, Got::Bytes));
            }
        }
        // Small r and s, whose mpints are short.
        for i in 1..=4096u32 {
            let mut raw = [0u8; 64];
            raw[28..32].copy_from_slice(&(i * 7).to_be_bytes());
            raw[60 - (i % 28) as usize] = i as u8 | 1;
            let raw: [u8; 64] = p256::ecdsa::Signature::from_slice(&raw).unwrap().to_bytes().into();
            c.check("ECDSA signature", &raw, kind(vb_ssh_signature, 2, &raw), Got::Bytes(signature(2, &raw)));
        }
        c
    }

    /// Every character there is, in a user name, a namespace and a comment.
    fn chars() -> Count {
        let mut c = Count::default();
        let key = &keys().blobs[0];
        for ch in (0..0x11_0000u32).filter_map(char::from_u32) {
            let n = format!("ro{ch}ot");
            c.data(&login(32, &n, b"ssh-connection", b"publickey", 1, b"ssh-ed25519", key, None), key);
            c.data(&sshsig(&ch.to_string(), b"", "sha256", 32), key);
            c.key(key, &ch.to_string());
        }
        c
    }

    /// The cases of ssh.rs's own tests, and the bounds.
    fn texts(k: &[Vec<u8>; 2]) -> Vec<Vec<u8>> {
        let mut all: Vec<Vec<u8>> = vec![vec![], b"hello".to_vec(), b"SSHSIG".to_vec(), b"SSHSI".to_vec()];
        for (i, key) in k.iter().enumerate() {
            let kind = [&b"ssh-ed25519"[..], b"ecdsa-sha2-nistp256"][i];
            for s in [0, 15, 16, 20, 32, 64, 65] {
                all.push(login(s, "git", b"ssh-connection", b"publickey", 1, kind, key, None));
            }
            for host in [None, Some(&b""[..]), Some(&k[0][..]), Some(&k[1][..])] {
                for method in METHODS {
                    all.push(login(32, "root", b"ssh-connection", method, 1, kind, key, host));
                    all.push(login(32, "root", b"ssh-connection", method, 0, kind, key, host));
                    all.push(login(32, "root", b"ssh-connection", method, 1, b"ssh-rsa", key, host));
                }
            }
            all.push(login(32, "git", b"ssh-userauth", b"publickey", 1, kind, key, None));
            for u in ["", "a b", "x\ty", &"x".repeat(255), &"x".repeat(256), &"\u{e9}".repeat(255), &"\u{e9}".repeat(256)] {
                all.push(login(32, u, b"ssh-connection", b"publickey", 1, kind, key, None));
            }
        }
        for n in ["git", "file", "", "two words", &"n".repeat(64), &"n".repeat(65), "e\u{301}"] {
            for (h, l) in [("sha256", 32), ("sha512", 64), ("sha512", 32), ("sha256", 0), ("md5", 16), ("SHA256", 32)] {
                all.push(sshsig(n, b"", h, l));
                all.push(sshsig(n, b"r", h, l));
            }
        }
        for d in all.clone() {
            for cut in [0, 1, 4] {
                all.push(d[..d.len().saturating_sub(cut + 1)].to_vec());
            }
            all.push([&d[..], &[0]].concat());
        }
        all
    }
    fn cases() -> Count {
        let mut c = Count::default();
        let k = &keys().blobs;
        let all = texts(k);
        for d in &all {
            for key in k.iter().map(|k| &k[..]).chain([&b"junk"[..], b"", &k[1][..k[1].len() - 1]]) {
                c.data(d, key);
                for body in [sign_request(key, d, 0), sign_request(key, d, 4)] {
                    c.body(&body);
                    c.body(&body[..body.len() - 1]);
                }
            }
        }
        for b in (0..=255u8).flat_map(|b| [vec![b], vec![b, 0], [vec![b], sign_request(&k[0], b"x", 0)].concat()]).chain([vec![]]) {
            c.body(&b);
        }
        for h in [&[0, 0, 0, 1][..], &[0, 0, 0, 0], &[0, 4, 0, 0], &[0, 4, 0, 1], &[255; 4], &[0; 3], &[0; 5], &[]] {
            c.header(h);
        }
        for l in ["", "ssh-rsa AAAA", "ssh-ed25519", "ssh-ed25519 AAAA=x", "ssh-ed25519 ====", "\u{2003}ssh-ed25519\u{a0}A"] {
            c.line(l);
        }
        // White space of each length around and between, and comments with it.
        let spaces = ["", " ", "  ", "\t", "\u{85}", "\u{a0}", "\u{1680}", "\u{2003}", "\u{3000} ", " \u{200b}", "\u{7}", "\u{7f}"];
        for b in k {
            let line = ssh::authorized_key(b, "").unwrap();
            let (kind, digits) = line.split_once(' ').unwrap();
            for (before, after) in spaces.iter().flat_map(|a| spaces.map(|b| (*a, b))) {
                for comment in ["a", "a b", "~", "J\u{fc}rgen"] {
                    c.key(b, &format!("{before}{comment}{after}"));
                }
                c.key(b, &format!("{before}{after}"));
                for end in ["", "=", "A", "\u{2003}me"] {
                    c.line(&format!("{before}{kind}{after}{digits}{end}"));
                    c.line(&format!("{kind}{before}{digits}{end}{after}"));
                }
            }
        }
        println!("{} texts to sign", all.len());
        c
    }

    /// The cases with keys that never change, and what vulti-core says of each:
    /// ../../vectors/helpers_ssh.json, for a harness without vulti-core.
    fn vectors(write: bool) -> Count {
        let path = vb_kit::repo_root().join("vectors/helpers_ssh.json");
        let hex = |b: &[u8]| b.iter().map(|b| format!("{b:02x}")).collect::<String>();
        let unhex = |s: &str| (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect::<Vec<u8>>();
        if write {
            // P-256's generator; and 32 ones, a key's form (no rule here needs its point).
            let g = unhex("046b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c2964fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5");
            let k = [ssh::ed25519_blob(&[1; 32]), ssh::ecdsa_p256_blob(&g).unwrap()];
            let mut all = vec![];
            for (i, key) in k.iter().enumerate() {
                // The cases themselves, not each cut and lengthened too.
                let every = texts(&k);
                for d in &every[..every.len() / 5] {
                    all.push(serde_json::json!({"key": i, "data": hex(d), "is": hex(&signable(d, key))}));
                }
            }
            let bodies: Vec<_> = [vec![], vec![11], vec![11, 0], vec![13], vec![17, 1], sign_request(&k[0], b"data", 0), sign_request(&k[0], b"data", 4), [sign_request(b"", b"", 0), vec![0]].concat()]
                .iter()
                .map(|b| serde_json::json!({"body": hex(b), "is": hex(&request(b))}))
                .collect();
            let v = serde_json::json!({
                "what": "What an SSH key of Vulti's may sign, and the agent's requests, as vulti-core's ssh.rs (harden-quick, fac1e20) reads them. `is`: as vb_ssh_signable and vb_ssh_request give it (seam/helpers_ssh.h).",
                "keys": k.iter().map(|b| hex(b)).collect::<Vec<_>>(), "signable": all, "requests": bodies,
            });
            std::fs::write(&path, serde_json::to_string(&v).unwrap().replace("},{", "},\n{") + "\n").unwrap();
        }
        let v: serde_json::Value = serde_json::from_slice(&std::fs::read(path).unwrap()).unwrap();
        let mut c = Count::default();
        let of = |v: &serde_json::Value| unhex(v.as_str().unwrap());
        for x in v["signable"].as_array().unwrap() {
            let key = of(&v["keys"][x["key"].as_u64().unwrap() as usize]);
            let want = of(&x["is"]);
            c.signable += (want[0] < 3) as usize;
            c.check("vector", &of(&x["data"]), two(vb_ssh_signable, &of(&x["data"]), &key), Got::Bytes(want));
        }
        for x in v["requests"].as_array().unwrap() {
            c.check("vector", &of(&x["body"]), one(vb_ssh_request, &of(&x["body"])), Got::Bytes(of(&x["is"])));
        }
        println!("{} vectors", v["signable"].as_array().unwrap().len() + v["requests"].as_array().unwrap().len());
        c
    }

    // ---------------------------------------------------- end to end

    fn serve(listener: UnixListener) {
        std::thread::spawn(move || {
            for s in listener.incoming() {
                let fd = s.unwrap().into_raw_fd();
                std::thread::spawn(move || assert_eq!(unsafe { vb_ssh_serve(fd) }, 1, "a trap"));
            }
        });
    }

    /// The test agent as a program of its own, until stdin ends.
    fn alone(sock: &Path) {
        let base = std::env::var("VB_HELPERS_TMP").expect("VB_HELPERS_TMP names a scratch folder");
        assert!(sock.starts_with(base), "the test agent's socket is in the scratch folder");
        keys();
        serve(UnixListener::bind(sock).unwrap());
        println!("ready");
        let _ = std::io::stdin().read(&mut [0]);
    }

    /// The test agent at a socket of the run, spoken to by OpenSSH's own tools.
    fn e2e() -> usize {
        let dir = scratch("e");
        let sock = dir.join("agent");
        let listener = UnixListener::bind(&sock).unwrap();
        std::fs::set_permissions(&sock, std::os::unix::fs::PermissionsExt::from_mode(0o600)).unwrap();
        serve(listener);
        let tool = |program: &str, args: &[&str]| {
            let mut c = Command::new(program);
            c.env_clear().env("HOME", dir.join("home")).env("SSH_AUTH_SOCK", &sock).current_dir(&dir).args(args);
            c
        };
        let run = |what: &str, mut c: Command, input: Option<&Path>, want: bool| {
            c.stdin(input.map_or(std::process::Stdio::null(), |p| std::fs::File::open(p).unwrap().into()));
            let o = c.output().unwrap();
            let ok = o.status.success() == want;
            let said = [o.stdout.as_slice(), &o.stderr].concat();
            println!("{} {what}: exit {:?}, {}", if ok { "ok  " } else { "FAIL" }, o.status.code(), String::from_utf8_lossy(&said).trim().replace('\n', " | ").replace(dir.to_str().unwrap(), "."));
            (ok, o.stdout)
        };
        let k = keys();
        let mut bad = 0;
        let lines: Vec<String> = (0..2).map(|i| ssh::authorized_key(&k.blobs[i], &k.names[i]).unwrap()).collect();
        let (ok, out) = run("ssh-add -L", tool("/usr/bin/ssh-add", &["-L"]), None, true);
        bad += (!ok || String::from_utf8(out).unwrap() != format!("{}\n{}\n", lines[0], lines[1])) as usize;
        let (ok, out) = run("ssh-add -l", tool("/usr/bin/ssh-add", &["-l"]), None, true);
        let out = String::from_utf8(out).unwrap();
        bad += (!ok || k.blobs.iter().any(|b| one(vb_ssh_fingerprint, b) != Got::Bytes(ssh::fingerprint(b).into_bytes()) || !out.contains(&ssh::fingerprint(b)))) as usize;
        std::fs::write(dir.join("message"), b"what is signed\n").unwrap();
        for i in 0..2 {
            let (public, sig) = (format!("k{i}.pub"), dir.join("message.sig"));
            std::fs::write(dir.join(&public), format!("{}\n", lines[i])).unwrap();
            std::fs::write(dir.join("allowed"), format!("me@example {}\n", lines[i])).unwrap();
            for namespace in ["file", "git"] {
                let _ = std::fs::remove_file(&sig);
                ASKED.lock().unwrap().clear();
                let (ok, _) = run(&format!("ssh-keygen -Y sign, key {i}, {namespace}"), tool("/usr/bin/ssh-keygen", &["-Y", "sign", "-f", &public, "-n", namespace, "message"]), None, true);
                bad += !ok as usize;
                let asked = ASKED.lock().unwrap().clone();
                bad += !(asked.len() == 1 && asked[0].ends_with(namespace.as_bytes())) as usize;
                let (ok, _) = run("  ssh-keygen -Y verify", tool("/usr/bin/ssh-keygen", &["-Y", "verify", "-f", "allowed", "-I", "me@example", "-n", namespace, "-s", "message.sig"]), Some(&dir.join("message")), true);
                bad += !ok as usize;
            }
            let _ = std::fs::remove_file(&sig);
            let (ok, _) = run("a namespace with a space is refused", tool("/usr/bin/ssh-keygen", &["-Y", "sign", "-f", &public, "-n", "two words", "message"]), None, false);
            bad += (!ok || sig.exists()) as usize;
        }
        // What the agent must refuse: adding a key, removing, locking.
        let (ok, _) = run("a throwaway key made", tool("/usr/bin/ssh-keygen", &["-q", "-t", "ed25519", "-N", "", "-C", "throwaway", "-f", "own"]), None, true);
        bad += !ok as usize;
        for args in [&["own"][..], &["-D"]] {
            let (ok, _) = run(&format!("ssh-add {} is refused", args[0]), tool("/usr/bin/ssh-add", args), None, false);
            bad += !ok as usize;
        }
        bad += raw(&sock);
        std::fs::remove_dir_all(&dir).unwrap();
        bad
    }

    /// Frames cut, slow, many on one connection, too long; many clients at once.
    fn raw(sock: &Path) -> usize {
        let ask = |s: &mut UnixStream, body: &[u8], step: usize| -> Option<Vec<u8>> {
            let mut f = vec![];
            put(&mut f, body);
            for p in f.chunks(step) {
                s.write_all(p).ok()?;
            }
            let mut n = [0; 4];
            s.read_exact(&mut n).ok()?;
            let mut b = vec![0; u32::from_be_bytes(n) as usize];
            s.read_exact(&mut b).ok()?;
            Some([&n[..], &b].concat())
        };
        let threads: Vec<_> = (0..32u64)
            .map(|t| {
                let sock = sock.to_path_buf();
                std::thread::spawn(move || {
                    let mut r = Rng::new(t);
                    let mut s = UnixStream::connect(sock).unwrap();
                    let mut bad = 0;
                    for _ in 0..200 {
                        let key = blob(&mut r);
                        let d = data(&mut r, &key);
                        let body = if r.chance(1, 4) { vec![11] } else { sign_request(&key, &d, 0) };
                        let step = r.range(1, 300) as usize;
                        // ECDSA here is deterministic, so the whole answers compare.
                        bad += (ask(&mut s, &body, step) != Some(reply(&body).0)) as usize;
                    }
                    bad
                })
            })
            .collect();
        let mut bad: usize = threads.into_iter().map(|t| t.join().unwrap()).sum();
        let mut most = UnixStream::connect(sock).unwrap();
        bad += (ask(&mut most, &vec![13; ssh::AGENT_MAX_BODY], 4096) != Some(ssh::agent_failure())) as usize;
        for header in [[0u8, 0, 0, 0], [0, 4, 0, 1], [255; 4]] {
            let mut s = UnixStream::connect(sock).unwrap();
            s.write_all(&header).unwrap();
            bad += (s.read(&mut [0; 8]).unwrap() != 0) as usize;
        }
        let mut cut = UnixStream::connect(sock).unwrap();
        cut.write_all(&[0, 0, 0, 9, 11]).unwrap();
        cut.shutdown(std::net::Shutdown::Write).unwrap();
        bad += (cut.read(&mut [0; 8]).unwrap() != 0) as usize;
        println!("{} 32 clients at once, 200 requests each, in pieces; too long, empty and cut frames: {bad} wrong", if bad == 0 { "ok  " } else { "FAIL" });
        bad
    }

    pub fn main() {
        let a: Vec<String> = std::env::args().collect();
        let n = |i: usize, or: u64| a.get(i).map_or(or, |s| s.parse().expect("a number"));
        let began = std::time::Instant::now();
        let c = match a.get(1).map(String::as_str) {
            Some("cases") => cases(),
            Some("fuzz") => fuzz(n(2, 1_000_000), n(3, 1)),
            Some("chars") => chars(),
            Some("e2e") => Count { bad: e2e(), ..Count::default() },
            Some("vectors") => vectors(a.get(2).is_some_and(|w| w == "write")),
            Some("speed") => return speed(),
            Some("serve") => return alone(Path::new(&a[2])),
            _ => panic!("ssh cases | fuzz N SEED | chars | e2e | vectors [write] | serve SOCKET | speed"),
        };
        println!(
            "{} mismatches, {} traps; {} signatures, {} signable, {} key lines; {:.1} s",
            c.bad, c.traps, c.signed, c.signable, c.lines, began.elapsed().as_secs_f64()
        );
        std::process::exit((c.bad + c.traps > 0) as i32);
    }
}
