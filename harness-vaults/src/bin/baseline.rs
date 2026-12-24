//! Timings: the Rust reference and the Blood library, both through the C
//! seam. `cargo run --release -p vb-vaults --bin baseline`.
fn main() {
    vb_vaults::MODULE.baseline(&vb_vaults::timed());
}
