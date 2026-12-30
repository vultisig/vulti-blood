//! vault.rs's free functions, what an `Entry` does by itself, and the JSON of
//! its types. A case replays from its number (src/run.rs).
use vulti_core::vault::{self, Credential, Entry, VaultPublic};
use vv_vault::run::run;
use vv_vault::*;
use zeroize::Zeroize;

fn opt(o: Option<Vec<u8>>) -> Answer {
    Ok(o.map_or((false, vec![]), |b| (true, b)))
}

#[test]
fn sites_notes_and_labels() {
    run("sites_notes_and_labels", 1, 200_000, |_| (), |_, r, t| {
        let host = gen::site(r);
        let alt: Vec<String> = (0..r.below(16)).map(|_| if r.one_in(3) { host.clone() } else { gen::site(r) }).collect();
        t.same("clean_alt_hosts", &blood::call(1, 0, &[host.as_bytes(), &pieces(&alt)]), &yes(pieces(vault::clean_alt_hosts(&host, &alt))));

        // Notes whose last line may be the line already, line breaks of all kinds.
        let line = gen::text(r);
        let breaks = ["\n", "\r\n", "\r", "\n\n", " \n", "", "\u{a0}\n", "\u{2028}"];
        let mut notes = if r.one_in(5) { String::new() } else { gen::text(r) };
        for _ in 0..r.below(4) {
            notes.push_str(r.pick(&breaks));
            if r.one_in(2) {
                notes.push_str(&line);
            }
        }
        let line = if r.one_in(4) { format!(" {line}\n") } else { line };
        let rust = vault::with_note_line(&notes, &line);
        t.count(if rust == notes { "notes_as_they_were" } else { "line_added" });
        t.same("with_note_line", &blood::call(2, 0, &[notes.as_bytes(), line.as_bytes()]), &yes(rust));

        let label = label(r);
        let rust = vault::clean_label(&label);
        t.count(match &rust {
            None => "label_too_long",
            Some(l) if vault::LABELS.contains(&l.as_str()) => "label_built_in",
            Some(l) if l.is_empty() => "label_none",
            Some(_) => "label_custom",
        });
        t.same("clean_label", &blood::call(3, 0, &[label.as_bytes()]), &opt(rust.map(String::into_bytes)));

        let all: Vec<String> = (0..r.below(12)).map(|_| self::label(r)).collect();
        t.same("label_menu", &blood::call(4, 0, &[&pieces(&all)]), &yes(pieces(vault::label_menu(all.iter().map(String::as_str)))));
    });
}

/// A built-in in some case, one letter off, with white space and controls;
/// or any text, about 24 characters long.
fn label(r: &mut Rng) -> String {
    let mut l: String = match r.below(5) {
        0 | 1 => (*r.pick(&vault::LABELS)).into(),
        2 => (*r.pick(&vault::LABEL_NAMES)).into(),
        3 => gen::text(r),
        _ => (0..20 + r.below(8)).map(|_| *r.pick(&['a', 'É', 'İ', 'ß', 'Σ', ' '])).collect(),
    };
    if r.one_in(2) {
        l = l.chars().flat_map(|c| if r.one_in(2) { c.to_uppercase().collect::<Vec<_>>() } else { vec![c] }).collect();
    }
    for _ in 0..r.below(3) {
        let at = l.char_indices().map(|(i, _)| i).chain([l.len()]).nth(r.below(l.chars().count() as u64 + 1) as usize).unwrap();
        l.insert(at, *r.pick(&[' ', '\t', '\u{a0}', '\u{0}', '\u{9f}', '\u{3000}', 'x']));
    }
    l
}

#[test]
fn entries_alone() {
    run("entries_alone", 2, 200_000, |_| (), |_, r, t| {
        let previous = gen::entry(r);
        let mut e = if r.one_in(2) { gen::edited(r, &previous) } else { gen::entry(r) };
        let now = gen::clock(r);
        let mut rust = e.clone();
        rust.carry_password_history(&previous, now);
        t.add("past_passwords", rust.password_history.len() as u64);
        t.same("carry_password_history", &blood::call(5, now, &[&json(&e), &json(&previous)]), &yes(json(&rust)));
        t.same("is_live", &blood::call(7, 0, &[&json(&e)]), &flag(e.is_live()));
        let before = json(&e);
        e.zeroize();
        t.same("zeroize", &blood::call(6, 0, &[&before]), &yes(json(&e)));
    });
}

/// Entries, quick-tier logins and vaults as JSON: whole, with bytes changed,
/// or with a value, a member or the shape of an object another.
#[test]
fn json_read_and_written() {
    let state = |r: &mut Rng| {
        let s = Setup::new(r);
        (0..4).map(|_| serde_json::to_vec(&VaultPublic::create(&s.group(), &s.k, r).unwrap().0).unwrap()).collect::<Vec<_>>()
    };
    run("json_read_and_written", 3, 200_000, state, |vaults, r, t| {
        let one = |t: &mut run::Tally, r: &mut Rng, what: &str, op: i64, whole: Vec<u8>, read: &dyn Fn(&[u8]) -> Option<Vec<u8>>| {
            let j = match r.below(4) {
                0 => whole,
                1 => gen::damage(r, &whole),
                _ => gen::reshape(r, &whole),
            };
            let rust = read(&j);
            t.count(&format!("{what}_{}", if rust.is_some() { "read" } else { "refused" }));
            t.same(what, &blood::call(op, 0, &[&j]), &opt(rust));
        };
        let e = json(&gen::entry(r));
        one(t, r, "entry", 8, e, &|b| serde_json::from_slice::<Entry>(b).ok().map(|e| json(&e)));
        let c = serde_json::to_vec(&gen::credential(r)).unwrap();
        one(t, r, "credential", 9, c, &|b| serde_json::from_slice::<Credential>(b).ok().map(|e| serde_json::to_vec(&e).unwrap()));
        let v = r.pick(vaults).clone();
        one(t, r, "vault", 10, v, &|b| serde_json::from_slice::<VaultPublic>(b).ok().map(|e| serde_json::to_vec(&e).unwrap()));
    });
}
