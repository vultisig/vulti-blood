//! Writes vectors/share.tsv, the reference's answers: the same file on every run.
fn main() {
    vb_share::MODULE.write_vectors();
}
