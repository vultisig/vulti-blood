//! The algebra of the merge on generated versions, on the reference and on
//! the Blood library.
//!
//! merge.rs has no merge(a, b): `merge_versions(newest, others)` is told
//! which version is newest and says None when nothing of the others counts.
//! `merge` here is what reconcile makes of it: the newest by date (ties by
//! content; reconcile's tie is the greater record id, a hash of the sealed
//! bytes, which a merge has not), merged with the rest, or as it is on
//! None, and written with `compact`. The date stays the newest's: the
//! `+ 1` reconcile adds is not merge.rs's.

use vb_kit::Rng;
use vb_merge::blood::Blood;
use vb_merge::gen::{entry, family, version_of};
use vb_merge::reference::{parse, write, RustRef};
use vb_merge::{frame_entries, Merge};
use vulti_core::merge::{stamp, stamped, FIELDS};
use vulti_core::vault::Entry;

type Doc = Vec<u8>;

fn merge(m: &dyn Merge, versions: &[&Doc]) -> Doc {
    let mut all: Vec<&Doc> = versions.to_vec();
    let newest = (0..all.len())
        .max_by_key(|&i| (parse(all[i]).unwrap().updated_at, all[i].clone()))
        .unwrap();
    all.swap(0, newest);
    let out = m.versions(&frame_entries(&all)).expect("versions that read");
    m.compact(if out[0] == 1 { &out[1..] } else { all[0] }).expect("an entry that reads")
}

/// The fields' values, and when each changed.
fn fields(d: &Doc) -> (Vec<String>, Vec<u64>) {
    let e = parse(d).unwrap();
    let v = serde_json::to_value(&e).unwrap();
    (
        FIELDS.iter().map(|f| v[*f].to_string()).collect(),
        FIELDS.iter().map(|f| stamp(&e, f)).collect(),
    )
}

fn ahead(d: &Doc) -> bool {
    let e = parse(d).unwrap();
    e.stamps.values().any(|&at| at > e.updated_at)
}

/// In every field where the two results differ, two of the versions hold one
/// value from different times and the third's change is between them.
fn forgotten(all: [&Doc; 3], left: &[String], right: &[String]) -> bool {
    let f = all.map(fields);
    (0..FIELDS.len()).filter(|&i| left[i] != right[i]).all(|i| {
        [(0, 1, 2), (0, 2, 1), (1, 2, 0)].iter().any(|&(x, y, z)| {
            let (lo, hi) = (f[x].1[i].min(f[y].1[i]), f[x].1[i].max(f[y].1[i]));
            f[x].0[i] == f[y].0[i] && f[z].0[i] != f[x].0[i] && lo <= f[z].1[i] && f[z].1[i] <= hi
        })
    })
}

/// Two of the versions changed a field at one time to different values.
fn tied(all: [&Doc; 3]) -> bool {
    let f = all.map(fields);
    (0..FIELDS.len())
        .any(|i| [(0, 1), (0, 2), (1, 2)].iter().any(|&(x, y)| f[x].1[i] == f[y].1[i] && f[x].0[i] != f[y].0[i]))
}

#[derive(Default, Debug, PartialEq, Eq)]
struct Found {
    triples: usize,
    /// merge(a, b) != merge(b, a)
    commute: usize,
    /// merge(a, a) != a
    idempotent: usize,
    /// merge of three in one call depends on their order
    order: usize,
    /// merge(a, merge(b, c)) != merge(merge(a, b), c); of these, by the
    /// first of these that differs:
    associate: usize,
    /// a field's value, with a deletion among the three
    values_deleted: usize,
    /// a field's value, with no deletion, and a field the three hold
    /// different values of changed at one time in two of them (settled by
    /// the versions' content, which a merge changes)
    values_tied: usize,
    /// a field's value, with neither, and a change time past its version's
    /// own date (`stamped` never makes one, and `compact` drops it)
    values_ahead: usize,
    /// a field's value, with none of these, and one value changed to at two
    /// times where the third version holds another (see
    /// `a_later_change_to_the_same_value_is_forgotten`)
    values_forgotten: usize,
    /// a field's value, with none of these
    values: usize,
    /// a field's change time
    times: usize,
    /// created_at or the password history (or a member that is no field)
    rest: usize,
}

/// The counts, and every result, so that two implementations can be
/// compared too.
fn examine(m: &dyn Merge, triples: &[[Doc; 3]]) -> (Found, Vec<Doc>) {
    let mut f = Found { triples: triples.len(), ..Found::default() };
    let mut all = Vec::new();
    for [a, b, c] in triples {
        let ab = merge(m, &[a, b]);
        f.commute += (ab != merge(m, &[b, a])) as usize;
        for x in [a, b, c] {
            f.idempotent += (merge(m, &[x, x]) != m.compact(x).unwrap()) as usize;
        }
        let whole = merge(m, &[a, b, c]);
        for o in [[a, c, b], [b, a, c], [b, c, a], [c, a, b], [c, b, a]] {
            f.order += (merge(m, &o) != whole) as usize;
        }
        let left = merge(m, &[&ab, c]);
        let right = merge(m, &[a, &merge(m, &[b, c])]);
        if left != right {
            f.associate += 1;
            let (l, r) = (fields(&left), fields(&right));
            if l.0 != r.0 {
                if [a, b, c].iter().any(|d| parse(d).unwrap().deleted) {
                    f.values_deleted += 1;
                } else if tied([a, b, c]) {
                    f.values_tied += 1;
                } else if [a, b, c].iter().any(|d| ahead(d)) {
                    f.values_ahead += 1;
                } else if forgotten([a, b, c], &l.0, &r.0) {
                    f.values_forgotten += 1;
                } else {
                    f.values += 1;
                }
            } else if l.1 != r.1 {
                f.times += 1;
            } else {
                f.rest += 1;
            }
        }
        all.extend([ab, whole, left, right]);
    }
    (f, all)
}

