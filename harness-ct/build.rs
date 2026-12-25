//! The digests of the one message the ECDSA operations sign, to work out the
//! nonce for the stack search: `printf 'a message' | sha256sum` (sha384sum).
//! A wrong one stops the program (src/main.rs checks k G against r).
fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rustc-env=VCT_SHA256=f53c09ca39717a45c62d9aca8f8113eddbfd5f81dcab0b33b1c1834075225e68");
    println!("cargo:rustc-env=VCT_SHA384=9772402990d5de649a3e8acdbbb3120d3d9e254e21c970a6d2eb6fb2f29cf4940df0357553241ff5fcf56b277c1a9c92");
}
