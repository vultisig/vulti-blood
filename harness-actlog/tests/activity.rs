//! blood/actlog against vulti-core's activity.rs: what works on events and
//! entries alone (events, records), and what needs a vault (add_to,
//! keep_decoy). The box is in tests/boxes.rs. How to replay: src/run.rs.

use va_actlog::gen::*;
use va_actlog::run::run;
use va_actlog::*;
use vulti_core::activity::{self, Event};
use vulti_core::sync::VaultLog;
use vulti_core::vault::Entry;

/// What Rust's `Option` of some bytes is as an answer.
fn some(o: Option<Vec<u8>>) -> Answer {
    Ok(o.map_or((false, vec![1]), |b| (true, b)))
}

/// A `None` of the seam has nothing after its tag; `some` marks it.
fn blood(op: i64, n1: u64, n2: u64, a: &[u8], b: &[u8], c: &[u8], d: &[u8]) -> Answer {
    match blood::call(op, n1, n2, a, b, c, d)? {
        (false, _) => Ok((false, vec![1])),
        yes => Ok(yes),
    }
}

fn read_of(e: &Entry) -> Option<Vec<u8>> {
    activity::read_record(e).map(|(d, ev)| [vec![d], e.updated_at.to_le_bytes().to_vec(), rows(&ev)].concat())
}

/// Event::new, line, newest, record_entry and read_record of what it wrote:
/// 100,000 logs of 0 to 2,000 events.
#[test]
fn logs() {
    run("logs", 1, 100_000, |_| (), |_, r, t| {
        let (kind, site, name) = (text(r), text(r), text(r));
        let (at, count) = (clock(r), r.next() as u32);
        let e = Event::new(&kind, &site, &name, count, at, &mut r.clone());
        let id = r.bytes(8);
        t.same("new", &blood(1, at, count.into(), kind.as_bytes(), site.as_bytes(), name.as_bytes(), &id), &some(Some(rows(&[e]))));

        let list = events(r);
        let given = rows(&list);
        t.add("events", list.len() as u64);
        t.count(match list.len() {
            0 => "size=0",
            1..=100 => "size<=100",
            _ => "size>100",
        });
        let few = &list[..list.len().min(8)];
        t.same("line", &blood(2, 0, 0, &rows(few), &[], &[], &[]), &some(Some(pieces(few.iter().map(Event::line)))));
        let newest = activity::newest(list.iter().cloned());
        if newest.len() == activity::MAX_SHOWN {
            t.count("newest=100");
        }
        t.same("newest", &blood(3, 0, 0, &given, &[], &[], &[]), &some(Some(rows(&newest))));

        let (device, at) = (r.next() as u8, clock(r));
        let e = activity::record_entry(device, &list, at);
        t.same("record_entry", &blood(4, device.into(), at, &given, &[], &[], &[]), &some(Some(json(&e))));
        let sealed_as = serde_json::to_string(&serde_json::to_string(&e).unwrap()).unwrap().len();
        t.must("a record measures 3072", sealed_as == 3072);
        t.same("read_record", &blood(5, 0, 0, &json(&e), &[], &[], &[]), &some(read_of(&e)));
    });
}

/// Damaged records: rows as a file, another version or a hostile device may
/// have them. The same are refused, and the others read the same.
#[test]
fn damaged_records() {
    run("damaged records", 2, 100_000, |_| (), |_, r, t| {
        let list: Vec<Event> = (0..r.below(5)).map(|_| event(r, 1 << 40)).collect();
        let mut e = Entry { id: record_id(r), updated_at: clock(r), ..Entry::default() };
        let whole = if r.one_in(2) { rows(&list) } else { serde_json::to_vec_pretty(&serde_json::from_slice::<serde_json::Value>(&rows(&list)).unwrap()).unwrap() };
        e.notes = String::from_utf8_lossy(&damage(r, &whole)).into_owned();
        let read = read_of(&e);
        t.count(if read.is_some() { "read" } else { "refused" });
        t.same("read_record", &blood(5, 0, 0, &json(&e), &[], &[], &[]), &some(read));

        let id = if r.one_in(4) { text(r) } else { e.id.clone() };
        let device = activity::record_device(&id);
        t.count(if device.is_some() { "a record's id" } else { "no record's id" });
        t.same("record_device", &blood(6, 0, 0, id.as_bytes(), &[], &[], &[]), &some(device.map(|d| vec![d])));
        t.must("is_record", blood::call(17, 0, 0, id.as_bytes(), &[], &[], &[]).map(|a| a.0) == Ok(device.is_some()));
    });
}

