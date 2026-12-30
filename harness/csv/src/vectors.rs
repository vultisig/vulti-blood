//! vectors/csv.jsonl: one case a line,
//! `{"name":..,"docs":[..]|"raw":"<hex>","out":"<the CSV>"|null,
//! "counts":[logins,codes,passkeys,nul]|null}`: `docs` are the entry
//! documents to frame, `raw` a whole framed input that is not made of UTF-8
//! documents, `out` and `counts` null for no result.

use crate::{frame, gen, reference};
use serde_json::{json, Value};
use std::path::PathBuf;
use vb_kit::{Frame, Reader, Rng};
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
    frame(
        &entries
            .iter()
            .map(|e| serde_json::to_vec(e).unwrap())
            .collect::<Vec<_>>(),
    )
}

/// Documents with a member beside a plain login's, and whether serde takes
/// them: the parts of an entry the CSV does not read, and what serde looks at
/// or passes over.
pub fn checked() -> Vec<(String, bool)> {
    let pass = |k: &str, id: &str, key: &str| {
        format!(
            r#""passkey":{{"rp_id":{k},"credential_id":{id},"user_handle":"00","user_name":"","private_key":{key}}}"#
        )
    };
    let deep = |n: usize| format!("{}{}", "[".repeat(n), "]".repeat(n));
    let code = r#""secret":"AB","issuer":"","account":"","digits":6,"period":30"#;
    let with: Vec<(String, bool)> = vec![
        (format!(r#""new":{}"#, deep(127)), true),
        (format!(r#""new":{}"#, deep(5000)), true),
        (format!(r#""file":{}"#, deep(5000)), false),
        (r#""new":"\ud800""#.into(), true),
        (r#""new":{"\udc00":["\ud800x"]}"#.into(), true),
        (r#""\ud800":1"#.into(), false),
        (r#""\ufffd":1"#.into(), true),
        (r#""new":"\ud80""#.into(), false),
        (r#""new":"\q""#.into(), false),
        (r#""new":1e999"#.into(), true),
        (r#""new":01"#.into(), false),
        (r#""id":"2""#.into(), false),
        (r#""new":1,"new":2"#.into(), true),
        (r#""label":"\ud800""#.into(), false),
        (r#""label":"\ufffd""#.into(), true),
        (r#""label":null"#.into(), false),
        (r#""edit_of":null"#.into(), true),
        (r#""edit_of":1"#.into(), false),
        (r#""created_at":-1"#.into(), false),
        (r#""created_at":-0"#.into(), false),
        (r#""created_at":1.0"#.into(), false),
        (r#""created_at":18446744073709551615"#.into(), true),
        (r#""created_at":18446744073709551616"#.into(), false),
        (r#""retired_at":7"#.into(), true),
        (r#""retired_at":null"#.into(), false),
        (r#""keeps_password":0"#.into(), false),
        (r#""agent_change":true"#.into(), true),
        (r#""note_line":[]"#.into(), false),
        (r#""changes":["a",1]"#.into(), false),
        (r#""changes":["a","b"]"#.into(), true),
        (r#""alt_hosts":{}"#.into(), false),
        (r#""stamps":{"a":1,"a":2}"#.into(), true),
        (r#""stamps":{"a":-1}"#.into(), false),
        (r#""stamps":{"\ud800":1}"#.into(), false),
        (r#""stamps":[]"#.into(), false),
        (r#""second_factor":{"method":"sms"}"#.into(), true),
        (r#""second_factor":["sms","x"]"#.into(), true),
        (r#""second_factor":["sms","x","y"]"#.into(), false),
        (r#""second_factor":{}"#.into(), false),
        (
            r#""password_history":[{"password":"x","replaced_at":1},["y",2]]"#.into(),
            true,
        ),
        (r#""password_history":[{"password":"x"}]"#.into(), false),
        (
            r#""password_history":[{"password":"\udfff","replaced_at":1}]"#.into(),
            false,
        ),
        (
            r#""file":{"label":"","name":"","mime":"","size":1,"blob":"","key":""}"#.into(),
            true,
        ),
        (
            r#""file":{"label":"","name":"","mime":"","size":1,"blob":""}"#.into(),
            false,
        ),
        (r#""file":["","","",1,"",""]"#.into(), true),
        (r#""file":["","","",1,""]"#.into(), false),
        (r#""file":[]"#.into(), false),
        (r#""file":true"#.into(), false),
        (
            r#""item":{"kind":"x","fields":{"a":"b","a":"c"},"title":"t"}"#.into(),
            true,
        ),
        (r#""item":{"kind":"x","fields":{"a":1}}"#.into(), false),
        (r#""item":{"kind":"x","kind":"y"}"#.into(), false),
        (r#""item":["x"]"#.into(), true),
        (pass("\"a\"", "\"0aFf\"", "\"\""), true),
        (pass("\"a\"", "\"0aF\"", "\"\""), false),
        (pass("\"a\"", "\"0g\"", "\"\""), false),
        (pass("\"a\"", r#""\u0030a""#, "\"\""), true),
        (pass("\"a\"", "\"\"", "null"), false),
        (pass("1", "\"\"", "\"\""), false),
        (format!(r#""totp":{{{code},"piece":256}}"#), false),
        (format!(r#""totp":{{{code},"piece":0}}"#), true),
        (format!(r#""totp":{{{code},"alone":null}}"#), false),
        (format!(r#""totp":{{{code},"fixed":1}}"#), false),
        (format!(r#""totp":{{{code},"digits":6}}"#), false),
        (
            format!(r#""totp":{{{code},"algorithm":{{"Sha256":null}}}}"#),
            true,
        ),
        (
            format!(r#""totp":{{{code},"algorithm":{{"Sha256":1}}}}"#),
            false,
        ),
        (
            format!(r#""totp":{{{code},"algorithm":{{"Sha256":null,"Sha1":null}}}}"#),
            false,
        ),
        (format!(r#""totp":{{{code},"algorithm":{{}}}}"#), false),
        (
            r#""totp":["AB","i","a",6,30,"Sha512",0,false,false]"#.into(),
            true,
        ),
        (r#""totp":["AB","i","a",6]"#.into(), false),
    ];
    let mut all: Vec<(String, bool)> = with
        .into_iter()
        .map(|(m, ok)| {
            (format!(r#"{{"id":"1","host":"h","username":"u","password":"p","notes":"n","quick":true,"updated_at":1,{m}}}"#), ok)
        })
        .collect();
    // The whole entry as an array.
    all.push((r#"["1","h","u","p","n",true,0,1,false]"#.into(), true));
    all.push((r#"["1","h","u","p","n",true,0]"#.into(), false));
    all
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
        add(
            format!("awkward {i}, no code"),
            framed(&[one("a.com", a, a, a)]),
        );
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
        add(
            format!("is_login {bits:07b}"),
            frame(&[serde_json::to_vec(&v).unwrap()]),
        );
    }
    // Malformed, or odd but taken.
    let ok = r#"{"id":"1","host":"h","username":"u","password":"p","notes":"n","quick":true,"updated_at":1"#;
    let totp = |s: &str| format!("{ok},\"totp\":{s}}}");
    let docs = [
        String::new(),
        "null".into(),
        "[]".into(),
        "{}".into(),
        "\"x\"".into(),
        ok.into(),
        format!("{ok}}}"),
        format!("{ok}}}}}"),
        format!("{ok},}}"),
        format!(" \n{ok}}}\t "),
        format!("\u{feff}{ok}}}"),
        ok.replace("\"host\":\"h\",", "") + "}",
        ok.replace("\"notes\":\"n\",", "") + "}",
        ok.replace("\"p\"", "null") + "}",
        ok.replace("\"p\"", "7") + "}",
        ok.replace("\"p\"", "\"\\ud800\"") + "}",
        ok.replace("\"p\"", "\"\\ud83d\\ude00\\u0000\\/\\b\\f\"") + "}",
        ok.replace("\"p\"", "\"\\x\"") + "}",
        ok.replace("\"p\"", "\"a\nb\"") + "}",
        ok.replace("host", "h\\u006fst") + "}",
        format!("{ok},\"deleted\":null}}"),
        format!("{ok},\"deleted\":1}}"),
        format!("{ok},\"deleted\":true}}"),
        format!("{ok},\"login_url\":null}}"),
        format!("{ok},\"login_url\":5}}"),
        format!("{ok},\"file\":null,\"item\":null,\"passkey\":null}}"),
        format!("{ok},\"new\":{{\"host\":[1,2,{{\"password\":null}}]}}}}"),
        totp("null"),
        totp("{}"),
        totp("5"),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":30}"#),
        totp(
            r#"{"secret":"a","issuer":"i","account":"b","digits":255,"period":4294967295,"algorithm":"Sha512"}"#,
        ),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":256,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":-1,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":-0,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6.0,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6e0,"period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":"6","period":30}"#),
        totp(r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":4294967296}"#),
        totp(
            r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":30,"algorithm":"sha1"}"#,
        ),
        totp(
            r#"{"secret":"a","issuer":"i","account":"b","digits":6,"period":30,"algorithm":null}"#,
        ),
        totp(r#"{"issuer":"i","account":"b","digits":6,"period":30}"#),
    ];
    for (i, (d, _)) in checked().iter().enumerate() {
        add(format!("checked {i}"), frame(&[d]));
    }
    for (i, d) in docs.iter().enumerate() {
        add(format!("document {i}"), frame(&[d]));
    }
    add(
        "not UTF-8".into(),
        frame(&[ok
            .replace("\"p\"", "\"@@\"")
            .replace("@@", "\u{1}")
            .bytes()
            .map(|b| if b == 1 { 0xff } else { b })
            .chain(*b"}")
            .collect::<Vec<u8>>()]),
    );
    let good = frame(&[format!("{ok}}}")]);
    add("empty input".into(), vec![]);
    add("three bytes".into(), vec![0, 0, 0]);
    add("trailing byte".into(), [&good[..], &[0]].concat());
    add("one short".into(), good[..good.len() - 1].to_vec());
    add("count too large".into(), [&[2u8][..], &good[1..]].concat());
    add("count of 4294967295".into(), vec![255; 4]);
    add(
        "length of 4294967295".into(),
        [&[1u8, 0, 0, 0][..], &[255; 4]].concat(),
    );
    // Random lists.
    let mut r = Rng::new(0xC5F);
    for i in 0..220 {
        let n = r.range(1, 7) as usize;
        add(format!("random {i}"), gen::list(&mut r, n));
    }
    for i in 0..40 {
        add(
            format!("broken document {i}"),
            frame(&[gen::broken_doc(&mut r)]),
        );
        add(format!("broken frame {i}"), gen::broken_frame(&mut r));
    }
    add("everyday 3000".into(), gen::everyday(3000));
    // What login_page.rs reads otherwise since 3a7e3be2.
    let with = |p: String| framed(&[Entry { login_url: Some(p), ..one("a.com", "u", "p", "") }]);
    for (i, p) in gen::HOST_PAGES.iter().enumerate() {
        add(format!("host page {i}"), with(p.to_string()));
    }
    for n in 2047..2059 {
        for start in ["https://example.com/", "example.com/"] {
            add(format!("a page of {n} bytes, {start}"), with(format!("{start}{}", "a".repeat(n - start.len()))));
        }
    }
    for i in 0..200 {
        add(format!("random host page {i}"), with(gen::host_page(&mut r)));
    }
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
        let out = reference(0, &c.input).map(|b| String::from_utf8(b).unwrap());
        let counts = reference(1, &c.input).map(|b| {
            let mut r = Reader::new(&b);
            let n = [(); 4].map(|_| r.u32().unwrap());
            assert_eq!(&b[r.pos()..], out.as_ref().unwrap().as_bytes());
            n
        });
        let line = match docs(&c.input) {
            Some(d) => json!({"name": c.name, "docs": d, "out": out, "counts": counts}),
            None => {
                let hex: String = c.input.iter().map(|b| format!("{b:02x}")).collect();
                json!({"name": c.name, "raw": hex, "out": out, "counts": counts})
            }
        };
        s.push_str(&line.to_string());
        s.push('\n');
    }
    s
}

/// A case of the file: its name, the input, and each operation's answer.
pub type Answered = (String, Vec<u8>, [Option<Vec<u8>>; 2]);

pub fn read() -> Vec<Answered> {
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
                    &v["docs"]
                        .as_array()
                        .unwrap()
                        .iter()
                        .map(|d| d.as_str().unwrap())
                        .collect::<Vec<_>>(),
                ),
            };
            let text = v["out"].as_str().map(|s| s.as_bytes().to_vec());
            let export = text.as_ref().map(|t| {
                let mut f = Frame::new();
                for n in v["counts"].as_array().unwrap() {
                    f.u32(n.as_u64().unwrap() as u32);
                }
                f.raw(t);
                f.into_vec()
            });
            (
                v["name"].as_str().unwrap().to_string(),
                input,
                [text, export],
            )
        })
        .collect()
}
