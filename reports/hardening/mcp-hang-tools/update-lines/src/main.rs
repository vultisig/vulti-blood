//! Which lines of `mcp update 25 23` are answered differently before and after dda31b4, with no Mac:
//! the harness's own generator, the Swift PassingId of 22917303 written out in Rust, and the real vulti-relay.
//! VULTI is a checkout of 8261e5a with `cargo build -p vulti-relay` done, and `vulti` beside this file links to it:
//!   ln -s $VULTI vulti && cp $VULTI/Cargo.lock . && cargo run --release
#![allow(dead_code)]
#[path="../../../../../harness-helpers/src/gen.rs"] mod gen;
#[path="../vulti/crates/vulti-relay/src/json.rs"] mod json;
use vb_kit::Rng; use std::io::Write;
const MAX: usize = 1<<20;
fn hash(seed: u64, bytes: &[u8]) -> u64 { let mut h = 0xcbf29ce484222325 ^ seed.wrapping_mul(0x9E3779B97F4A7C15); for b in bytes { h = (h ^ *b as u64).wrapping_mul(0x100000001b3); } h ^ (h >> 29) }
enum Step { Sync(String) }
#[derive(Clone, Copy, PartialEq)] enum Kind { Update, Rust }
fn sync(r: &mut Rng) -> Step {
    loop {
        // One that is JSON: only that is sure of an answer.
        let l = gen::request(r, Some("\"SYNC\"".into()));
        if serde_json::from_str::<&serde_json::value::RawValue>(&l).is_ok() {
            return Step::Sync(l + "\n");
        }
    }
}
fn too_long(r: &mut Rng, broken: bool) -> Vec<u8> {
    let over = *r.pick(&[3, 1 << 16, 1 << 17, 2 << 20]);
    let n = MAX + 1 + r.below(over) as usize;
    let id = gen::json(r, 1);
    let (a, z) = match r.below(5) {
        0 => ("{\"x\":\"".into(), "\"}".into()),
        1 => ("{\"x\":\"".into(), format!("\",\"id\":{id}}}")),
        2 => (format!("{{\"params\":{{\"id\":{id}}},\"x\":\""), "\"}".into()),
        // Ends as nothing does.
        3 if broken => (format!("{{\"id\":{id},\"x\":\""), String::new()),
        _ => (format!("{{\"id\":{id},\"x\":\""), "\"}".into()),
    };
    [a.as_bytes(), &vec![b'a'; n.saturating_sub(a.len() + z.len())], z.as_bytes()].concat()
}
fn a_line(r: &mut Rng, kind: Kind) -> Vec<u8> {
    let id = r.chance(2, 3).then(|| gen::json(r, 1));
    let l = gen::request(r, id);
    match r.below(12) {
        0 => {
            let b = gen::damage(r, &l);
            if kind == Kind::Rust && std::str::from_utf8(&b).is_err() { l.into_bytes() } else { b }
        }
        1 => ["", " ", "\t \t", "\r", if kind == Kind::Rust { "" } else { "\u{3000}" }][r.below(5) as usize].into(),
        2 if r.chance(1, 6) => {
            let mut b = l.trim_end().trim_end_matches('}').as_bytes().to_vec();
            b.extend(b" ".repeat((MAX - b.len().min(MAX) - 1).saturating_sub(r.below(200) as usize)));
            b.push(b'}');
            b
        }
        3 if r.chance(1, 4) => too_long(r, kind != Kind::Rust),
        _ => l.into_bytes(),
    }
}
/// apple/MCP/main.swift at 22917303, PassingId.
fn old(line: &[u8]) -> Option<String> {
    #[derive(PartialEq)] enum P { Before, Name, Id, Other, After }
    let (mut part, mut depth, mut ins, mut esc, mut kept, mut id) = (P::Before, 0i64, false, false, Vec::<u8>::new(), None);
    fn keep(part: &mut P, kept: &mut Vec<u8>, id: &mut Option<String>, c: u8) {
        if *part != P::Name && *part != P::Id { return }
        if kept.len() >= MAX - 3 { if *part == P::Id { *id = None } *part = P::Other; return }
        kept.push(c)
    }
    fn ended(part: &P, kept: &[u8], id: &mut Option<String>) { if *part == P::Id { *id = json::request_id(&[kept, b"}"].concat()).map(str::to_owned) } }
    for &c in line {
        if part == P::After { break }
        if ins { if esc { esc = false } else if c == b'\\' { esc = true } else if c == b'"' { ins = false } keep(&mut part,&mut kept,&mut id,c); continue }
        let space = matches!(c, b' '|9|10|13);
        if part == P::Before { if space { continue } if c != b'{' { part = P::After; continue } depth = 1; kept.clear(); part = P::Name; keep(&mut part,&mut kept,&mut id,b'{'); continue }
        match c {
            b'"' => ins = true,
            b'{'|b'[' => depth += 1,
            b'}'|b']' => { depth -= 1; if depth == 0 { ended(&part,&kept,&mut id); part = P::After; continue } }
            b',' if depth == 1 => { ended(&part,&kept,&mut id); kept.clear(); part = P::Name; keep(&mut part,&mut kept,&mut id,b'{'); continue }
            b':' if part == P::Name => { let t = [&kept[..], b":7}"].concat(); part = if json::request_id(&t) == Some("7") { P::Id } else { P::Other } }
            _ => if space && part == P::Name { continue }
        }
        keep(&mut part,&mut kept,&mut id,c)
    }
    id
}
fn relay(line: &[u8]) -> String {
    let d = std::env::temp_dir().join("update-lines"); std::fs::create_dir_all(&d).unwrap(); let d = d.display().to_string();
    let mut p = std::process::Command::new("vulti/target/debug/vulti-relay").arg("mcp").env_clear().env("HOME", &d).env("VULTI_AGENT_SOCKET", format!("{d}/none.sock"))
        .stdin(std::process::Stdio::piped()).stdout(std::process::Stdio::piped()).spawn().unwrap();
    let mut i = p.stdin.take().unwrap(); i.write_all(line).unwrap(); i.write_all(b"\n").unwrap(); drop(i);
    let out = String::from_utf8(p.wait_with_output().unwrap().stdout).unwrap();
    let a = "{\"jsonrpc\":\"2.0\",\"id\":"; let z = ",\"error\":{\"code\":-32600,\"message\":\"Message too large: 1 MiB at most\"}}\n";
    out.strip_prefix(a).and_then(|o| o.strip_suffix(z)).unwrap_or(&format!("OTHER {out:?}")).into()
}
fn main() {
    let seed = 23; let (mut lines, mut large) = (0, 0);
    for k in 0..25u64 {
        let mut r = Rng::new(hash(seed, &k.to_le_bytes()));
        let _ = r.chance(4, 5); let mut delta = 0i64;
        for i in 0..r.range(1, 10) {
            for j in 0..r.below(30) {
                lines += 1;
                let mut l = a_line(&mut r, Kind::Update);
                if r.chance(1, 8) {
                    l = gen::request(&mut r, Some(format!("\"cut-{i}-{j}.\""))).into_bytes();
                    if r.chance(1, 6) { l = [&l[..], &vec![b' '; r.below((MAX - l.len()) as u64) as usize]].concat(); }
                }
                let crlf = r.chance(1, 8);
                let t: &[u8] = if !crlf { l.strip_suffix(b"\r").unwrap_or(&l) } else { &l };
                if t.len() <= MAX { continue }
                large += 1;
                let (o, n) = (old(t).unwrap_or("null".into()), relay(&l));
                let mut p = json::PassingId::new(); p.read(t);
                assert_eq!(p.id().unwrap_or("null"), n, "scanner and the relay itself");
                let valid = serde_json::from_slice::<&serde_json::value::RawValue>(t).is_ok();
                if o != n {
                    delta += n.len() as i64 - o.len() as i64;
                    let show = |b: &[u8]| String::from_utf8_lossy(b).replace('\t', "\\t").replace('\r', "\\r");
                    println!("session {k}: {} bytes, valid JSON {valid}, starts {:?} ends {:?}\n    old id {o:?} ({} bytes), new {n}", t.len(), show(&t[..t.len().min(48)]), show(&t[t.len()-12..]), o.len());
                } else if !valid && n != "null" { println!("session {k}: broken but answered {n}") }
            }
            let _ = sync(&mut r);
            if r.chance(1, 3) { r.chance(1, 2); }
            if r.chance(1, 3) {}
        }
        if delta != 0 { println!("  => session {k}: new stdout is {delta:+} bytes") }
    }
    println!("{lines} lines, {large} too large");
}
