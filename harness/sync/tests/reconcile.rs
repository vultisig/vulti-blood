//! `reconcile`, `reconcile_copies`, `reconcile_merging` and `resolve` on logs
//! of a few entries that meet each other: small sets of ids, sites, names,
//! passwords and dates, so that every rule has its cases.
use sha2::Digest;
use vulti_core::blob::FileRef;
use vulti_core::item::Item;
use vulti_core::sync::{accepted_save_id, Resolution, VaultLog};
use vulti_core::totp::Totp;
use vulti_core::vault::{Entry, PastPassword, SecondFactor};
use vy_sync::logs;
use vy_sync::run::run;
use vy_sync::sessions::{both, Op};
use vy_sync::*;

const AAD: &[u8] = b"vulti/entry/v1";

fn state(r: &mut Rng) -> (Setup, Vault) {
    let setup = Setup::new(r);
    let other = Vault::create(setup.group(), &setup.k, r);
    (setup, other)
}

fn host(r: &mut Rng) -> String {
    match r.below(12) {
        0 => gen::address(r),
        1 | 2 => (*r.pick(&["okta.com", "acme.okta.com", "evil.okta.com", "okta.com..", "acme.okta.com."])).into(),
        3 => (*r.pick(&["www.bank.com", "BANK.com.", "login.bank.com.."])).into(),
        4 => "x.org".into(),
        _ => "bank.com".into(),
    }
}

fn date(r: &mut Rng) -> u64 {
    match r.below(40) {
        0 => u64::MAX - r.below(3),
        1 => 0,
        2 => 200 + r.below(5),
        _ => 100 + r.below(12),
    }
}

fn password(r: &mut Rng) -> String {
    format!("pw{}", r.below(4))
}

fn code(r: &mut Rng) -> Option<Totp> {
    r.one_in(4).then(|| {
        let mut t = Totp::from_secret(r.pick(&["JBSWY3DPEHPK3PXP", "GEZDGNBVGY3TQOJQ"]), "X", "al").unwrap();
        t.piece = if r.one_in(5) { 2 } else { 0 };
        t
    })
}

fn page(r: &mut Rng) -> Option<String> {
    r.one_in(5).then(|| if r.one_in(2) { gen::page(r) } else { "https://login.bank.com/signin?action=login".into() })
}

fn notes(r: &mut Rng) -> String {
    (*r.pick(&["", "", "", "one", "one\ntwo", "two", " two \r\nthree\n", "\n"])).into()
}

fn label(r: &mut Rng) -> String {
    (*r.pick(&["", "", "", "work", " Work ", "mine", "a label that is longer than any may be"])).into()
}

fn factor(r: &mut Rng) -> Option<SecondFactor> {
    r.one_in(5).then(|| SecondFactor { method: (*r.pick(&["app", "sms"])).into(), detail: String::new() })
}

fn file(r: &mut Rng) -> FileRef {
    FileRef {
        blob: format!("blob{}", r.below(3)),
        label: "f".into(),
        name: "n".into(),
        mime: "m".into(),
        size: 1,
        key: "key".into(),
        folder: String::new(),
    }
}

fn item(r: &mut Rng, note: bool) -> Item {
    Item {
        kind: if note || r.one_in(2) { "note".into() } else { "card".into() },
        title: (*r.pick(&["", "t", "u"])).into(),
        fields: [("text".to_string(), notes(r))].into(),
        folder: (*r.pick(&["", "f"])).into(),
    }
}

/// A login, or now and then something else, with an id among a few; some
/// have the id that a locked save for their login gets.
fn an_entry(r: &mut Rng) -> Entry {
    if r.one_in(40) {
        let mut e = gen::entry(r);
        e.totp = e.totp.filter(|t| t.piece == 0);
        return e;
    }
    let at = date(r);
    let mut e = Entry {
        id: format!("id{}", r.below(4)),
        host: host(r),
        username: (*r.pick(&["al", "al", "al", "bo", ""])).into(),
        password: password(r),
        notes: notes(r),
        quick: r.one_in(2),
        created_at: at.min(100 + r.below(6)),
        updated_at: at,
        totp: code(r).filter(|t| t.piece == 0 || r.one_in(20)),
        login_url: page(r),
        second_factor: factor(r),
        label: label(r),
        retired_at: if r.one_in(12) { 99 } else { 0 },
        password_history: (0..if r.one_in(3) { r.below(12) } else { 0 })
            .map(|_| PastPassword { password: format!("pw{}", r.below(20)), replaced_at: 90 + r.below(12) })
            .collect(),
        alt_hosts: if r.one_in(8) { vec![host(r)] } else { vec![] },
        ..Entry::default()
    };
    match r.below(24) {
        0 => {
            e.item = Some(item(r, false));
            (e.host, e.username, e.password, e.totp) = Default::default();
        }
        1 => e.file = Some(file(r)),
        2 => e.passkey = gen::entry(r).passkey,
        3 => e.id = "vulti-shares".into(),
        4 => e.id = format!("vulti-activity-{}", r.below(3)),
        _ => {}
    }
    if r.one_in(5) {
        e.id = accepted_save_id(&e, &[]);
    }
    if r.one_in(5) {
        e.deleted = true;
        if r.one_in(2) {
            e = Entry { id: e.id, created_at: e.created_at, updated_at: e.updated_at, deleted: true, file: e.file, ..Entry::default() };
        }
    }
    e
}

