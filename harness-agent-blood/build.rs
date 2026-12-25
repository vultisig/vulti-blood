//! Links the Blood agent (blood/helpers/agent, built by build.sh) from
//! VB_AGENT_LIB, the path of libvb_agent.a. Without it the crate still builds,
//! and its programs say what is missing.
fn main() {
    println!("cargo::rustc-check-cfg=cfg(blood)");
    println!("cargo::rerun-if-env-changed=VB_AGENT_LIB");
    let Some(lib) = std::env::var_os("VB_AGENT_LIB").map(std::path::PathBuf::from) else { return };
    println!("cargo::rerun-if-changed={}", lib.display());
    if lib.exists() {
        println!("cargo::rustc-cfg=blood");
        println!("cargo::rustc-link-arg={}", lib.display());
    }
}
