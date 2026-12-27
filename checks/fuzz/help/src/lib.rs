//! FZ=<target> ./help [libFuzzer's options] corpus/<target>
//!
//! mcp     lines of an AI program at vulti-agent, over a made-up vault whose owner answers: every reply has to be one line of JSON-RPC with
//!         the request's id, and to hold no password the owner has not granted.
//! member  the relays' finder of one JSON member, beside serde_json.
use std::cell::RefCell;
use std::sync::OnceLock;
use vb_helpers::core::{World, VERSION};

extern "C" {
    fn blood_last_trap_code() -> i32;
    fn vb_agent_run(dir: *const u8, dir_len: u64, name: *const u8, name_len: u64, version: *const u8, version_len: u64) -> i32;
    fn fz_member(key: *const u8, key_len: usize, b: *const u8, len: usize, out: *mut u64, cap: usize) -> i32;
}

thread_local! {
    static WORLD: RefCell<Option<World>> = const { RefCell::new(None) };
    static ANSWER: RefCell<Vec<u8>> = const { RefCell::new(vec![]) };
}

/// # Safety
/// As seam/helpers_agent.h.
#[no_mangle]
pub unsafe extern "C" fn vh_agent_call(request: *const u8, n: u64) -> i64 {
    let call = std::slice::from_raw_parts(request, n as usize);
    let f = vb_helpers::core::fields(call);
    let a = WORLD.with(|w| {
        let mut w = w.borrow_mut();
        let w = w.as_mut().unwrap();
        let a = w.frame(call);
        if f[0] == b"harness.reply" { checked(w) }
        a
    });
    ANSWER.with(|x| { *x.borrow_mut() = a; x.borrow().len() as i64 })
}
/// # Safety
/// As seam/helpers_agent.h.
#[no_mangle]
pub unsafe extern "C" fn vh_agent_take(out: *mut u8, cap: u64) {
    ANSWER.with(|x| { let a = x.borrow(); assert!(a.len() as u64 <= cap); std::ptr::copy_nonoverlapping(a.as_ptr(), out, a.len()); });
}

fn stop(why: &str) -> ! { eprintln!("FINDING {}: {why}", TARGET.get().unwrap()); std::process::abort() }

thread_local! {
    /// What a reply might hold before the line came, and all lines so far: what they brought themselves may come back.
    static BEFORE: RefCell<(Vec<String>, Vec<u8>)> = const { RefCell::new((vec![], vec![])) };
}
/// The made-up secrets in it: `pw~` or `pp~`, then twelve hex digits.
fn secrets(b: &[u8]) -> Vec<&[u8]> { b.windows(15).filter(|w| (w.starts_with(b"pw~") || w.starts_with(b"pp~")) && w[3..].iter().all(u8::is_ascii_hexdigit)).collect() }

fn checked(w: &mut World) {
    let Some(r) = w.reply.take() else { return };
    if r.contains(&b'\n') { stop("a reply of more than one line") }
    let Ok(v) = serde_json::from_slice::<Box<serde_json::value::RawValue>>(&r) else { stop("a reply that is no JSON") };
    if !v.get().starts_with("{\"jsonrpc\":\"2.0\",\"id\":") { stop("a reply of another shape") }
    BEFORE.with_borrow(|(may, line)| for s in secrets(&r) {
        if !may.iter().chain(&w.may_show()).any(|m| m.as_bytes().starts_with(s)) && !secrets(line).contains(&s) { stop("a password that nobody granted") }
    });
}

static TARGET: OnceLock<String> = OnceLock::new();

fn mcp(b: &[u8]) {
    let (seed, size) = (b.first().copied().unwrap_or(0) as u64 % 16, b.get(1).copied().unwrap_or(4) as u64 % 9);
    let mut w = World::new(seed, size);
    let mut lines: Vec<Vec<u8>> = b.get(2..).unwrap_or_default().split(|c| *c == b'\n').take(40).map(Into::into).collect();
    lines.reverse();
    w.script = Some(Box::new(move |w: &mut World| { w.happens(); let l = lines.pop(); BEFORE.with_borrow_mut(|b| { b.0 = w.may_show(); b.1.extend(l.iter().flatten()); b.1.push(b'\n'); }); l }));
    WORLD.with(|x| *x.borrow_mut() = Some(w));
    BEFORE.take();
    let dir = format!("/dev/shm/vb-fuzz-{}", std::process::id());
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir(&dir).unwrap();
    let name = "fuzz";
    let ok = unsafe { vb_agent_run(dir.as_ptr(), dir.len() as u64, name.as_ptr(), 4, VERSION.as_ptr(), VERSION.len() as u64) };
    let trap = unsafe { blood_last_trap_code() };
    if ok != 1 || trap != 0 { stop(&format!("trap {trap}")) }
}

