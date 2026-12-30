//! Writes blood/list_model/tables.blood: what the port needs of Unicode and
//! Blood's std has no question for, read out of Rust's own `to_lowercase`
//! and `to_uppercase` (the core is Rust, and a label's lower case is the
//! core's). Both are at Unicode 18.

fn escaped(s: &str) -> String {
    s.chars().map(|c| if vb_list_model::rule::is_mark(c) { format!("\\u{{{:X}}}", c as u32) } else { c.to_string() }).collect()
}

/// Whether `text`'s last sigma is a final one.
fn ends_final(text: String) -> bool {
    text.to_lowercase().ends_with('ς')
}

fn ranges(name: &str, doc: &str, of: impl Fn(char) -> bool) -> String {
    let mut r: Vec<(u32, u32)> = vec![];
    for c in (0x80..=0x10FFFF).filter_map(char::from_u32).filter(|c| of(*c)) {
        match r.last_mut() {
            Some(l) if l.1 + 1 == c as u32 => l.1 += 1,
            _ => r.push((c as u32, c as u32)),
        }
    }
    let mut s = format!("\n/// {doc} First and last of each run.\npub const {name}: [u32; {}] = [\n", r.len() * 2);
    for l in r.chunks(6) {
        s += &format!("    {},\n", l.iter().map(|(a, b)| format!("{a:#x}, {b:#x}")).collect::<Vec<_>>().join(", "));
    }
    s + "]\n"
}

fn main() {
    let (a, b, c) = char::UNICODE_VERSION;
    let mut s = format!(
        "// Unicode {a}.{b}.{c}, from Rust's std: written by harness/list_model's\n// `tables` binary, never by hand.\nnamespace list_model.tables\n"
    );
    let upper: Vec<String> = (0x80..=0x10FFFF)
        .filter_map(char::from_u32)
        .filter(|c| c.to_uppercase().count() > 1)
        .map(|c| format!("\"{}{}\"", escaped(&c.to_string()), escaped(&c.to_uppercase().collect::<String>())))
        .collect();
    s += &format!("\n/// Characters whose capital is several: the character, then its capital.\npub const UPPER: [str; {}] = [\n", upper.len());
    for l in upper.chunks(6) {
        s += &format!("    {},\n", l.join(", "));
    }
    s += "]\n";
    s += &ranges("IGNORED", "Case_Ignorable, but for ASCII.", |c| ends_final(format!("A{c}Σ")) && !ends_final(format!("{c}Σ")));
    s += &ranges("CASED", "Cased and not Case_Ignorable, but for ASCII.", |c| ends_final(format!("{c}Σ")));
    let p = vb_kit::repo_root().join("blood/list_model/tables.blood");
    std::fs::write(&p, &s).unwrap();
    println!("{} bytes: {}", s.len(), p.display());
}
