//! Links the Blood library build-blood.sh made.
fn main() {
    let dir = std::env::var("VN_LIB").expect("VN_LIB: the folder of libvn_bonjour.a (run.sh sets it)");
    println!("cargo:rustc-link-search=native={dir}");
    println!("cargo:rustc-link-lib=static=vn_bonjour");
    println!("cargo:rerun-if-changed={dir}/libvn_bonjour.a");
    println!("cargo:rerun-if-env-changed=VN_LIB");
}