fn member(b: &[u8]) {
    const KEYS: [&str; 4] = ["\"id\"", "\"type\"", "\"method\"", "\"error\""];
    let key = KEYS[b.first().copied().unwrap_or(0) as usize % 4];
    let b = b.get(1..).unwrap_or_default();
    let mut at = [0u64; 2];
    let r = unsafe { fz_member(key.as_ptr(), key.len(), b.as_ptr(), b.len(), at.as_mut_ptr(), 2) };
    let trap = unsafe { blood_last_trap_code() };
    if trap != 0 || r == 0 { stop(&format!("trap {trap}")) }
    // Every member in its order, each as it is written.
    struct All<'a>(Vec<(String, &'a serde_json::value::RawValue)>);
    impl<'d> serde::Deserialize<'d> for All<'d> {
        fn deserialize<D: serde::Deserializer<'d>>(d: D) -> Result<Self, D::Error> {
            struct V;
            impl<'d> serde::de::Visitor<'d> for V {
                type Value = All<'d>;
                fn expecting(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result { f.write_str("an object") }
                fn visit_map<A: serde::de::MapAccess<'d>>(self, mut a: A) -> Result<All<'d>, A::Error> { let mut v = vec![]; while let Some(x) = a.next_entry()? { v.push(x); } Ok(All(v)) }
            }
            d.deserialize_map(V)
        }
    }
    let Ok(text) = std::str::from_utf8(b) else { return };
    match (serde_json::from_str::<All>(text), r) {
        (Ok(all), _) => {
            let want = all.0.iter().rev().find(|(k, _)| format!("\"{k}\"") == key).map(|(_, v)| v.get().trim_matches([' ', '\n', '\r', '\t']));
            let got = (r == 1).then(|| &text[at[0] as usize..at[1] as usize]);
            if want != got && !text.contains("\\u") { eprintln!("  serde {want:?}\n  blood {got:?}"); stop("another member") }
        }
        // A name with half a surrogate pair is none to serde; a value serde takes as it is written.
        (Err(e), 1) if !text.contains("\\u") && !e.to_string().contains("recursion") => { eprintln!("  serde {e}\n  blood {:?}", &text[at[0] as usize..at[1] as usize]); stop("found in what is no JSON object") }
        _ => {}
    }
}

/// `FZ_SEEDS=<folder>:<how many>`: lines as harness-helpers makes them.
///
/// # Safety
/// libFuzzer's.
#[no_mangle]
pub unsafe extern "C" fn LLVMFuzzerInitialize(_: *mut i32, _: *mut *mut *mut i8) -> i32 {
    // Here and not at the first input: libFuzzer takes an end there for a crash, and writes one down.
    if !matches!(std::env::var("FZ").as_deref(), Ok("mcp" | "member")) { eprintln!("FZ=<target>:\n  mcp\n  member"); std::process::exit(2) }
    if let Some((dir, n)) = std::env::var("FZ_SEEDS").ok().as_deref().and_then(|s| s.rsplit_once(':')) {
        for i in 0..n.parse::<u64>().unwrap() {
            let (seed, size) = (i % 16, 1 + i % 8);
            let (mut w, mut r) = (World::new(seed, size), vb_kit::Rng::new(i));
            let lines: Vec<String> = (0..1 + i % 9).map(|_| { w.happens(); vb_helpers::agent::line(&mut r, &mut w).replace('\n', " ") }).collect();
            std::fs::write(format!("{dir}/own-{i:05}"), [&[seed as u8, size as u8][..], lines.join("\n").as_bytes()].concat()).unwrap();
        }
        std::process::exit(0)
    }
    0
}

/// # Safety
/// libFuzzer's.
#[no_mangle]
pub unsafe extern "C" fn LLVMFuzzerTestOneInput(d: *const u8, n: usize) -> i32 {
    let t = TARGET.get_or_init(|| std::env::var("FZ").unwrap_or_default());
    let b = if n == 0 { &[][..] } else { std::slice::from_raw_parts(d, n) };
    match t.as_str() {
        "mcp" => mcp(b),
        "member" => member(b),
        _ => unreachable!()
    }
    0
}