fn three(all: Vec<Entry>) -> [Doc; 3] {
    let d: Vec<Doc> = (0..3).map(|i| write(&all[i % all.len()])).collect();
    d.try_into().unwrap()
}

/// Any versions at all: ties, dates from nowhere, deletions.
fn any(seed: u64, n: usize) -> Vec<[Doc; 3]> {
    let mut r = Rng::new(seed);
    (0..n)
        .map(|_| {
            let mut all = family(&mut r);
            for e in &mut all {
                e.id = "one".into();
            }
            three(all)
        })
        .collect()
}

/// Three edits of one version made apart, each sealed as seal_entry does,
/// at times of their own; none a deletion.
fn edits_apart(seed: u64, n: usize) -> Vec<[Doc; 3]> {
    let mut r = Rng::new(seed);
    (0..n)
        .map(|_| {
            let mut base = entry(&mut r, "one");
            base.updated_at = 100;
            let base = stamped(&base, None);
            let mut at = [200 + r.below(50), 300 + r.below(50), 400 + r.below(50)];
            at.rotate_left(r.below(3) as usize);
            three(
                at.iter()
                    .map(|&t| {
                        let mut e = version_of(&mut r, &base);
                        e.deleted = false;
                        e.updated_at = t;
                        vulti_core::merge::compact(stamped(&e, Some(&base)))
                    })
                    .collect(),
            )
        })
        .collect()
}

fn both(name: &str, triples: &[[Doc; 3]]) -> Found {
    let (rust, rust_all) = examine(&RustRef, triples);
    println!("{name}\n  reference: {rust:?}");
    if let Some(blood) = Blood::load_or_skip() {
        let (b, b_all) = examine(&blood, triples);
        println!("  Blood:     {b:?}, {} traps", blood.traps());
        assert_eq!(blood.traps(), 0);
        assert_eq!(b, rust);
        assert!(b_all == rust_all, "a merge differs from the reference's");
    }
    rust
}

/// These hold whatever the versions are.
fn assert_laws(f: &Found) {
    assert_eq!((f.commute, f.idempotent, f.order), (0, 0, 0), "{f:?}");
}

#[test]
fn on_any_versions() {
    let f = both("any versions", &any(7, 2_000));
    assert_laws(&f);
    assert_eq!(f.values, 0, "{f:?}");
    // Not associative, in the reference as in the port: recorded, not fixed.
    assert!(f.associate > 0);
}

#[test]
fn on_edits_made_apart() {
    let f = both("edits made apart", &edits_apart(8, 2_000));
    assert_laws(&f);
    // The same values whatever is merged first; what differs is a change
    // time, `created_at` or the history (see the tests below).
    assert_eq!(f.values + f.values_ahead + f.values_tied + f.values_deleted, 0, "{f:?}");
    assert!(f.associate > 0);
}

fn each(check: impl Fn(&dyn Merge)) {
    check(&RustRef);
    if let Some(blood) = Blood::load_or_skip() {
        check(&blood);
        assert_eq!(blood.traps(), 0);
    }
}

fn edit(base: &Entry, at: u64, f: impl FnOnce(&mut Entry)) -> Doc {
    let mut e = Entry { updated_at: at, ..base.clone() };
    f(&mut e);
    write(&vulti_core::merge::compact(stamped(&e, Some(base))))
}

fn login() -> Entry {
    let e = Entry {
        id: "a".into(),
        host: "bank.com".into(),
        username: "alice".into(),
        password: "pw1".into(),
        quick: true,
        created_at: 100,
        updated_at: 100,
        ..Entry::default()
    };
    stamped(&e, None)
}

/// What the reference does, kept here so that a change shows: None says
/// "the values are the newest's", and with it goes the later change time of
/// a value that was the same. Merged one after another, an older change can
/// then win.
#[test]
fn a_later_change_to_the_same_value_is_forgotten() {
    let base = login();
    let a = edit(&base, 400, |e| e.notes = "n".into());
    let b = edit(&base, 243, |e| e.label = "home".into());
    let c = edit(&base, 304, |e| e.label = "home".into());
    let d = edit(&base, 270, |e| e.label = "work".into());
    each(|m| {
        let at_once = parse(&merge(m, &[&a, &b, &c, &d])).unwrap();
        assert_eq!(at_once.label, "home");
        let abc = merge(m, &[&merge(m, &[&a, &b]), &c]);
        assert_eq!(stamp(&parse(&abc).unwrap(), "label"), 243);
        assert_eq!(parse(&merge(m, &[&abc, &d])).unwrap().label, "work");
    });
}

/// Likewise: two devices change only the password. The newer version has
/// the newest change of every field, so nothing is merged and the other
/// password is in no history.
#[test]
fn a_password_changed_on_both_devices_is_lost_when_nothing_else_differs() {
    let base = login();
    let a = edit(&base, 400, |e| {
        e.password = "pw2".into();
        e.carry_password_history(&base, 400);
    });
    let b = edit(&base, 300, |e| {
        e.password = "pw3".into();
        e.carry_password_history(&base, 300);
    });
    each(|m| {
        let got = parse(&merge(m, &[&a, &b])).unwrap();
        assert_eq!(got.password, "pw2");
        assert!(got.password_history.iter().all(|p| p.password != "pw3"));
        // With an edit of another field beside it, it is kept.
        let b2 = edit(&base, 300, |e| {
            e.password = "pw3".into();
            e.label = "work".into();
        });
        let got = parse(&merge(m, &[&a, &b2])).unwrap();
        assert!(got.password_history.iter().any(|p| p.password == "pw3"));
    });
}
