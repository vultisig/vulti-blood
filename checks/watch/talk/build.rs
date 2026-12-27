// WATCH_LIB: a folder with libwatch_core.so, which ../run.sh makes of the library and mac/differential/speed/shim.c.
// Shared, so that a broken copy takes its place by LD_LIBRARY_PATH.
fn main() {
    println!("cargo:rustc-link-search=native={}", std::env::var("WATCH_LIB").expect("WATCH_LIB"));
    println!("cargo:rustc-link-lib=dylib=watch_core");
    println!("cargo:rerun-if-env-changed=WATCH_LIB");
}
