//! The algebra of the merge on generated versions, on the reference and on
//! the Blood library.
//!
//! merge.rs has no merge(a, b): `merge_versions(newest, others)` is told
//! which version is newest and says None when nothing of the others counts.
//! `merge` here is what reconcile makes of it: the newest by date (ties by
//! content; reconcile's tie is the greater record id, a hash of the sealed
//! bytes, which a merge has not), merged with the rest, or as it is on
//! None, in normal form (`normal`). The date stays the newest's: reconcile
//! sets it (merge.rs `after`).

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
    normal(if out[0] == 1 { &out[1..] } else { all[0] })
}

/// As the merge reads it. On None the newest stays spelled as it was (a
/// change time past its date, a history out of order), and the next merge
/// reads the same from it as from this.
fn normal(d: &[u8]) -> Doc {
    write(&vulti_core::merge::normal(&parse(d).unwrap()))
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
    /// a field's value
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
            f.idempotent += (merge(m, &[x, x]) != normal(x)) as usize;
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
                f.values += 1;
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

/// Any versions at all: ties, dates and change times from nowhere, and
/// deletions when `deleted`.
fn any(seed: u64, n: usize, deleted: bool) -> Vec<[Doc; 3]> {
    let mut r = Rng::new(seed);
    (0..n)
        .map(|_| {
            let mut all = family(&mut r);
            for e in &mut all {
                e.id = "one".into();
                e.deleted &= deleted;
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

/// Triples of each kind; `VB_TRIPLES` for more or fewer.
fn triples() -> usize {
    std::env::var("VB_TRIPLES").map_or(20_000, |s| s.parse().expect("a number"))
}

fn assert_join(f: &Found) {
    assert_eq!(*f, Found { triples: f.triples, ..Found::default() });
}

#[test]
fn on_any_versions_not_deleted() {
    assert_join(&both("any versions, none deleted", &any(7, triples(), false)));
}

#[test]
fn on_edits_made_apart() {
    assert_join(&both("edits made apart", &edits_apart(8, triples())));
}

/// A marker keeps nothing of what it deleted, so what an edit from before
/// it had is in the merge with a later edit only when the two met first
/// (blood/merge/HARDENING.md). All else holds.
#[test]
fn on_versions_some_deleted() {
    let triples = any(9, triples(), true);
    let f = both("any versions, some deleted", &triples);
    assert_eq!((f.commute, f.idempotent, f.order), (0, 0, 0), "{f:?}");
    let mut out_of_order = 0;
    for [a, b, c] in &triples {
        let m = &RustRef;
        if merge(m, &[&merge(m, &[a, b]), c]) != merge(m, &[a, &merge(m, &[b, c])]) {
            out_of_order += 1;
            let e = [a, b, c].map(|d| parse(d).unwrap());
            // Always a deletion, with an edit no newer and one no older.
            let between = e.iter().any(|d| {
                d.deleted
                    && e.iter().any(|x| !x.deleted && x.updated_at <= d.updated_at)
                    && e.iter().any(|x| !x.deleted && x.updated_at >= d.updated_at)
            });
            assert!(between, "a violation with no deletion between two edits");
        }
    }
    assert_eq!(out_of_order, f.associate);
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

/// Two devices make the same change at different times, and a third another
/// between them: the last one wins, whichever two merge first.
#[test]
fn a_later_change_to_the_same_value_counts() {
    let base = login();
    let a = edit(&base, 400, |e| e.notes = "n".into());
    let b = edit(&base, 243, |e| e.label = "home".into());
    let c = edit(&base, 304, |e| e.label = "home".into());
    let d = edit(&base, 270, |e| e.label = "work".into());
    each(|m| {
        let abc = merge(m, &[&merge(m, &[&a, &b]), &c]);
        assert_eq!(stamp(&parse(&abc).unwrap(), "label"), 304);
        assert_eq!(parse(&merge(m, &[&abc, &d])).unwrap().label, "home");
        assert_eq!(merge(m, &[&abc, &d]), merge(m, &[&a, &b, &c, &d]));
    });
}

/// Two devices change only the password: the one that loses is in the
/// history, though every field of the newer version is the newest.
#[test]
fn a_password_changed_on_both_devices_is_kept() {
    let base = login();
    let changed = |at: u64, to: &str| {
        edit(&base, at, |e| {
            e.password = to.into();
            e.carry_password_history(&base, at);
        })
    };
    let (a, b) = (changed(400, "pw2"), changed(300, "pw3"));
    each(|m| {
        let got = parse(&merge(m, &[&a, &b])).unwrap();
        assert_eq!(got.password, "pw2");
        let past: Vec<(&str, u64)> =
            got.password_history.iter().map(|p| (p.password.as_str(), p.replaced_at)).collect();
        assert_eq!(past, [("pw1", 400), ("pw3", 300)]);
    });
}
