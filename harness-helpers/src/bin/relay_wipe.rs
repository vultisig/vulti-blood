//! What the two relays hold of a secret after they relayed it: the Blood, and
//! the Swift for comparison; and, with `ssh` as the argument, the SSH agent of a private key that a client
//! sent it (`ssh-add` does, asked for or not). Each case also looks while the secret is on its
//! way (the app has it and has not answered), where it must be found, or the
//! scan proves nothing.
use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::channel;
use std::sync::Mutex;
use vb_helpers::{
    app::{Act, App, MAX},
    bin, proc, scratch,
    wipe::{secret, Scan},
};
use vb_kit::Rng;

fn main() {
    let dir = scratch("w");
    let mut bad = 0;
    let relays = [
        "request", "reply", "invalid UTF-8", "near 1 MiB", "too long", "no app", "app closes", "reply cut short", "burst",
        // For vulti-mcp alone: the id, which an error echoes; one too long of its own; what an update and a helper before this hand on.
        "id", "id of a line too long", "late id of a line too long", "handed over", "pending",
    ];
    let ssh_only = std::env::args().nth(1).as_deref() == Some("ssh");
    for case in relays.into_iter().filter(|_| !ssh_only) {
        for program in ["blood-mcp", "swift-mcp", "blood-native_host", "swift-host"] {
            let mcp = program.ends_with("mcp");
            // The Swift ones are there to compare with, and only a Mac builds them.
            if !cfg!(target_os = "macos") && program.starts_with("swift") {
                continue;
            }
            if !mcp && ["invalid UTF-8", "id", "id of a line too long", "late id of a line too long", "handed over", "pending"].contains(&case) {
                continue;
            }
            let (during, after) = one(program, mcp, case, &dir.join("one"));
            let blood = program.starts_with("blood");
            let ok = !blood || after == 0 && during != Some(0);
            bad += !ok as usize;
            println!("{case}: {program}: {} on its way, {after} after{}", during.map_or("-".into(), |n| n.to_string()), if ok { "" } else { "  <- WRONG" });
        }
    }
    if !ssh_only {
        let seen = in_environment(&dir.join("one"));
        bad += (seen == 0) as usize;
        println!("a variable the helper does not know: {seen} (that the scan looks at the environment)");
    }
    if ssh_only {
        let left = ssh(&dir.join("ssh"));
        bad += (left > 0) as usize;
        println!("a private key sent to the SSH agent: {left} after");
    }
    std::fs::remove_dir_all(&dir).unwrap();
    println!("{bad} wrong");
    std::process::exit((bad > 0) as i32);
}

