//! Documents to compare the readers on: mostly JSON, with much of what
//! readers differ in, and some of them damaged.

use serde_json::Value;
use vb_kit::Rng;

/// Tokens that readers disagree on, for a place in a damaged document.
const ODD: [&str; 24] = [
    "\\ud800", "\\udc00", "\\ud83d\\ude00", "\\u", "\\", "\"", "1e400", "-0", "01", "\u{feff}", "\n", "\u{1}", "\u{0}", ",", ":",
    "[", "]", "{", "}", "null", "\\/", "\\x", "\u{b}", "e",
];

pub fn number(r: &mut Rng) -> String {
    let fixed = [
        "0", "-0", "-0.0", "0e0", "-0e-9", "1", "255", "256", "4294967295", "4294967296", "18446744073709551615", "18446744073709551616",
        "-1", "-9223372036854775808", "-9223372036854775809", "1.0", "5e0", "1e308", "1e309", "-1e400", "1e-400", "1e2147483647",
        "1e2147483648", "0e99999999999", "1e-99999999999", "1.7976931348623157e308", "1.7976931348623158e308", "17976931348623157081e289",
        "179769313486231570814e288", "4.9e-324", "2.2250738585072011e-308", "1E+2", "123456789012345678901234567890",
        // Not JSON.
        "01", "+1", ".5", "1.", "1e", "1e+", "-", "0x1", "1_0", "NaN", "Infinity", "--1", "00", "-01",
    ];
    match r.below(10) {
        0..=4 => {
            // The last fourteen are no numbers: seldom.
            let n = if r.chance(1, 30) { fixed.len() } else { fixed.len() - 14 };
            fixed[r.below(n as u64) as usize].into()
        }
        5 | 6 => r.next_u64().to_string(),
        7 => {
            let mut s = String::from(if r.chance(1, 2) { "-" } else { "" });
            s.push(char::from(b'1' + r.below(9) as u8));
            for _ in 0..r.below(330) {
                s.push(char::from(b'0' + r.below(10) as u8));
            }
            s
        }
        8 => format!("{}.{:03}", r.below(1000), r.below(1000)),
        _ => format!("{}.{}e{}{}", r.below(10), r.next_u64(), r.pick(&["", "-", "+"]), r.below(330)),
    }
}

/// `s` as a JSON text, some of its characters as escapes that need none.
pub fn text(r: &mut Rng, s: &str, one_in: u64, out: &mut String) {
    out.push('"');
    for c in s.chars() {
        let must = c == '"' || c == '\\' || c < ' ';
        if !must && !r.chance(1, one_in) {
            out.push(c);
            continue;
        }
        let short = match c {
            '"' => "\\\"",
            '\\' => "\\\\",
            '/' => "\\/",
            '\n' => "\\n",
            '\r' => "\\r",
            '\t' => "\\t",
            '\u{8}' => "\\b",
            '\u{c}' => "\\f",
            _ => "",
        };
        if !short.is_empty() && r.chance(2, 3) {
            out.push_str(short);
            continue;
        }
        let mut units = [0u16; 2];
        for u in c.encode_utf16(&mut units) {
            let hex = if r.chance(1, 2) { format!("\\u{u:04x}") } else { format!("\\u{u:04X}") };
            out.push_str(&hex);
        }
    }
    out.push('"');
}

fn any_text(r: &mut Rng, out: &mut String) {
    let n = *r.pick(&[0, 1, 3, 10, 15, 16, 17, 23, 24, 47, 130]);
    let mut s = String::new();
    while s.len() < n {
        s.push(*r.pick(&['a', 'b', 'z', '0', ' ', '"', '\\', '/', '\n', '\t', '\u{8}', '\u{c}', '\u{1}', '\u{7f}', 'é', '€', '\u{fffd}', '😀', '\u{10ffff}']));
    }
    let one_in = *r.pick(&[1, 3, 20]);
    text(r, &s, one_in, out);
    if r.chance(1, 40) {
        // Half of a pair, or an escape cut short, at the end of the text.
        out.pop();
        out.push_str(r.pick(&["\\ud800", "\\udfff", "\\ud800\\u0041", "\\ud800\\ud800\\udc00", "\\ud800x", "\\u12", "\\q", "\\uD83D\\uDE00"]));
        out.push('"');
    }
}

fn space(r: &mut Rng, out: &mut String) {
    if r.chance(1, 8) {
        out.push_str(r.pick(&[" ", "\n", "\t", "\r", "  ", "\n    "]));
    }
}

const NAMES: [&str; 8] = ["a", "b", "c", "d", "e", "f", "n", "x"];

pub fn value(r: &mut Rng, depth: u64, out: &mut String) {
    space(r, out);
    match r.below(if depth == 0 { 7 } else { 13 }) {
        0 => out.push_str("null"),
        1 => out.push_str(if r.chance(1, 2) { "true" } else { "false" }),
        2 | 3 => out.push_str(&number(r)),
        4..=6 => any_text(r, out),
        7 | 8 => {
            out.push('[');
            for i in 0..r.below(5) {
                if i > 0 {
                    out.push(',');
                }
                value(r, depth - 1, out);
            }
            out.push(']');
        }
        9 if r.chance(1, 20) => deep(r, out),
        _ => {
            out.push('{');
            for i in 0..r.below(6) {
                if i > 0 {
                    out.push(',');
                }
                name(r, out);
                value(r, depth - 1, out);
            }
            out.push('}');
        }
    }
    space(r, out);
}

