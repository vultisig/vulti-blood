//! Links the Blood libraries into the programs that test them: `ssh` and
//! `agent`, from VB_HELPERS_LIBS, a folder that holds libvb_ssh.a and
//! libvb_agent.a (build.sh). Without one the crate still builds, and that
//! program says what is missing.
fn main() {
    println!("cargo::rerun-if-env-changed=VB_HELPERS_LIBS");
    let dir = std::env::var_os("VB_HELPERS_LIBS").map(std::path::PathBuf::from);
    // bench-ssh.sh's library, which has the loops of `ssh speed`.
    println!("cargo::rerun-if-env-changed=VB_SSH_BENCH");
    println!("cargo::rustc-check-cfg=cfg(ssh_bench)");
    if std::env::var_os("VB_SSH_BENCH").is_some() {
        println!("cargo::rustc-cfg=ssh_bench");
    }
    for name in ["ssh", "agent"] {
        println!("cargo::rustc-check-cfg=cfg(blood_{name})");
        let Some(dir) = &dir else { continue };
        let lib = dir.join(format!("libvb_{name}.a"));
        println!("cargo::rerun-if-changed={}", lib.display());
        if lib.exists() {
            println!("cargo::rustc-cfg=blood_{name}");
            println!("cargo::rustc-link-arg-bin={name}={}", lib.display());
        }
    }
}