/// `e` changed on some device, dated near it: often one second on, as an app
/// and a fold date a deletion.
fn edited(r: &mut Rng, e: &Entry) -> Entry {
    let other = an_entry(r);
    let mut out = e.clone();
    match r.below(9) {
        0 | 1 => {
            out.password = password(r);
            out.carry_password_history(e, date(r));
        }
        2 => out.notes = other.notes,
        3 => out.username = other.username,
        4 => out.label = other.label,
        5 => out.host = other.host,
        6 => out.totp = other.totp,
        _ => {
            out.deleted = !e.deleted;
            if r.one_in(2) {
                out.password = String::new();
            }
        }
    }
    out.updated_at = match r.below(5) {
        0 => e.updated_at,
        1 | 2 => e.updated_at.saturating_add(1),
        _ => date(r).max(e.updated_at),
    };
    out
}

/// What a locked device writes: an Add, an Edit of one of `known`, a Retire,
/// something that stands alone, or what it may not.
fn a_save(r: &mut Rng, known: &[Entry]) -> Entry {
    let mut e = an_entry(r);
    e.password_history.clear();
    e.id = format!("s{}", r.below(3));
    e.deleted = r.one_in(30);
    e.retired_at = 0;
    e.alt_hosts.truncate(r.below(2) as usize);
    if e.item.is_none() {
        e.totp = code(r);
    }
    if !known.is_empty() && r.one_in(2) {
        let k = r.pick(known);
        if k.item.is_none() {
            (e.host, e.username) = (k.host.clone(), k.username.clone());
        }
    }
    if r.one_in(2) {
        e.edit_of = Some(e.username.clone());
        if r.one_in(4) {
            e.username = "cy".into();
        }
        e.keeps_password = r.one_in(3);
        if !r.one_in(4) {
            const FIELDS: [&str; 7] = ["password", "username", "notes", "note_line", "totp", "second_factor", "label"];
            e.changes = FIELDS.iter().filter(|_| r.one_in(3)).map(|f| f.to_string()).collect();
        }
        if e.changes.iter().any(|c| c == "note_line") {
            e.note_line = (*r.pick(&["two", " four ", ""])).into();
        }
        e.agent_change = r.one_in(10);
        if r.one_in(6) {
            e.retired_at = e.updated_at;
        }
    }
    if r.one_in(10) {
        // A note Edit, for a note or not.
        let id = known.iter().filter(|k| k.item.is_some()).map(|k| k.id.clone()).next().unwrap_or("id1".into());
        e = Entry {
            id: e.id,
            updated_at: e.updated_at,
            item: Some(item(r, true)),
            edit_of: Some(id),
            notes: e.notes,
            changes: ["title", "notes"].iter().filter(|_| r.one_in(2)).map(|f| f.to_string()).collect(),
            ..Entry::default()
        };
    }
    e
}