fn name(r: &mut Rng, out: &mut String) {
    space(r, out);
    if r.chance(1, 10) {
        any_text(r, out);
    } else {
        let n = *r.pick(&NAMES);
        text(r, n, 8, out);
    }
    space(r, out);
    out.push(':');
}

/// Brackets in brackets, near serde_json's limit or far past it.
fn deep(r: &mut Rng, out: &mut String) {
    let n = if r.chance(1, 20) { 3000 } else { 115 + r.below(20) } as usize;
    if r.chance(1, 2) {
        out.push_str(&"[".repeat(n));
        out.push_str(&"]".repeat(n));
    } else {
        out.push_str(&"{\"a\":".repeat(n));
        out.push('1');
        out.push_str(&"}".repeat(n));
    }
}

/// Mostly a `Shape`, its members of the right type more often than not.
fn shape(r: &mut Rng, out: &mut String) {
    let array = r.chance(1, 8);
    out.push(if array { '[' } else { '{' });
    let count = if array { r.below(8) } else { 1 + r.below(8) };
    for i in 0..count {
        if i > 0 {
            out.push(',');
        }
        let which = if array || i == 0 { i as usize } else { r.below(9) as usize };
        if !array {
            if which < 6 {
                space(r, out);
                text(r, NAMES[which], 8, out);
                out.push(':');
            } else {
                name(r, out);
            }
        }
        if which >= 6 || r.chance(1, 25) {
            value(r, 3, out);
            continue;
        }
        space(r, out);
        match which {
            0 => any_text(r, out),
            1 => out.push_str(&r.next_u64().to_string()),
            2 | 4 if r.chance(1, 5) => out.push_str("null"),
            2 => {
                out.push('[');
                for i in 0..r.below(4) {
                    if i > 0 {
                        out.push(',');
                    }
                    any_text(r, out);
                }
                out.push(']');
            }
            3 => {
                out.push('{');
                for i in 0..r.below(5) {
                    if i > 0 {
                        out.push(',');
                    }
                    name(r, out);
                    any_text(r, out);
                }
                out.push('}');
            }
            4 => {
                out.push_str("{\"a\":");
                any_text(r, out);
                if r.chance(1, 2) {
                    out.push_str(&format!(",\"n\":{}", r.below(300)));
                }
                if r.chance(1, 3) {
                    out.push(',');
                    name(r, out);
                    value(r, 2, out);
                }
                out.push('}');
            }
            _ => out.push_str(if r.chance(1, 2) { "true" } else { "false" }),
        }
        space(r, out);
    }
    out.push(if array { ']' } else { '}' });
}

/// One document, one in `harm` of them damaged.
pub fn document(r: &mut Rng, harm: u64) -> Vec<u8> {
    let mut s = String::new();
    if r.chance(1, 2) {
        shape(r, &mut s);
    } else {
        value(r, 5, &mut s);
    }
    let mut v = s.into_bytes();
    if r.chance(1, harm) {
        damage(r, &mut v);
    }
    v
}

/// Cut short, a byte changed (UTF-8 broken too), or something odd put in.
pub fn damage(r: &mut Rng, v: &mut Vec<u8>) {
    let at = r.below(v.len() as u64 + 1) as usize;
    match r.below(4) {
        0 => v.truncate(at),
        1 => r.damage(v),
        2 => v.extend_from_slice(r.pick(&ODD).as_bytes()),
        _ => {
            let odd = r.pick(&ODD).as_bytes().to_vec();
            v.splice(at..at, odd);
        }
    }
}

/// `v` as another writer might put it: needless escapes, space, members in
/// any order, unknown and repeated ones, a struct as an array.
pub fn mess(r: &mut Rng, v: &Value, out: &mut String) {
    space(r, out);
    match v {
        Value::String(s) => {
            let one_in = *r.pick(&[1, 5, 50, 1000]);
            text(r, s, one_in, out);
        }
        Value::Array(a) => {
            out.push('[');
            for (i, x) in a.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                mess(r, x, out);
            }
            out.push(']');
        }
        Value::Object(o) => {
            let mut all: Vec<(&String, &Value)> = o.iter().collect();
            if r.chance(1, 3) {
                for i in (1..all.len()).rev() {
                    all.swap(i, r.below(i as u64 + 1) as usize);
                }
            }
            if r.chance(1, 60) && !all.is_empty() {
                all.push(all[0]);
            }
            out.push('{');
            for (i, (k, x)) in all.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                text(r, k, 40, out);
                out.push(':');
                if r.chance(1, 200) {
                    value(r, 2, out);
                } else {
                    mess(r, x, out);
                }
            }
            if r.chance(1, 6) {
                if !all.is_empty() {
                    out.push(',');
                }
                out.push_str("\"of_tomorrow\":");
                value(r, 3, out);
            }
            out.push('}');
        }
        _ => out.push_str(&v.to_string()),
    }
    space(r, out);
}
