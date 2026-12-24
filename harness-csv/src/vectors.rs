//! vectors/csv.jsonl: one case a line,
//! `{"name":..,"docs":[..]|"raw":"<hex>","out":"<the CSV>"|null}`: `docs`
//! are the entry documents to frame, `raw` a whole framed input that is
//! not made of UTF-8 documents, `out` null for no result.

use crate::{frame, gen, reference};
use serde_json::{json, Value};
use std::path::PathBuf;
use vb_kit::{Reader, Rng};
use vulti_core::totp::{Algorithm, Totp};
use vulti_core::vault::Entry;

pub struct Case {
    pub name: String,
    pub input: Vec<u8>,
}

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/csv.jsonl")
}

fn one(host: &str, user: &str, pw: &str, notes: &str) -> Entry {
    Entry {
        id: "x".into(),
        host: host.into(),
        username: user.into(),
        password: pw.into(),
        notes: notes.into(),
        ..Entry::default()
    }
}

fn framed(entries: &[Entry]) -> Vec<u8> {
    frame(&entries.iter().map(|e| serde_json::to_vec(e).unwrap()).collect::<Vec<_>>())
}

/// Every case, the same on every run.
pub fn cases() -> Vec<Case> {
    let mut all = Vec::new();
    let mut add = |name: String, input: Vec<u8>| all.push(Case { name, input });
    add("no entries".into(), framed(&[]));
    // Each awkward value in every column.
    for (i, a) in gen::AWKWARD.iter().enumerate() {
        let mut e = one(a, a, a, a);
        e.totp = Some(Totp {
            secret: a.to_string(),
            issuer: a.to_string(),
            account: a.to_string(),
            digits: 6,
            period: 30,
            algorithm: Algorithm::Sha1,
            piece: 0,
            alone: false,
            fixed: false,
        });
        add(format!("awkward {i}"), framed(&[e]));
        add(format!("awkward {i}, no code"), framed(&[one("a.com", a, a, a)]));
    }
    for (i, p) in gen::PAGES.iter().enumerate() {
        let mut e = one("a.com", "u", "p", "");
        e.login_url = Some(p.to_string());
        add(format!("login page {i}"), framed(&[e]));
    }
    // What is a login: every combination of what is_login asks.
    for bits in 0..128u32 {
        let on = |b: u32| bits & (1 << b) != 0;
        let mut v = serde_json::to_value(one(
            if on(0) { "a.com" } else { "" },
            "u",
            if on(1) { "p" } else { "" },
            "n",
        ))
        .unwrap();
        if on(2) {
            v["totp"] = json!({"secret":"AB","issuer":"","account":"","digits":6,"period":30});
        }
        if on(3) {
            v["passkey"] = json!({"rp_id":"a.com","credential_id":"00","user_handle":"00","user_name":"","private_key":"00"});
        }
        if on(4) {
            v["file"] = json!({"label":"","name":"","mime":"","size":0,"blob":"","key":""});
        }
        if on(5) {
            v["item"] = json!({"kind":"card"});
        }
        v["deleted"] = json!(on(6));
        add(format!("is_login {bits:07b}"), frame(&[serde_json::to_vec(&v).unwrap()]));
    }
    // Malformed, or odd but taken.
    let ok = r#"{"id":"1","host":"h","username":"u","password":"p","notes":"n","quick":true,"updated_at":1"#;
    let totp = |s: &str| format!("{ok},\"totp\":{s}}}");
    let docs = [
        String::new(), "null".into(), "[]".into(), "{}".into(), "\"x\"".into(), ok.into(), format!("{ok}}}"),
        format!("{ok}}}}}"), format!("{ok},}}"), format!(" \n{ok}}}\t "), format!("\u{feff}{ok}}}"),
        ok.replace("\"host\":\"h\",", "") + "}", ok.replace("\"notes\":\"n\",", "") + "}",
        ok.replace("\"p\"", "null") + "}", ok.replace("\"p\"", "7") + "}",
        ok.replace("\"p\"", "\"\\ud800\"") + "}", ok.replace("\"p\"", "\"\\ud83d\\ude00\\u0000\\/\\b\\f\"") + "}",
        ok.replace("\"p\"", "\"\\x\"") + "}", ok.replace("\"p\"", "\"a\nb\"") + "}",
        ok.replace("host", "h\\u006fst") + "}", format!("{ok},\"deleted\":null}}"), format!("{ok},\"deleted\":1}}"),
        format!("{ok},\"deleted\":true}}"), format!("{ok},\"login_url\":null}}"), format!("{ok},\"login_url\":5}}"),
        format!("{ok},\"file\":null,\"item\":null,\"passkey\":null}}"),
        format!("{ok},\"new\":{{\"host\":[1,2,{{\"password\":null}}]}}}}"),
        totp("null"), totp("{}"), totp("5"),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":255,"period":4294967295,"algorithm":"Sha512"}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":256,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":-1,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":-0,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6.0,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6e0,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":"6","period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":4294967296}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":30,"algorithm":"sha1"}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":30,"algorithm":null}"#),
        totp(r#"{"issuer":"i","account":"b","digits":6,"period":30}"#),
    ];
    for (i, d) in docs.iter().enumerate() {
        add(format!("document {i}"), frame(&[d]));
    }
    add("not UTF-8".into(), frame(&[ok.replace("\"p\"", "\"@@\"").replace("@@", "\u{1}").bytes()
        .map(|b| if b == 1 { 0xff } else { b }).chain(*b"}").collect::<Vec<u8>>()]));
    let good = frame(&[format!("{ok}}}")]);
    add("empty input".into(), vec![]);
    add("three bytes".into(), vec![0, 0, 0]);
    add("trailing byte".into(), [&good[..], &[0]].concat());
    add("one short".into(), good[..good.len() - 1].to_vec());
    add("count too large".into(), [&[2u8][..], &good[1..]].concat());
    add("count of 4294967295".into(), vec![255; 4]);
    add("length of 4294967295".into(), [&[1u8, 0, 0, 0][..], &[255; 4]].concat());
    // Random lists.
    let mut r = Rng::new(0xC5F);
    for i in 0..220 {
        let n = r.range(1, 7) as usize;
        add(format!("random {i}"), gen::list(&mut r, n));
    }
    for i in 0..40 {
        add(format!("broken document {i}"), frame(&[gen::broken_doc(&mut r)]));
        add(format!("broken frame {i}"), gen::broken_frame(&mut r));
    }
    add("everyday 3000".into(), gen::everyday(3000));
    all
}

