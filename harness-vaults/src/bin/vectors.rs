//! Writes vectors/vaults.tsv, the reference's answers: the same file on every run.
fn main() {
    vb_vaults::MODULE.write_vectors();
}