fn one(program: &str, mcp: bool, case: &str, d: &Path) -> (Option<usize>, usize) {
    let _ = std::fs::remove_dir_all(d);
    std::fs::create_dir_all(d.join("home")).unwrap();
    let mut r = Rng::new(std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos() as u64);
    let s = secret(&mut r, 60);
    let text = String::from_utf8(s.clone()).unwrap();
    // The app: says when it has the message, and answers when told to.
    let (has, told) = channel();
    let (tell, may) = channel::<()>();
    let may = Mutex::new(may);
    let reply = if case.starts_with("reply") { format!("{{\"x\":\"{text}\"}}") } else { "{}".into() }.into_bytes();
    // Replaced by another file while the app has the line, where that is the case.
    let exe = if case == "handed over" { d.join("helper") } else { bin(program) };
    if case == "handed over" {
        std::fs::copy(bin(program), &exe).unwrap();
        std::fs::copy(bin(program), d.join("new")).unwrap();
    }
    let (how, at, first) = (case.to_string(), exe.clone(), AtomicBool::new(true));
    let mut app = App::with(&d.join("a"), move |_| {
        if how == "handed over" && first.swap(false, Ordering::SeqCst) {
            std::fs::rename(at.with_file_name("new"), &at).unwrap();
            return Act::Close;
        }
        if how == "burst" {
            return Act::Reply(reply.clone());
        }
        has.send(()).unwrap();
        may.lock().unwrap().recv().unwrap();
        match how.as_str() {
            "app closes" => Act::Close,
            "reply cut short" => Act::CutShort(reply.clone()),
            _ => Act::Reply(reply.clone()),
        }
    });
    // Refused, or answered at once: no moment at which the app has it.
    let refused = ["burst", "no app", "too long", "id", "id of a line too long", "late id of a line too long"].contains(&case);
    if !case.starts_with("no app") && case != "id" {
        app.start();
    }
    let mut c = proc::command(&exe, d, &d.join("a"));
    let scan = Scan::into(&mut c, &d.join("scan"));
    if case == "pending" {
        c.env("VULTI_MCP_PENDING", format!("{{\"id\":1,\"x\":\"{text}\"}}"));
    }
    let mut h = proc::Helper::start(&mut c);
    let mut m = match case {
        "pending" => vec![],
        "id" => format!("{{\"id\":\"{text}\"}}").into_bytes(),
        "id of a line too long" => format!("{{\"id\":\"{text}\",\"x\":\"{}\"}}", " ".repeat(MAX + 300_000)).into_bytes(),
        "reply" | "reply cut short" => b"{\"id\":1}".to_vec(),
        "invalid UTF-8" => [b"{\"id\":1,\"x\":\"\xff", &s[..], b"\"}"].concat(),
        "late id of a line too long" => format!("{{\"x\":\"{}\",\"id\":\"{text}\"}}", " ".repeat(MAX + 300_000)).into_bytes(),
        "near 1 MiB" | "too long" => {
            let pad = " ".repeat(if case == "too long" { MAX } else { MAX - 200 });
            format!("{{\"id\":1,\"x\":\"{text}\"{pad},\"y\":\"{text}\"}}").into_bytes()
        }
        _ => format!("{{\"id\":1,\"x\":\"{text}\"}}").into_bytes(),
    };
    if case == "burst" {
        // Many times what the helper's memory holds, the secret in each, of all lengths.
        let one = |i: usize| format!("{{\"id\":1,\"x\":\"{}{text}\"}}", "p".repeat(i * 977 % 40_000)).into_bytes();
        m = (0..300).flat_map(|i| if mcp { [&one(i)[..], b"\n"].concat() } else { [&(one(i).len() as u32).to_ne_bytes()[..], &one(i)].concat() }).collect();
        h.send(&m);
        h.wait_len(300 * if mcp { 3 } else { 6 });
    } else {
    m = if case == "pending" { m } else if mcp { [&m[..], b"\n"].concat() } else { [&(m.len() as u32).to_ne_bytes()[..], &m].concat() };
    h.send(&m);
    }
    let mut during = None;
    if !refused {
        told.recv().unwrap();
        if !case.starts_with("reply") {
            during = Some(scan.count(&s));
        }
        tell.send(()).unwrap();
    }
    h.wait_out(|o| o.ends_with(if mcp { b"}\n" } else { b"}" }), "a reply");
    // A moment, for the wipe after the reply went out.
    std::thread::sleep(std::time::Duration::from_millis(30));
    let after = scan.count(&s);
    h.end();
    app.finish();
    (during, after)
}

/// The scan's own check: a secret left in the environment is found there.
fn in_environment(d: &Path) -> usize {
    let _ = std::fs::remove_dir_all(d);
    std::fs::create_dir_all(d.join("home")).unwrap();
    let s = secret(&mut Rng::new(std::process::id() as u64), 60);
    let mut c = proc::command(&bin("blood-mcp"), d, &d.join("a"));
    c.env("VB_OTHER", String::from_utf8(s.clone()).unwrap());
    let scan = Scan::into(&mut c, &d.join("scan"));
    let mut h = proc::Helper::start(&mut c);
    // Once it runs: while a program starts, memory the scan reads comes and goes.
    h.send(b"{\"id\":1}\n");
    h.wait_len(1);
    let found = scan.count(&s);
    h.end();
    found
}

fn ssh(d: &Path) -> usize {
    use std::io::{Read, Write};
    std::fs::create_dir_all(d.join("home")).unwrap();
    let mut r = Rng::new(std::process::id() as u64);
    let s = secret(&mut r, 64);
    let mut c = proc::command(&std::env::current_exe().unwrap().with_file_name("ssh"), d, &d.join("none"));
    c.args(["serve".as_ref(), d.join("a").as_os_str()]).env("VB_HELPERS_TMP", d);
    let scan = Scan::into(&mut c, &d.join("scan"));
    let h = proc::Helper::start(&mut c);
    h.wait_out(|o| o == b"ready\n", "ready");
    let mut s1 = std::os::unix::net::UnixStream::connect(d.join("a")).unwrap();
    for kind in [17u8, 25, 13] {
        let body = [&[kind, 0, 0, 0, 64][..], &s, &[0, 0, 0, 64], &s, &[0; 4]].concat();
        // The body without its last byte: the agent has it and waits.
        let f = [&(body.len() as u32).to_be_bytes()[..], &body].concat();
        s1.write_all(&f[..f.len() - 1]).unwrap();
        std::thread::sleep(std::time::Duration::from_millis(30));
        assert!(scan.count(&s) > 0, "the scan finds what the agent is reading");
        s1.write_all(&f[f.len() - 1..]).unwrap();
        let mut answer = [0; 5];
        s1.read_exact(&mut answer).unwrap();
        assert_eq!(answer, [0, 0, 0, 1, 5]);
    }
    let left = scan.count(&s);
    drop(s1);
    h.end();
    left
}
