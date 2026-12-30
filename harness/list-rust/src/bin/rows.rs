//! `rows`: what keeping the list's part of a vault adds to one `reconcile`
//! (`Rows::of`, and the comparison with the state before). Median of nine.
use new_core::list_model::Rows;
use std::time::Instant;
use vb_list_model::gen;
use vb_list_rust::core_entry;

fn main() {
    for n in [1_000, 10_000] {
        let v: Vec<_> = gen::long_vault(n).iter().map(core_entry).collect();
        let before = Rows::of(&v);
        let mut t: Vec<_> = (0..9)
            .map(|_| {
                let start = Instant::now();
                let rows = Rows::of(&v);
                assert!(rows == before);
                start.elapsed()
            })
            .collect();
        t.sort();
        println!("{n} entries: {:?}", t[4]);
    }
}
