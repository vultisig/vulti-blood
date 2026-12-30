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

/// Texts of one kind that differ, taken in turns: over one text again and
/// again the processor learns where its escapes and ends are.
const KINDS: u64 = 16;

fn documents(seed: u64) -> Vec<(&'static str, Vec<u8>)> {
    let r = &mut Rng::new(7 + seed);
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
    // A note of 70 KB, as someone writes one; and one that is mostly escapes.
    let long: String = (0..1100).map(|i| format!(r#"{} \"{}\" {}\n{}"#, word(r, 20), word(r, 8), word(r, 18), if i % 3 == 0 { "é\\t" } else { "" })).collect();
    let dense: String = (0..6000).map(|_| format!(r#"\n\"{}\\"#, word(r, 3))).collect();
    let plain: Vec<String> = (0..200).map(|_| { let n = 2900 + r.below(200) as usize; format!(r#""{}""#, word(r, n)) }).collect();
    vec![
        ("200 texts of 3 KB", format!("[{}]", plain.join(",")).into_bytes()),
        ("a note of 60 KB, escapes in each line", format!(r#"{{"notes":"{long}"}}"#).into_bytes()),
        ("a note of 60 KB, mostly escapes", format!(r#"{{"notes":"{dense}"}}"#).into_bytes()),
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
    let mut row = |name: &str, f: Read, jsons: &[Vec<u8>], rust: &dyn Fn(&[u8]) -> usize| {
        if !name.contains(&only) {
            return;
        }
        let (mut at, mut rust_at) = (0, 0);
        let next = |at: &mut usize| { *at += 1; &jsons[*at % jsons.len()][..] };
        let mut blood = |json: &[u8]| unsafe { f(json.as_ptr(), json.len(), out.as_mut_ptr(), out.len()) as usize };
        for json in jsons {
            assert_eq!(blood(json), rust(json), "{name}: the answers' lengths");
        }
        let mut b = || blood(black_box(next(&mut at)));
        if let Some(n) = looped {
            return (0..n).for_each(|_| { black_box(b()); });
        }
        let time = |f: &mut dyn FnMut() -> usize, times: usize| {
            let t = Instant::now();
            for _ in 0..times {
                black_box(f());
            }
            t.elapsed().as_secs_f64() * 1e6 / times as f64
        };
        // Each run takes every one of them as often.
        let times = ((2000.0 / time(&mut || rust(next(&mut rust_at)), 32)) as usize).max(1).next_multiple_of(jsons.len());
        let (mut x, mut y) = (vec![], vec![]);
        for _ in 0..runs {
            x.push(time(&mut b, times));
            y.push(time(&mut || rust(black_box(next(&mut rust_at))), times));
        }
        x.sort_by(f64::total_cmp);
        y.sort_by(f64::total_cmp);
        let m = runs / 2;
        println!("{name:<58} {:>9.2} {:>9.2} {:>6.2} {:>8.2}", x[m], y[m], x[m] / y[m], x[0] / y[0]);
    };
    let mut kinds: Vec<(&str, Vec<Vec<u8>>)> = documents(0).into_iter().map(|(what, _)| (what, vec![])).collect();
    for seed in 0..KINDS {
        for (kind, (_, json)) in kinds.iter_mut().zip(documents(seed)) {
            kind.1.push(json);
        }
    }
    for (what, json) in kinds {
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
    let map = |r: &mut Rng| format!(r#""d":{{"one":"{}","two":"{}","three":"{}"}},"#, word(r, 20), word(r, 25), word(r, 14));
    let mut plain = vec![];
    let mut mapped = vec![];
    for _ in 0..KINDS {
        plain.push(members(r, "").into_bytes());
        let map = map(r);
        mapped.push(members(r, &map).into_bytes());
    }
    for (what, shape) in [("a struct", plain), ("a struct with a map in it", mapped)] {
        row(&format!("bytes, {what}, all of it out"), blood.shape_once, &shape, &|j| {
            black_box(frame(serde_json::from_slice::<Shape>(j).unwrap())).len()
        });
        row(&format!("text, {what}, all of it out"), blood.shape_text_once, &shape, &|j| {
            black_box(frame(serde_json::from_str::<Shape>(std::str::from_utf8(j).unwrap()).unwrap())).len()
        });
    }
}
