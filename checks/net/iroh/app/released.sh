#!/bin/sh
# released.sh VULTI OUT: the released app's own library, crates/vulti-net of vultisig/vulti at 3f6bfc16, built in the new folder OUT, with one
# change: its relays and the roots for them come from the environment (VN_RELAYS, with commas; VN_CA, a file) and not from iroh's list.
set -eu
[ ! -e "$2" ] || { echo "$2 is there already"; exit 2; }
mkdir -p "$2"; cp -r "$1/crates/vulti-net/." "$2/"; cd "$2"
python3 -I - <<'P'
s = open("src/lib.rs").read()
old = """            .relay_mode(RelayMode::Default)
"""
assert s.count(old) == 1
s = s.replace(old, """            .relay_mode(RelayMode::custom(std::env::var("VN_RELAYS").unwrap().split(',').map(|u| RelayUrl::from_str(u).unwrap())))
""")
old = """        if options.relay_only {
"""
assert s.count(old) == 1
s = s.replace(old, """        if let Ok(pem) = std::env::var("VN_CA") {
            use iroh::tls::CaTlsConfig;
            let ca = pem_certificates(&std::fs::read_to_string(pem).unwrap());
            builder = builder.ca_tls_config(CaTlsConfig::custom_roots(ca));
        }
""" + old)
s += """
fn pem_certificates(text: &str) -> Vec<rustls::pki_types::CertificateDer<'static>> {
    use rustls::pki_types::pem::PemObject;
    rustls::pki_types::CertificateDer::pem_slice_iter(text.as_bytes()).map(|c| c.unwrap()).collect()
}
"""
open("src/lib.rs", "w").write(s)
t = open("Cargo.toml").read()
t = t.replace("[dependencies]\n", '[dependencies]\nrustls = { version = "=0.23.48", default-features = false }\n', 1)
open("Cargo.toml", "w").write(t)
P
cargo build --release --offline
