//! Seeded lines and messages: JSON-RPC as clients send it, and what they never
//! should.
use vb_kit::Rng;

pub fn json(r: &mut Rng, depth: u32) -> String {
    match r.below(if depth == 0 { 7 } else { 10 }) {
        0 => ["true", "false", "null"][r.below(3) as usize].into(),
        1 => r.below(1000).to_string(),
        2 => format!("-{}", r.next_u64() >> r.range(12, 60)),
        3 => format!("{}.{}", r.below(50), ["5", "25", "0", "125"][r.below(4) as usize]),
        4 => format!("{}e{}", r.range(1, 9), ["3", "+2", "-1", "10", "-7"][r.below(5) as usize]),
        5 | 6 => text(r),
        7 => format!("[{}]", list(r, |r| json(r, depth - 1))),
        _ => {
            // Names of their own: which of two equal ones counts is the reader's choice.
            let mut k = 0;
            let members = list(r, |r| {
                k += 1;
                format!("\"{k}{}{}:{}", &text(r)[1..], space(r), json(r, depth - 1))
            });
            format!("{{{members}}}")
        }
    }
}

fn list(r: &mut Rng, mut one: impl FnMut(&mut Rng) -> String) -> String {
    let n = r.below(4);
    let mut v: Vec<String> = (0..n).map(|_| format!("{}{}{}", space(r), one(r), space(r))).collect();
    if n > 0 && r.chance(1, 12) {
        v.push(String::new());
    }
    v.join(",")
}

fn space(r: &mut Rng) -> &'static str {
    ["", "", "", "", " ", "  ", "\t", "\r"][r.below(8) as usize]
}

pub fn text(r: &mut Rng) -> String {
    let n = if r.chance(1, 30) { r.below(6000) } else { r.below(12) };
    let mut s = String::from("\"");
    for _ in 0..n {
        match r.below(24) {
            0 => s.push_str(["\\n", "\\\"", "\\\\", "\\/", "\\b", "\\f", "\\r", "\\t"][r.below(8) as usize]),
            1 => s.push_str(&format!("\\u{:04x}", r.range(1, 0xD7FF))),
            2 => s.push_str("\\uD83D\\ude00"),
            3 => s.push(char::from_u32(r.range(0x80, 0xD7FF) as u32).unwrap()),
            4 => s.push('😀'),
            _ => s.push(r.range(b'a' as u64, b'z' as u64) as u8 as char),
        }
    }
    s.push('"');
    s
}

const METHODS: [&str; 6] = ["initialize", "tools/list", "tools/call", "notifications/initialized", "ping", "initialized"];

/// One request (without its line break), with `id` when given.
pub fn request(r: &mut Rng, id: Option<String>) -> String {
    let method = METHODS[r.below(6) as usize];
    let method = if r.chance(1, 10) { method.bytes().map(|b| format!("\\u{b:04x}")).collect() } else { method.to_string() };
    let mut members = vec!["\"jsonrpc\":\"2.0\"".to_string(), format!("\"method\":\"{method}\"")];
    if let Some(id) = id {
        members.push(format!("{}{}:{}{id}", ["\"id\"", "\"\\u0069d\""][r.chance(1, 9) as usize], space(r), space(r)));
    }
    if r.chance(1, 2) {
        members.push(format!("\"params\":{}", json(r, 4)));
    }
    if r.chance(1, 20) {
        members.push("\"method\":\"initialize\"".into());
    }
    let k = r.below(members.len() as u64) as usize;
    members.rotate_left(k);
    let comma = if r.chance(1, 20) { "," } else { "" };
    format!("{}{{{}{comma}}}{}", space(r), members.join(","), space(r))
}

const ODD: &[u8] = b"{}[],:\"\\0123456789eE+-. tfn\x00\x01\x7f\x80\xc2\xe2\xed\xf0\xf5\xff";

/// Something wrong with a line, or with its bytes.
pub fn damage(r: &mut Rng, line: &str) -> Vec<u8> {
    let mut b = line.as_bytes().to_vec();
    for _ in 0..=r.below(3) {
        if b.is_empty() {
            break;
        }
        let at = r.below(b.len() as u64) as usize;
        match r.below(6) {
            0 => {
                b.remove(at);
            }
            1 => b[at] = r.below(256) as u8,
            2 => b.insert(at, *r.pick(ODD)),
            3 => b.truncate(at),
            4 => {
                let end = (at + r.below(12) as usize).min(b.len());
                let part = b[at..end].to_vec();
                b.splice(at..at, part);
            }
            _ => {
                let j = r.below(b.len() as u64) as usize;
                b.swap(at, j);
            }
        }
    }
    b.retain(|c| *c != b'\n');
    b
}
