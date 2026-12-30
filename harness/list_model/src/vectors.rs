//! `vectors/list_model.bin`: what `bin/vectors.rs` wrote. Lists as the seam
//! takes them, and questions with the core's answers.
//!
//!   "VBLM2\n", u32 lists { bytes }, u32 cases { bytes the function's name,
//!   u8 how many arguments { u8 0, u32 which list | u8 1, bytes | u8 2, u64 },
//!   bytes the answer }

use crate::core::{dress, edges, questions, Arg, List, Words};
use crate::gen;
use crate::model::*;
use vb_kit::{Frame, Reader, Rng};

pub const MAGIC: &[u8] = b"VBLM2\n";

pub struct Vector {
    pub op: String,
    pub args: Vec<Arg>,
    /// The LIST of its first argument; 0 where it has none.
    pub list: usize,
    pub answer: Vec<u8>,
}

/// The edges, then 72 vaults, ten asks of each; two of them longer.
pub fn make() -> (Vec<Vec<u8>>, Vec<Vector>) {
    let size = |r: &mut Rng, no: usize| match no {
        0 => 0,
        1 => 1,
        70 => 1500,
        71 => 600,
        _ => 2 + r.below(60) as usize,
    };
    let (mut lists, mut out) = (vec![], vec![]);
    for (v, asked) in edges() {
        let l = List::of(&v, &Words::new());
        out.extend(asked.iter().map(|q| Vector { op: q.op().into(), args: q.args(&v), list: lists.len(), answer: q.answer(&l) }));
        lists.push(l.frame);
    }
    let mut r = Rng::new(0x11572026);
    let cases = gen::cases(0x11572026, 72, 10, size);
    for of_one in cases.chunk_by(|a, b| a.1.vault_no == b.1.vault_no) {
        let mut v = of_one[0].1.vault.as_ref().clone();
        let words = dress(&mut r, &mut v);
        let l = List::of(&v, &words);
        for (_, c) in of_one {
            for q in questions(&mut r, &v, &l, &c.ask) {
                out.push(Vector { op: q.op().into(), args: q.args(&v), list: lists.len(), answer: q.answer(&l) });
            }
            if matches!(c.ask, Ask::Used { .. }) {
                let (args, answer) = used(c);
                out.push(Vector { op: "used".into(), args, list: 0, answer });
            }
        }
        lists.push(l.frame);
    }
    (lists, out)
}

/// The Recent record, which the core has no part in: the rule in rule.rs.
pub fn used(c: &Case) -> (Vec<Arg>, Vec<u8>) {
    let mut f = Frame::new();
    f.count(c.vault.len() as u32);
    c.vault.iter().for_each(|e| {
        f.str(&e.id);
    });
    // Its frame in the runners' words, but for their leading 1.
    let answer = crate::rule::answer(c).frame()[1..].to_vec();
    (vec![Arg::Bytes(f.into_vec()), Arg::Bytes(c.ask.frame())], answer)
}

pub fn write(lists: &[Vec<u8>], cases: &[Vector]) -> Vec<u8> {
    let mut f = Frame::new();
    f.raw(MAGIC).count(lists.len() as u32);
    for l in lists {
        f.bytes(l);
    }
    f.count(cases.len() as u32);
    for c in cases {
        f.str(&c.op).u8(c.args.len() as u8);
        for a in &c.args {
            match a {
                Arg::List => f.u8(0).u32(c.list as u32),
                Arg::Bytes(b) => f.u8(1).bytes(b),
                Arg::Number(n) => f.u8(2).u64(*n),
            };
        }
        f.bytes(&c.answer);
    }
    f.into_vec()
}

pub fn read(b: &[u8]) -> Option<(Vec<Vec<u8>>, Vec<Vector>)> {
    let mut r = Reader::new(b);
    (r.raw(MAGIC.len())? == MAGIC).then_some(())?;
    let lists = (0..r.count()?).map(|_| Some(r.bytes()?.to_vec())).collect::<Option<Vec<_>>>()?;
    let mut out = vec![];
    for _ in 0..r.count()? {
        let op = r.str()?.to_owned();
        let (mut args, mut list) = (vec![], 0);
        for _ in 0..r.u8()? {
            args.push(match r.u8()? {
                0 => {
                    list = r.u32()? as usize;
                    Arg::List
                }
                1 => Arg::Bytes(r.bytes()?.to_vec()),
                _ => Arg::Number(r.u64()?),
            });
        }
        out.push(Vector { op, args, list, answer: r.bytes()?.to_vec() });
    }
    r.finished().then_some((lists, out))
}