/// events_of, logins_of and add_to over a vault's entries. `add_to` is
/// Rust's own, with a real session and log: the record it wrote (or that it
/// wrote none) against Blood's `add_plan`.
#[test]
fn vaults() {
    run("vaults", 3, 100_000, Vault::new, |v, r, t| {
        let list = vault_entries(r);
        let given = entries(&list);
        t.add("entries", list.len() as u64);
        t.same("events_of", &blood(7, 0, 0, &given, &[], &[], &[]), &some(Some(rows(&activity::events_of(&list)))));
        t.same("logins_of", &blood(10, 0, 0, &given, &[], &[], &[]), &some(Some(logins_of(&list))));

        // Events the vault has already, some of them new.
        let mut more: Vec<Event> = (0..r.below(5)).map(|_| event(r, 40)).collect();
        if r.one_in(3) {
            more.extend(activity::events_of(&list).into_iter().take(r.below(4) as usize));
        }
        if r.one_in(3) {
            more.retain(|_| r.one_in(4));
        }
        let (device, now) = (if r.one_in(9) { r.next() as u8 } else { 1 + r.below(3) as u8 }, clock(r));
        let mut log = VaultLog::default();
        let wrote = activity::add_to(&v.session, &v.public, &mut log, &list, device, more.clone(), now, r).unwrap();
        t.must("the log has what it wrote", log.len() == wrote.is_some() as usize);
        t.count(if wrote.is_some() { "add_to wrote" } else { "add_to wrote none" });
        t.same("add_to", &blood(8, device.into(), now, &given, &rows(&more), &[], &[]), &some(wrote.map(|e| json(&e))));
    });
}

fn logins_of(list: &[Entry]) -> Vec<u8> {
    logins(&activity::logins_of(list))
}

/// keep_decoy_with: Rust's own, with a real vault, its decoy vault and the
/// decoy's log, against Blood's `keep_decoy_plan` with its caller's steps
/// done here, in Rust's order and from the same random bytes: the two logs
/// must be the same byte for byte, sealed records and all.
#[test]
fn decoys() {
    let state = |r: &mut Rng| {
        let v = Vault::new(r);
        let d = v.decoy(r);
        (v, d)
    };
    run("decoys", 4, 10_000, state, |(v, d), r, t| {
        let now = clock(r);
        let key = v.derived_key(b"vulti/activity/copy/v1");
        let list: Vec<Entry> = (0..r.below(4)).map(|_| if r.one_in(9) { login(r) } else { record(r) }).collect();
        // The decoy's log: records of its own, and what a keep_decoy before
        // this one left there (copies of the real events).
        let mut log = VaultLog::default();
        for i in 0..r.below(3) {
            let mut e = record(r);
            e.id = format!("{}{}", activity::RECORD_PREFIX, i + 1);
            e.updated_at = if r.one_in(9) { u64::MAX } else { NOW - r.below(100) };
            e.created_at = e.updated_at;
            assert!(log.add(&d.session.seal_entry(&d.public, &e, r).unwrap()));
        }
        let mut wanted: Vec<Entry> = (0..r.below(6)).map(|_| login(r)).collect();
        if r.one_in(3) {
            let before = NOW - 200;
            activity::keep_decoy_with(&v.session, &v.public, &mut VaultLog::default(), &list, &d.public, &mut log, 1, &wanted, before, r).unwrap();
            t.count("kept before");
        }
        if r.one_in(3) {
            wanted.clear();
        }
        let device = 1 + r.below(3) as u8;
        let mut real_log = VaultLog::default();
        let (mut my_log, mut my_real_log, mut mine) = (log.clone(), real_log.clone(), r.clone());
        let (changed, written) = activity::keep_decoy_with(
            &v.session, &v.public, &mut real_log, &list, &d.public, &mut log, device, &wanted, now, r,
        )
        .unwrap();
        t.count(if changed.decoy_changed { "decoy changed" } else { "decoy unchanged" });
        t.count(if changed.real_changed { "real changed" } else { "real unchanged" });

        let ds = v.session.open_decoy(&d.public).unwrap();
        let theirs = ds.reconcile(&d.public, &mut my_log, now, &mut mine).unwrap().entries;
        let plan = blood::call(9, device.into(), now, &key, &entries(&list), &entries(&theirs), &entries(&wanted));
        let Ok((true, plan)) = plan else {
            t.fail("keep_decoy_plan", format!("{:?}", plan.map(|p| p.0)));
            return;
        };
        let plan: serde_json::Value = serde_json::from_slice(&plan).unwrap();
        let real: Option<Entry> = serde_json::from_value(plan["real"].clone()).unwrap();
        let decoy: Vec<Entry> = serde_json::from_value(plan["decoy"].clone()).unwrap();
        t.add("decoy records", decoy.len() as u64);
        for e in &decoy {
            my_log.add(&ds.seal_entry(&d.public, e, &mut mine).unwrap());
        }
        if !decoy.is_empty() {
            ds.reconcile(&d.public, &mut my_log, now, &mut mine).unwrap();
        }
        if let Some(e) = &real {
            my_real_log.add(&v.session.seal_entry(&v.public, e, &mut mine).unwrap());
        }
        t.must("decoy_changed", changed.decoy_changed != decoy.is_empty());
        t.must("real_changed", changed.real_changed == real.is_some());
        t.same("the real record", &some(real.map(|e| json(&e))), &some(written.map(|e| json(&e))));
        t.must("the decoy's log", serde_json::to_vec(&my_log).unwrap() == serde_json::to_vec(&log).unwrap());
        t.must("the real log", serde_json::to_vec(&my_real_log).unwrap() == serde_json::to_vec(&real_log).unwrap());
        t.must("as many random bytes", mine.next() == r.clone().next());
    });
}
