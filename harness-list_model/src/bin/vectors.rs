//! Writes vectors/list_model.bin: the lists, the questions and the core's
//! answers (src/vectors.rs has the format).
use std::collections::BTreeMap;
use vb_list_model::vectors;

fn main() {
    let (lists, cases) = vectors::make();
    let b = vectors::write(&lists, &cases);
    let p = vb_kit::repo_root().join("vectors/list_model.bin");
    std::fs::write(&p, &b).unwrap();
    let mut by: BTreeMap<&str, usize> = BTreeMap::new();
    cases.iter().for_each(|c| *by.entry(&c.op).or_default() += 1);
    println!("{} lists, {} cases, {} bytes: {}; {by:?}", lists.len(), cases.len(), b.len(), p.display());
}
