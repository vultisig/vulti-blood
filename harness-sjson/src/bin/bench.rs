//! Speed of blood/sjson beside serde_json, on the same bytes and through the
//! same C signature (reports/crypto/sjson.md). Each row is the median of
//! `VB_RUNS` (31) runs of about 2 ms, taken in turns; the last column is the
//! ratio of the fastest runs, which other work on the machine moves less.
//! `VB_ONLY=<part of a row>` runs those alone, `VB_LOOP=<n>` Blood's side n
//! times over and nothing else (for a profiler).

use serde::de::IgnoredAny;
use std::hint::black_box;
use std::time::Instant;
use vb_kit::{Frame, Rng};
use vb_sjson::{frame, put_value, Blood, Read, Shape};

fn word(r: &mut Rng, n: usize) -> String {
    (0..n).map(|_| *r.pick(b"abcdefghijklmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789") as char).collect()
}

/// A login as the vault has it.
fn login(r: &mut Rng, i: usize) -> String {
    format!(
        r#"{{"id":"{}","host":"site{i}.example.com","username":"{}@example.org","password":"{}","notes":"{}","updated_at":17{:08},"created_at":16{:08},"quick":true,"labels":["work","{}"],"alt_hosts":[],"deleted":false,"totp":null}}"#,
        word(r, 32), word(r, 9), word(r, 20), word(r, 40), r.below(99_999_999), r.below(99_999_999), word(r, 6)
    )
}

fn documents() -> Vec<(&'static str, Vec<u8>)> {
    let r = &mut Rng::new(7);
    let one = login(r, 3);
    let list = |r: &mut Rng, n: usize| format!("[{}]", (0..n).map(|i| login(r, i)).collect::<Vec<_>>().join(","));
    let hundred = list(r, 100);
    let pretty = serde_json::to_string_pretty(&serde_json::from_str::<serde_json::Value>(&hundred).unwrap()).unwrap();
    let slots: Vec<String> = (0..100).map(|_| {
        let hex = |r: &mut Rng, n: usize| (0..n).map(|_| format!("{:02x}", r.below(256))).collect::<String>();
        format!(r#"{{"tag":"{}","sealed":"{}"}}"#, hex(r, 32), hex(r, 296))
    }).collect();
    let slots = format!(r#"{{"v":1,"slots":[{}]}}"#, slots.join(","));
    let numbers: Vec<String> = (0..500).map(|i| if i % 3 == 0 { format!("{}.{}", r.below(1000), r.below(100_000)) } else { r.below(1 << 40).to_string() }).collect();
    let escaped: Vec<String> = (0..100).map(|_| format!(r#""{}\n{}\u00e9{}\"{}""#, word(r, 12), word(r, 9), word(r, 7), word(r, 15))).collect();
    let foreign: Vec<String> = (0..100).map(|i| format!(r#""пароль{i} 密码 é{}""#, word(r, 6))).collect();
    vec![
        ("one login", one.into_bytes()),
        ("100 logins", hundred.into_bytes()),
        ("100 logins, spaced", pretty.into_bytes()),
        ("a quick store, 100 slots of hex", slots.into_bytes()),
        ("500 numbers", format!("[{}]", numbers.join(",")).into_bytes()),
        ("100 texts with escapes", format!("[{}]", escaped.join(",")).into_bytes()),
        ("100 texts not in ASCII", format!("[{}]", foreign.join(",")).into_bytes()),
    ]
}

fn main() {
    let blood = Blood::load_or_skip().expect("the library");
    let only = std::env::var("VB_ONLY").unwrap_or_default();
    let runs: usize = std::env::var("VB_RUNS").map_or(31, |s| s.parse().unwrap());
    let looped: Option<usize> = std::env::var("VB_LOOP").ok().map(|s| s.parse().unwrap());
    let mut out = vec![0u8; 1 << 22];
    println!("{:<58} {:>9} {:>9} {:>6} {:>8}", "microseconds per call", "Blood", "Rust", "ratio", "fastest");
    let mut row = |name: &str, f: Read, json: &[u8], rust: &dyn Fn(&[u8]) -> usize| {
        if !name.contains(&only) {
            return;
        }
        let mut b = || unsafe { f(json.as_ptr(), json.len(), out.as_mut_ptr(), out.len()) as usize };
        if let Some(n) = looped {
            return (0..n).for_each(|_| { black_box(b()); });
        }
        assert_eq!(b(), rust(json), "{name}: the answers' lengths");
        let time = |f: &mut dyn FnMut() -> usize, times: usize| {
            let t = Instant::now();
            for _ in 0..times {
                black_box(f());
            }
            t.elapsed().as_secs_f64() * 1e6 / times as f64
        };
        let times = ((2000.0 / time(&mut || rust(json), 20)) as usize).max(1);
        let (mut x, mut y) = (vec![], vec![]);
        for _ in 0..runs {
            x.push(time(&mut b, times));
            y.push(time(&mut || rust(black_box(json)), times));
        }
        x.sort_by(f64::total_cmp);
        y.sort_by(f64::total_cmp);
        let m = runs / 2;
        println!("{name:<58} {:>9.2} {:>9.2} {:>6.2} {:>8.2}", x[m], y[m], x[m] / y[m], x[0] / y[0]);
    };
    for (what, json) in documents() {
        row(&format!("bytes, only checked: {what}"), blood.parse, &json, &|j| serde_json::from_slice::<IgnoredAny>(j).is_ok() as usize);
        row(&format!("text, only checked: {what}"), blood.parse_text, &json, &|j| {
            serde_json::from_str::<IgnoredAny>(std::str::from_utf8(j).unwrap()).is_ok() as usize
        });
        row(&format!("bytes, a Value: {what}"), blood.parse, &json, &|j| serde_json::from_slice::<serde_json::Value>(j).is_ok() as usize);
        row(&format!("text, a Value: {what}"), blood.parse_text, &json, &|j| {
            serde_json::from_str::<serde_json::Value>(std::str::from_utf8(j).unwrap()).is_ok() as usize
        });
        row(&format!("bytes, a Value and all of it out: {what}"), blood.value_once, &json, &|j| {
            let mut f = Frame::new();
            put_value(&serde_json::from_slice(j).unwrap(), &mut f);
            black_box(f.into_vec()).len()
        });
    }
    let r = &mut Rng::new(9);
    let members = |r: &mut Rng, map: &str| format!(
        r#"{{"a":"{}","b":1234567,"c":["{}","{}","{}"],{map}"x":[1,2,{{"y":null}}],"e":{{"a":"{}","n":7}},"f":true}}"#,
        word(r, 30), word(r, 8), word(r, 12), word(r, 9), word(r, 22)
    );
    let map = format!(r#""d":{{"one":"{}","two":"{}","three":"{}"}},"#, word(r, 20), word(r, 25), word(r, 14));
    for (what, shape) in [("a struct", members(r, "")), ("a struct with a map in it", members(r, &map))] {
        row(&format!("bytes, {what}, all of it out"), blood.shape_once, shape.as_bytes(), &|j| {
            black_box(frame(serde_json::from_slice::<Shape>(j).unwrap())).len()
        });
        row(&format!("text, {what}, all of it out"), blood.shape_text_once, shape.as_bytes(), &|j| {
            black_box(frame(serde_json::from_str::<Shape>(std::str::from_utf8(j).unwrap()).unwrap())).len()
        });
    }
}
