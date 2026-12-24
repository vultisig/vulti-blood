//! Writes vectors/list_model.bin: the cases, and each app's own answer
//! beside the rule's. Needs the runners (build-refs.sh).
use vb_list_model::{refs::Ref, rule, vectors};

fn main() {
    let cases = vectors::cases();
    let k = Ref::Kotlin.run(&cases);
    let s = Ref::Swift.run(&cases);
    let r: Vec<Vec<u8>> = cases.iter().map(|c| rule::answer(c).frame()).collect();
    let b = vectors::write(&cases, &k, &s, &r);
    let p = vb_kit::repo_root().join("vectors/list_model.bin");
    std::fs::write(&p, &b).unwrap();
    println!("{} cases, {} bytes: {}", cases.len(), b.len(), p.display());
}