/// A few rounds of: records written by unlocked sessions and locked devices,
/// then a reconcile of one kind, then what waits resolved.
#[test]
fn reconcile_and_resolve() {
    run("reconcile_and_resolve", 31, 24_000, state, |(setup, other), r, t| {
        let at = r.clone();
        let v = Vault::create(setup.group(), &setup.k, r);
        let again = || Vault::create(setup.group(), &setup.k, &mut at.clone()).session;
        let (mut log, mut mended) = (VaultLog::default(), false);
        let mut known: Vec<Entry> = Vec::new();
        for _ in 0..1 + r.below(3) {
            for _ in 0..1 + r.below(5) {
                let sealed = match r.below(20) {
                    0 => r.bytes(30),
                    1 => other.session.seal_entry(&v.public, &Entry { totp: None, ..an_entry(r) }, r).unwrap(),
                    // As a later version may write it.
                    2 => v.seal_authored(r#"{"id":"a","host":"bank.com","password":{"v":2}}"#, AAD, r),
                    3..=9 => {
                        let e = a_save(r, &known);
                        let s = v.public.seal_entry(&e, r).unwrap();
                        if r.one_in(6) {
                            log.add(&v.public.seal_entry(&e, r).unwrap());
                        }
                        s
                    }
                    k => {
                        let e = if known.is_empty() || r.one_in(2) { an_entry(r) } else { edited(r, r.clone().pick(&known)) };
                        known.push(e.clone());
                        // As it is, with its own change times; or as an app
                        // saves it, stamped against what it read.
                        if k < 13 {
                            // A piece of a code, which no session writes, makes
                            // what is written of it fail.
                            let mut e = e;
                            if r.one_in(30) {
                                e.totp.iter_mut().for_each(|t| t.piece = 2);
                            }
                            v.seal_authored(&serde_json::to_string(&e).unwrap(), AAD, r)
                        } else {
                            match v.session.seal_entry(&v.public, &e, r) {
                                Ok(s) => s,
                                Err(_) => continue,
                            }
                        }
                    }
                };
                log.add(&sealed);
            }
            if r.one_in(5) {
                // One login added on several devices before they met.
                let e = Entry { password: password(r), file: None, item: None, passkey: None, deleted: false, retired_at: 0, ..an_entry(r) };
                for i in 0..2 + r.below(3) {
                    let x = Entry { id: format!("ap{i}"), host: e.host.clone(), username: e.username.clone(), password: e.password.clone(), ..an_entry(r) };
                    let x = Entry { file: None, item: None, passkey: None, deleted: r.one_in(20), ..x };
                    log.add(&v.seal_authored(&serde_json::to_string(&x).unwrap(), AAD, r));
                    known.push(x);
                }
            }
            if r.one_in(5) {
                // A login, deleted or not, while a change waits for it or for
                // its shared host as a whole; perhaps another on that host.
                let hosts = ["acme.okta.com", "evil.okta.com", "okta.com", "bank.com"];
                let (one, two) = (*r.pick(&hosts), *r.pick(&hosts));
                let was = Entry { id: "sh0".into(), host: one.into(), updated_at: 100, ..Entry { username: "al".into(), password: password(r), ..Default::default() } };
                let gone = Entry { id: "sh0".into(), deleted: true, updated_at: 100 + *r.pick(&[1, 2, 5]), ..Entry::default() };
                let other = Entry { id: "sh1".into(), host: two.into(), password: password(r), updated_at: date(r), ..was.clone() };
                let mut edit = Entry { id: "sh2".into(), host: (*r.pick(&[one, one, "okta.com", "okta.com.."])).into(), password: password(r), updated_at: 98 + r.below(8), edit_of: Some("al".into()), ..was.clone() };
                if r.one_in(2) {
                    edit.changes = vec!["password".into()];
                }
                match r.below(6) {
                    0 => {
                        // The Edit that a fold of `sh0` left (`fold_edit_id`).
                        edit.updated_at = 100;
                        let d = sha2::Sha256::digest(b"vulti/accepted/v1fold:sh0:100");
                        edit.id = hex::encode(&d[..16]);
                    }
                    1 => {
                        // An Add, and the deletion of the entry it became
                        // before, dated about the same.
                        edit.edit_of = None;
                        let id = accepted_save_id(&edit, &[]);
                        let marker = Entry { id, deleted: true, updated_at: edit.updated_at + 1 - r.below(3), ..Entry::default() };
                        log.add(&v.seal_authored(&serde_json::to_string(&marker).unwrap(), AAD, r));
                    }
                    _ => {}
                }
                for e in [Some(was), r.one_in(2).then_some(gone), r.one_in(2).then_some(other)].into_iter().flatten() {
                    log.add(&v.seal_authored(&serde_json::to_string(&e).unwrap(), AAD, r));
                    known.push(e);
                }
                log.add(&v.public.seal_entry(&edit, r).unwrap());
            }
            if r.one_in(6) {
                // Early copies of a login, as this version and as a released
                // one names them, beside it; its host written in ways that one
                // of the two reads as another site.
                let hosts: &[&str] = *r.pick(&[&["acme.okta.com"][..], &["10.0.0.1", "10.0.0.01"], &["127.0.0.1", "127.1"], &["bank.com", "www.bank.com"]]);
                let id_for = |host: &str| accepted_save_id(&Entry { host: host.into(), username: "al".into(), ..Entry::default() }, &[]);
                for i in 0..2 + r.below(2) {
                    let host = *r.pick(hosts);
                    let id = match r.below(4) {
                        0 => id_for(&vulti_core::sites::released_site(host).unwrap()),
                        1 => id_for(host),
                        _ => format!("typed{i}"),
                    };
                    let e = Entry { id, host: host.into(), username: "al".into(), file: None, item: None, passkey: None, deleted: false, ..an_entry(r) };
                    log.add(&v.seal_authored(&serde_json::to_string(&e).unwrap(), AAD, r));
                    known.push(e);
                }
            }
            let now = if r.one_in(20) { date(r) } else { 100 + r.below(20) };
            let (what, op) = match r.below(6) {
                0 => ("reconcile_copies", Op::Copies),
                1 => ("reconcile_merging", Op::Merging(known.first().map_or("id1".into(), |e| e.id.clone()))),
                _ => ("reconcile", Op::Reconcile),
            };
            let given = both(t, what, &v.side(), &again, &mut log, mended, &op, now, r);
            mended = true;
            let Ok(Some(given)) = given else {
                // The same again: whether it fails for good.
                let next = both(t, "after_an_error", &v.side(), &again, &mut log, mended, &op, now.wrapping_add(1), r);
                t.count(if next.is_err() { "fails_again" } else { "goes_on" });
                break;
            };
            let ids: std::collections::BTreeSet<&str> = given.entries.iter().map(|e| e.id.as_str()).collect();
            t.count(if ids.len() < given.entries.len() { "one_id_twice" } else { "ids_apart" });
            t.add("accepted", given.accepted as u64);
            t.add("pending", given.pending.len() as u64);
            t.add("deleted", given.deleted.len() as u64);
            t.add("dropped", given.dropped as u64);
            t.add("live", given.entries.len() as u64);
            for p in given.pending.iter().take(2) {
                let mut to = p.matches.first().cloned().unwrap_or("id0".into());
                if let Some(e) = given.entries.iter().find(|e| p.retire && e.retired_at != 0) {
                    // A Retire of a login that is retired already.
                    to = e.id.clone();
                }
                let (what, how) = match r.below(5) {
                    0 => ("reject", Resolution::Reject),
                    1 => ("add_as_new", Resolution::AddAsNew),
                    2 if r.one_in(3) => ("update_of_any", Resolution::Update { entry_id: format!("id{}", r.below(4)) }),
                    _ => ("update", Resolution::Update { entry_id: to }),
                };
                let record = if r.one_in(30) { "none".into() } else { p.record.clone() };
                let _ = both(t, what, &v.side(), &again, &mut log, mended, &Op::Resolve(record, how), now.wrapping_add(1), r);
            }
            known.extend(given.entries);
        }
    });
}

/// Logs that have retired much: with few and many batches, near the number at
/// which a reconcile signs them all again, and near what one batch lists.
#[test]
fn many_batches() {
    let state = |r: &mut Rng| {
        let setup = Setup::new(r);
        let v = Vault::create(setup.group(), &setup.k, r);
        let other = Vault::create(setup.group(), &setup.k, r);
        let small: Vec<_> = (0..38)
            .map(|_| {
                let mut ids: Vec<String> = (0..1 + r.below(4)).map(|_| hex::encode(r.bytes(32))).collect();
                ids.sort();
                logs::sign(&v.keys, ids, r)
            })
            .collect();
        let full: Vec<_> = [1024, 1000, 990]
            .map(|n| {
                let mut ids: Vec<String> = (0..n).map(|_| hex::encode(r.bytes(32))).collect();
                ids.sort();
                logs::sign(&v.keys, ids, r)
            })
            .into();
        let foreign = logs::sign(&other.keys, vec![hex::encode(r.bytes(32))], r);
        (setup, v, small, full, foreign)
    };
    run("many_batches", 32, 1_200, state, |(setup, v, small, full, foreign), r, t| {
        let mut p = logs::Parts::default();
        let hold = |p: &mut logs::Parts, (b, batch): &(String, vulti_core::sync::Batch)| {
            p.retired.extend(batch.ids.iter().map(|id| (id.clone(), format!("b:{b}"))));
            p.batches.insert(b.clone(), batch.clone());
        };
        for b in full.iter().filter(|_| r.one_in(2)) {
            hold(&mut p, b);
        }
        let n = 30 + r.below(6) as usize;
        for b in small.iter().skip(r.below(3) as usize).take(n) {
            hold(&mut p, b);
        }
        if r.one_in(4) {
            hold(&mut p, foreign);
        }
        // Junk, which a reconcile retires: none, a few, or many.
        for _ in 0..*r.pick(&[0, 0, 1, 3, 40, 1030]) {
            let b = r.bytes(20);
            p.records.insert(logs::id_of(&b), hex::encode(b));
        }
        let mut log = p.log();
        // Mended first or not: only what is proven is signed again.
        let before = log.batch_count();
        let again = || Vault::create(setup.group(), &setup.k, &mut Rng::raw(1)).session;
        let _ = both(t, "reconcile", &v.side(), &again, &mut log, false, &Op::Reconcile, 100, r);
        t.count(if log.batch_count() < before { "merged" } else { "not_merged" });
    });
}
