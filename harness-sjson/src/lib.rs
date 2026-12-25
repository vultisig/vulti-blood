//! blood/sjson, the JSON reader the Blood modules have copies of, beside
//! serde_json (seam/sjson.h).

pub mod gen;

use serde::Deserialize;
use serde_json::Value;
use std::collections::BTreeMap;
use vb_kit::{Frame, Lib, Out, Reader};

/// A struct with a member of each sort the modules read.
#[derive(Deserialize)]
pub struct Shape {
    pub a: String,
    #[serde(default)]
    pub b: u64,
    #[serde(default)]
    pub c: Option<Vec<String>>,
    #[serde(default)]
    pub d: BTreeMap<String, String>,
    #[serde(default)]
    pub e: Option<Inner>,
    #[serde(default)]
    pub f: bool,
}

#[derive(Deserialize)]
pub struct Inner {
    pub a: String,
    #[serde(default)]
    pub n: u8,
}

/// What a value comes to, numbers by their bits.
#[derive(Debug, PartialEq)]
pub enum Tree {
    Null,
    Bool(bool),
    Number(Option<u64>, u64),
    Text(String),
    Array(Vec<Tree>),
    Object(BTreeMap<String, Tree>),
}

pub fn serde_value(json: &[u8]) -> Option<Tree> {
    serde_json::from_slice(json).ok().map(tree)
}

fn tree(v: Value) -> Tree {
    match v {
        Value::Null => Tree::Null,
        Value::Bool(b) => Tree::Bool(b),
        Value::Number(n) => Tree::Number(n.as_u64(), n.as_f64().expect("a number").to_bits()),
        Value::String(s) => Tree::Text(s),
        Value::Array(a) => Tree::Array(a.into_iter().map(tree).collect()),
        Value::Object(o) => Tree::Object(o.into_iter().map(|(k, v)| (k, tree(v))).collect()),
    }
}

/// The answer of `vb_sjson_shape`, from serde's `from_slice`.
pub fn serde_shape(json: &[u8]) -> Option<Vec<u8>> {
    serde_json::from_slice(json).ok().map(frame)
}

/// The answer of `vb_sjson_shape_text`, from serde's `from_str`: what most of
/// the modules' references do, UTF-8 first.
pub fn serde_shape_text(json: &[u8]) -> Option<Vec<u8>> {
    serde_json::from_str(std::str::from_utf8(json).ok()?).ok().map(frame)
}

/// A `Shape` as the seam writes it.
pub fn frame(s: Shape) -> Vec<u8> {
    let mut f = Frame::new();
    f.str(&s.a).u64(s.b);
    match &s.c {
        Some(c) => {
            f.u8(1).count(c.len() as u32);
            for x in c {
                f.str(x);
            }
        }
        None => {
            f.u8(0);
        }
    }
    f.count(s.d.len() as u32);
    for (k, v) in &s.d {
        f.str(k).str(v);
    }
    match &s.e {
        Some(e) => f.u8(1).str(&e.a).u8(e.n),
        None => f.u8(0),
    };
    f.u8(s.f as u8);
    f.into_vec()
}

/// The seam's one signature.
pub type Read = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;

pub struct Blood {
    lib: Lib,
    pub value: Read,
    pub shape: Read,
    pub shape_text: Read,
    /// For the benchmark: each text read once; and reading alone.
    pub value_once: Read,
    pub shape_once: Read,
    pub shape_text_once: Read,
    pub parse: Read,
    pub parse_text: Read,
}

impl Blood {
    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn load_or_skip() -> Option<Blood> {
        let lib = Lib::load_or_skip("sjson")?;
        assert!(lib.reports_traps());
        // The signatures of seam/sjson.h.
        let sym = |name| unsafe { lib.sym::<Read>(name).unwrap() };
        let (value, shape, shape_text) = (sym("vb_sjson_value"), sym("vb_sjson_shape"), sym("vb_sjson_shape_text"));
        let (value_once, parse, parse_text) = (sym("vb_sjson_value_once"), sym("vb_sjson_parse"), sym("vb_sjson_parse_text"));
        let (shape_once, shape_text_once) = (sym("vb_sjson_shape_once"), sym("vb_sjson_shape_text_once"));
        Some(Blood { lib, value, shape, shape_text, value_once, shape_once, shape_text_once, parse, parse_text })
    }

    fn call(&self, f: Read, json: &[u8]) -> Option<Vec<u8>> {
        match self.lib.call(|out, cap| unsafe { f(json.as_ptr(), json.len(), out, cap) }) {
            Out::Bytes(b) => Some(b),
            Out::None => None,
            Out::Trapped0 => panic!("a trap: {:?}", self.lib.take_trap()),
        }
    }

    pub fn value(&self, json: &[u8]) -> Option<Tree> {
        let b = self.call(self.value, json)?;
        let mut r = Reader::new(&b);
        let t = read(&mut r).expect("the frame of seam/sjson.h");
        assert!(r.finished());
        Some(t)
    }

    pub fn shape(&self, json: &[u8]) -> Option<Vec<u8>> {
        self.call(self.shape, json)
    }

    pub fn shape_text(&self, json: &[u8]) -> Option<Vec<u8>> {
        self.call(self.shape_text, json)
    }
}

/// A value as the seam writes it: the same bytes `vb_sjson_value` gives.
pub fn put_value(v: &Value, f: &mut Frame) {
    match v {
        Value::Null => {
            f.u8(0);
        }
        Value::Bool(b) => {
            f.u8(if *b { 1 } else { 2 });
        }
        Value::Number(n) => {
            f.u8(3).u8(n.is_u64() as u8).u64(n.as_u64().unwrap_or(0)).u64(n.as_f64().expect("a number").to_bits());
        }
        Value::String(s) => {
            f.u8(4).str(s);
        }
        Value::Array(a) => {
            f.u8(5).count(a.len() as u32);
            a.iter().for_each(|x| put_value(x, f));
        }
        Value::Object(o) => {
            f.u8(6).count(o.len() as u32);
            for (k, x) in o {
                f.str(k);
                put_value(x, f);
            }
        }
    }
}

/// Of a name given twice the last counts, as in serde_json's map.
fn read(r: &mut Reader) -> Option<Tree> {
    Some(match r.u8()? {
        0 => Tree::Null,
        1 => Tree::Bool(true),
        2 => Tree::Bool(false),
        3 => {
            let whole = r.u8()? == 1;
            let n = r.u64()?;
            Tree::Number(whole.then_some(n), r.u64()?)
        }
        4 => Tree::Text(r.str()?.to_string()),
        5 => Tree::Array((0..r.count()?).map(|_| read(r)).collect::<Option<_>>()?),
        6 => {
            let mut m = BTreeMap::new();
            for _ in 0..r.count()? {
                let k = r.str()?.to_string();
                m.insert(k, read(r)?);
            }
            Tree::Object(m)
        }
        _ => return None,
    })
}
