//! What the two relays hold of a secret after they relayed it: the Blood, and
//! the Swift for comparison; and the SSH agent of a private key that a client
//! sent it (`ssh-add` does, asked for or not). Each case also looks while the secret is on its
//! way (the app has it and has not answered), where it must be found, or the
//! scan proves nothing.
use std::path::Path;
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
    for case in ["request", "reply", "invalid UTF-8", "near 1 MiB", "too long", "no app", "app closes"] {
        for program in ["blood-mcp", "swift-mcp", "blood-native_host", "swift-host"] {
            let mcp = program.ends_with("mcp");
            if !mcp && case == "invalid UTF-8" {
                continue;
            }
            let (during, after) = one(program, mcp, case, &dir.join(format!("{}{program}", case.len())));
            let blood = program.starts_with("blood");
            let ok = !blood || after == 0 && during != Some(0);
            bad += !ok as usize;
            println!("{case}: {program}: {} on its way, {after} after{}", during.map_or("-".into(), |n| n.to_string()), if ok { "" } else { "  <- WRONG" });
        }
    }
    let left = ssh(&dir.join("ssh"));
    bad += (left > 0) as usize;
    println!("a private key sent to the SSH agent: {left} after");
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
    let (reply, closes) = (if case == "reply" { format!("{{\"x\":\"{text}\"}}") } else { "{}".into() }, case == "app closes");
    let mut app = App::with(&d.join("a"), move |_| {
        has.send(()).unwrap();
        may.lock().unwrap().recv().unwrap();
        if closes { Act::Close } else { Act::Reply(reply.clone().into_bytes()) }
    });
    if case != "no app" {
        app.start();
    }
    let mut c = proc::command(&bin(program), d, &d.join("a"));
    let scan = Scan::into(&mut c, &d.join("scan"));
    let mut h = proc::Helper::start(&mut c);
    let mut m = match case {
        "reply" => b"{\"id\":1}".to_vec(),
        "invalid UTF-8" => [b"{\"id\":1,\"x\":\"\xff", &s[..], b"\"}"].concat(),
        "near 1 MiB" | "too long" => {
            let pad = " ".repeat(if case == "too long" { MAX } else { MAX - 200 });
            format!("{{\"id\":1,\"x\":\"{text}\"{pad},\"y\":\"{text}\"}}").into_bytes()
        }
        _ => format!("{{\"id\":1,\"x\":\"{text}\"}}").into_bytes(),
    };
    m = if mcp { [&m[..], b"\n"].concat() } else { [&(m.len() as u32).to_ne_bytes()[..], &m].concat() };
    let refused = case == "no app" || case == "too long";
    h.send(&m);
    let mut during = None;
    if !refused {
        told.recv().unwrap();
        if case != "reply" {
            during = Some(scan.count(&s));
        }
        tell.send(()).unwrap();
    }
    if refused && !mcp && case == "too long" {
        // The host ends at a message past the limit: nothing left to look at.
        h.end();
        return (None, 0);
    }
    h.wait_out(|o| o.ends_with(if mcp { b"}\n" } else { b"}" }), "a reply");
    // A moment, for the wipe after the reply went out.
    std::thread::sleep(std::time::Duration::from_millis(30));
    let after = scan.count(&s);
    h.end();
    app.finish();
    (during, after)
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
