//! Writes ../words.blood and ../common.blood: the word lists of vulti-core's
//! genpass.rs and health.rs. Data only.
//!
//!   rustc --edition 2021 -O -o /tmp/health-data data.rs
//!   /tmp/health-data <vulti-core/src/words> <blood/health>

fn main() {
    let args: Vec<String> = std::env::args().collect();
    for (from, to, name, doc) in [
        ("bip39-english.txt", "words.blood", "health.genpass\n\nconst WORDS", "BIP-39 English list"),
        ("common.txt", "common.blood", "health\n\nconst COMMON", "common passwords, names and words"),
    ] {
        let words = std::fs::read_to_string(format!("{}/{from}", args[1])).unwrap();
        let words: Vec<&str> = words.lines().filter(|w| !w.is_empty()).collect();
        let out = format!(
            "// The {doc}, from vulti-core's words/{from}.\n\
             // Written by tools/data.rs. Data only.\nnamespace {name}: str = r#\"{}\"#\n",
            words.join("\n")
        );
        std::fs::write(format!("{}/{to}", args[2]), out).unwrap();
    }
}
