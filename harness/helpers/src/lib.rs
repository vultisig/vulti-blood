//! The headless helpers in Blood (blood/helpers) against the originals: both
//! run as programs, with the same fake peers and the same input, and what
//! reaches each peer and stdout must be equal.
//!
//! Safety: a helper started here has an environment of its own (nothing is
//! inherited), its home is a folder of the run, and the socket it is given is
//! in that folder. Nothing connects to a running Vulti.
pub mod agent;
pub mod app;
pub mod core;
pub mod proc;
pub mod wipe;
pub mod gen;

use std::path::PathBuf;

/// The folder the programs under test were built into (build.sh).
pub fn bin(name: &str) -> PathBuf {
    let dir = std::env::var_os("VB_HELPERS_BIN").map(PathBuf::from).unwrap_or_else(|| vb_kit::repo_root().join("target/m-helpers/bin"));
    let p = dir.join(name);
    assert!(p.exists(), "{} is not built: harness/helpers/build.sh", p.display());
    p
}

/// A folder for one run, short enough for a socket's path. `VB_HELPERS_TMP`
/// names where; never a place an app uses.
pub fn scratch(name: &str) -> PathBuf {
    let base = PathBuf::from(std::env::var_os("VB_HELPERS_TMP").expect("VB_HELPERS_TMP names a scratch folder"));
    let real = std::env::var("HOME").unwrap_or_default();
    assert!(!base.starts_with(PathBuf::from(&real).join("Library")), "not in Library");
    let dir = base.join(format!("{name}{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(dir.join("home")).expect("the scratch folder");
    dir
}

/// FNV-1a, for choosing by content.
pub fn hash(seed: u64, bytes: &[u8]) -> u64 {
    let mut h = 0xcbf29ce484222325 ^ seed.wrapping_mul(0x9E3779B97F4A7C15);
    for b in bytes {
        h = (h ^ *b as u64).wrapping_mul(0x100000001b3);
    }
    h ^ (h >> 29)
}

/// JSON equal but for the order of keys and how numbers are written.
pub fn same_json(a: &serde_json::Value, b: &serde_json::Value) -> bool {
    use serde_json::Value::*;
    match (a, b) {
        // Foundation reads some decimals one or two last places off (4e-7 comes
        // back as 4.0000000000000003e-7).
        (Number(x), Number(y)) => x == y || matches!((x.as_f64(), y.as_f64()), (Some(x), Some(y)) if (x - y).abs() <= x.abs() * 1e-15),
        (Array(x), Array(y)) => x.len() == y.len() && x.iter().zip(y).all(|(x, y)| same_json(x, y)),
        (Object(x), Object(y)) => x.len() == y.len() && x.iter().all(|(k, v)| y.get(k).is_some_and(|w| same_json(v, w))),
        _ => a == b,
    }
}

/// JSON as Foundation reads it where serde_json differs: the first of two equal
/// names counts.
pub fn read_json(bytes: &[u8]) -> Result<serde_json::Value, serde_json::Error> {
    use serde::de::{Deserialize, Deserializer, MapAccess, SeqAccess, Visitor};
    use serde_json::Value;
    struct First(Value);
    struct V;
    impl<'d> Deserialize<'d> for First {
        fn deserialize<D: Deserializer<'d>>(d: D) -> Result<First, D::Error> {
            d.deserialize_any(V).map(First)
        }
    }
    impl<'d> Visitor<'d> for V {
        type Value = Value;
        fn expecting(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
            f.write_str("JSON")
        }
        fn visit_unit<E>(self) -> Result<Value, E> {
            Ok(Value::Null)
        }
        fn visit_bool<E>(self, v: bool) -> Result<Value, E> {
            Ok(v.into())
        }
        fn visit_i64<E>(self, v: i64) -> Result<Value, E> {
            Ok(v.into())
        }
        fn visit_u64<E>(self, v: u64) -> Result<Value, E> {
            Ok(v.into())
        }
        fn visit_f64<E>(self, v: f64) -> Result<Value, E> {
            Ok(v.into())
        }
        fn visit_str<E>(self, v: &str) -> Result<Value, E> {
            Ok(v.into())
        }
        fn visit_seq<A: SeqAccess<'d>>(self, mut a: A) -> Result<Value, A::Error> {
            let mut all = vec![];
            while let Some(First(v)) = a.next_element()? {
                all.push(v);
            }
            Ok(all.into())
        }
        fn visit_map<A: MapAccess<'d>>(self, mut a: A) -> Result<Value, A::Error> {
            let mut all = serde_json::Map::new();
            while let Some((k, First(v))) = a.next_entry::<String, First>()? {
                all.entry(k).or_insert(v);
            }
            Ok(all.into())
        }
    }
    serde_json::from_slice::<First>(bytes).map(|f| f.0)
}
