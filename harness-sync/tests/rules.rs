//! The rules of sync.rs on entries alone, as far as they are public; the rest
//! are compared by what reconcile and resolve make with them (reconcile.rs).
//! And what of login_page.rs and sites.rs they stand on.
use vulti_core::item::Item;
use vulti_core::sync::*;
use vulti_core::vault::Entry;
use vulti_core::{login_page, sites};
use vy_sync::run::{run, Tally};
use vy_sync::*;

fn both(t: &mut Tally, what: &str, call: Call, rust: Answer) {
    t.same(what, &blood::call(call), &rust);
    t.count(&format!("{what}_{}", rust.code));
}

fn text(s: Option<String>) -> Answer {
    some(s.map(String::into_bytes))
}

#[test]
fn rules() {
    run("rules", 11, 200_000, |_| (), |_, r, t| {
        let mut e: Entry = gen::entry(r);
        if r.one_in(2) {
            e.edit_of = Some(gen::text(r));
        }
        if r.one_in(2) {
            e.changes = (0..r.below(5)).map(|_| r.pick(&["password", "username", "notes", "note_line", "totp", "second_factor", "label", "title", "Title", ""]).to_string()).collect();
        }
        if r.one_in(4) {
            e.item = Some(Item { kind: if r.one_in(4) { gen::text(r) } else { "note".into() }, title: gen::text(r), fields: Default::default(), folder: String::new() });
        }
        if r.one_in(3) {
            e.host = gen::address(r);
        }
        let (ej, sealed) = (json(&e), r.bytes(40));
        let c = Call { a: &ej, ..Default::default() };
        both(t, "edit_changes", Call { op: 20, ..c }, yes(pieces(edit_changes(&e).names())));
        both(t, "note_edit", Call { op: 21, ..c }, text(note_edit(&e).map(str::to_owned)));
        both(t, "proposal_key", Call { op: 22, ..c }, some(proposal_key(&e).map(|(h, u)| pieces([h, u]))));
        both(t, "names_released_site", Call { op: 23, ..c }, text(names_released_site(&e)));
        both(t, "accepted_entry_id", Call { op: 24, a: &sealed, ..Default::default() }, text(Some(accepted_entry_id(&sealed))));
        both(t, "accepted_save_id", Call { op: 25, b: &sealed, ..c }, text(Some(accepted_save_id(&e, &sealed))));
        both(t, "released_site", Call { op: 27, a: e.host.as_bytes(), ..Default::default() }, text(sites::released_site(&e.host)));
        both(t, "site_of_login", Call { op: 28, a: e.host.as_bytes(), ..Default::default() }, text(sites::site_of_login(&e.host)));
        let (page, site) = (gen::page(r), if r.one_in(3) { gen::address(r) } else { gen::site(r) });
        both(t, "normalize_login_url", Call { op: 26, a: page.as_bytes(), b: site.as_bytes(), ..Default::default() }, text(login_page::normalize_login_url(&page, &site)));
    });
}
