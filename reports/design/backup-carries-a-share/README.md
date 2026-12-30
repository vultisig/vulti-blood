Scratch, for test vaults only. In a checkout of vultisig/vulti at a release's tag:

    git apply writer.patch                                   # the writer alone; readers are run without it
    cp bk.rs crates/vulti-ffi/examples/
    cargo run --release --locked -p vulti-ffi --example bk write <folder>
    cargo run --release --locked -p vulti-ffi --example bk read <folder>