/// The input as documents, when it is well framed and UTF-8.
fn docs(input: &[u8]) -> Option<Vec<&str>> {
    let mut r = Reader::new(input);
    let n = r.count()?;
    let mut v = Vec::new();
    for _ in 0..n {
        v.push(r.str()?);
    }
    r.finished().then_some(v)
}

/// The file's text, from the reference.
pub fn text() -> String {
    let mut s = String::new();
    for c in cases() {
        let out = reference(&c.input).map(|b| String::from_utf8(b).unwrap());
        let line = match docs(&c.input) {
            Some(d) => json!({"name": c.name, "docs": d, "out": out}),
            None => {
                let hex: String = c.input.iter().map(|b| format!("{b:02x}")).collect();
                json!({"name": c.name, "raw": hex, "out": out})
            }
        };
        s.push_str(&line.to_string());
        s.push('\n');
    }
    s
}

/// The file's cases: name, input, answer.
pub fn read() -> Vec<(String, Vec<u8>, Option<Vec<u8>>)> {
    let text = std::fs::read_to_string(path()).expect("vectors/csv.jsonl");
    text.lines()
        .map(|l| {
            let v: Value = serde_json::from_str(l).unwrap();
            let input = match v.get("raw") {
                Some(h) => {
                    let h = h.as_str().unwrap();
                    (0..h.len() / 2)
                        .map(|i| u8::from_str_radix(&h[2 * i..2 * i + 2], 16).unwrap())
                        .collect()
                }
                None => frame(
                    &v["docs"].as_array().unwrap().iter().map(|d| d.as_str().unwrap()).collect::<Vec<_>>(),
                ),
            };
            let out = v["out"].as_str().map(|s| s.as_bytes().to_vec());
            (v["name"].as_str().unwrap().to_string(), input, out)
        })
        .collect()
}
