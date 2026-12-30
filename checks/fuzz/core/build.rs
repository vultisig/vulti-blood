//! Takes mac/differential's case helpers as they are, but every name in them open, and each case kept in memory and not printed.
use std::{env, fs, path::Path};

fn main() {
    let from = Path::new(&env::var("CARGO_MANIFEST_DIR").unwrap()).join("../../../mac/differential/src").canonicalize().unwrap();
    println!("cargo:rerun-if-changed={}", from.display());
    let to = Path::new(&env::var("OUT_DIR").unwrap()).join("cases");
    fs::create_dir_all(&to).unwrap();
    let mut mods = String::new();
    for f in fs::read_dir(&from).unwrap() {
        let f = f.unwrap().path();
        let name = f.file_stem().unwrap().to_str().unwrap().to_string();
        if name == "main" { continue; }
        let text = fs::read_to_string(&f).unwrap().replace("concat!(env!(\"CARGO_MANIFEST_DIR\"), \"/../../", &format!("concat!(\"{}\", \"/../../", from.parent().unwrap().display()))
            .replace("include_str!(\"../../../", &format!("include_str!(\"{}/../../", from.parent().unwrap().display()));
        let (mut out, mut inside) = (String::new(), false);
        for l in text.lines() {
            let open = ["fn ", "struct ", "const ", "type ", "static ", "enum ", "trait "].iter().any(|k| l.starts_with(k));
            if (l.starts_with("struct ") || l.starts_with("pub struct ")) && l.contains(" { ") && l.ends_with('}') {
                let (head, rest) = l.split_once(" { ").unwrap();
                out += &format!("{}{head} {{ {}\n", if l.starts_with("pub") { "" } else { "pub " }, open_fields(rest));
            } else if inside && l.starts_with("    ") && !l.trim_start().starts_with("//") {
                out += &format!("{}\n", open_fields(l));
            } else if l.starts_with("    fn ") && !text_is_trait_impl(&out) { out += &format!("    pub {}\n", l.trim_start()); }
            else { out += &format!("{}{l}\n", if open { "pub " } else { "" }); }
            if l.contains("struct ") && l.ends_with('{') && !l.starts_with(' ') { inside = true; } else if l == "}" { inside = false; }
        }
        if name == "common" {
            let a = out.find("    let mut out = std::io::stdout().lock();").expect("where a case is printed");
            let z = a + out[a..].find("\n}").unwrap();
            out.replace_range(a..z, "    let mut out = crate::CASES.lock().unwrap_or_else(|e| e.into_inner());\n    out.extend((f.0.len() as u32).to_le_bytes());\n    out.extend(&f.0);");
        }
        // The generators' draws come out of the input (`crate::drawn`), a text may be the input's own (`crate::typed`), and one call is one round.
        if name == "common" { out = replaced(&out, "    pub fn next(&mut self) -> u64 {\n", "    pub fn next(&mut self) -> u64 {\n        if let Some(n) = crate::drawn(8) { return n; }\n");
            out = replaced(&out, "    pub fn below(&mut self, n: u64) -> u64 { self.next() % n }", "    pub fn below(&mut self, n: u64) -> u64 { if let Some(x) = crate::drawn(if n <= 256 { 1 } else if n <= 65536 { 2 } else { 8 }) { return x % n; } self.next() % n }"); }
        if ["entries", "list", "reconcile", "folders", "slice", "quick", "passkeys"].contains(&name.as_str()) {
            out = out.lines().map(|l| if l.contains("fn ") && l.contains("(r: &mut Rng") && l.contains(") -> String {") { l.replacen(") -> String {", ") -> String { if let Some(t) = crate::typed() { return t; }", 1) + "\n" } else { format!("{l}\n") }).collect();
        }
        while let Some(z) = out.find(" * scale") { let a = out[..z].rfind(|c: char| !c.is_ascii_digit() && c != '_').unwrap() + 1; assert!(a < z); out.replace_range(a..z + 3, ""); }
        out = out.lines().map(|l| if let Some(r) = l.strip_prefix("//!") { format!("//{r}\n") } else { format!("{l}\n") }).collect();
        fs::write(to.join(format!("{name}.rs")), out).unwrap();
        mods += &format!("#[path = {:?}] pub mod {name};\n", to.join(format!("{name}.rs")));
    }
    fs::write(to.join("mods.rs"), mods).unwrap();
}

fn replaced(text: &str, from: &str, to: &str) -> String { assert_eq!(text.matches(from).count(), 1, "{from}"); text.replace(from, to) }

/// Fields with `pub`: after the start, and after a comma outside any bracket.
fn open_fields(rest: &str) -> String {
    let (mut depth, mut s, mut fresh) = (0i32, String::new(), true);
    let at = |i: usize| rest[i..].starts_with("pub ");
    for (i, c) in rest.char_indices() {
        if fresh && !c.is_whitespace() && c != '}' { if !at(i) { s.push_str("pub "); } fresh = false; }
        match c { '<' | '(' | '[' => depth += 1, '>' | ')' | ']' => depth -= 1, ',' if depth == 0 => fresh = true, _ => {} }
        s.push(c);
    }
    s
}

/// Whether what is written so far ends inside `impl Trait for X {` or a trait, whose functions take no `pub`.
fn text_is_trait_impl(out: &str) -> bool {
    out.lines().rev().find(|l| !l.starts_with([' ', '}', '/']) && !l.is_empty()).is_some_and(|l| l.contains("impl") && l.contains(" for ") || l.contains("trait "))
}
