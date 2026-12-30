//! Every device must decide the same: the decision does not depend on the
//! order in which records, devices, changes or roster ids are supplied.
//! The same checks on the Rust reference and on Blood.

use vb_behind::frames::*;
use vb_behind::gen::{self, shuffle};
use vb_behind::reference::behind::DeviceBehind;
use vb_behind::{Behind, RustRef, Seam};
use vb_kit::Rng;

const VAULTS: usize = 2_000;
const ORDERS: usize = 5;

/// The list with its own order put aside.
fn as_set(v: &[DeviceBehind]) -> Vec<Vec<u8>> {
    let mut s: Vec<Vec<u8>> = v.iter().map(|d| write_behind(std::slice::from_ref(d))).collect();
    s.sort();
    s
}

fn order_does_not_matter(u: &dyn Behind, name: &str) {
    let mut r = Rng::new(0x0_4DE4);
    let r = &mut r;
    let (mut asked, mut orders) = (0, 0);
    for _ in 0..VAULTS {
        // The whole path: one record a device, the entries in any order,
        // the same bytes out.
        let mut entries = gen::random_vault(r);
        let mut gone = gen::random_deleted(r);
        let clock = gen::clock(r);
        // One device under two ids, at times.
        if r.chance(1, 4) {
            entries.push(gen::entry("vulti-device-01", "twin", gen::NOW - 5, "{\"w\":7}"));
        }
        let first = u.of_entries(&write_entries(&entries), &write_deleted(&gone), clock).expect("well formed");

        // of_devices: the changes' order changes nothing; the devices'
        // order is the answer's, and each device's answer stays.
        let mut seen = gen::random_read(r);
        let mut times = gen::random_times(r);
        let of = |u: &dyn Behind, s: &[_], t: &[u64]| {
            read_behind(&u.of_devices(&write_read(s), &write_times(t)).expect("well formed")).unwrap()
        };
        let per_device = of(u, &seen, &times);

        // unseen_devices: the same devices asked about.
        let (mut records, me, mut roster, now) = gen::random_ask(r);
        if r.chance(1, 4) {
            let twin = DeviceBehind { last_seen: gen::NOW - 5, ..records[0].clone() };
            records.push(twin);
        }
        let ask = |u: &dyn Behind, b: &[DeviceBehind], roster: &[u8]| {
            read_behind(&u.unseen_devices(&write_behind(b), me as u64, roster, now).expect("well formed")).unwrap()
        };
        let who = ask(u, &records, &roster);
        asked += who.len();

        for _ in 0..ORDERS {
            orders += 1;
            shuffle(r, &mut entries);
            shuffle(r, &mut gone);
            assert_eq!(u.of_entries(&write_entries(&entries), &write_deleted(&gone), clock).as_ref(), Some(&first), "{name}: {entries:?}");

            shuffle(r, &mut times);
            assert_eq!(of(u, &seen, &times), per_device, "{name}: changes {times:?}");
            let mut other = seen.clone();
            shuffle(r, &mut other);
            let got = of(u, &other, &times);
            assert_eq!(as_set(&got), as_set(&per_device), "{name}: devices {other:?}");
            assert!(got.iter().map(|d| d.id).eq(other.iter().map(|d| d.device.id)), "{name}: in the order given");

            shuffle(r, &mut roster);
            assert_eq!(ask(u, &records, &roster), who, "{name}: roster {roster:?}");
            let mut other = records.clone();
            shuffle(r, &mut other);
            let got = ask(u, &other, &roster);
            assert_eq!(got, who, "{name}: records {other:?}");
            assert!(got.windows(2).all(|w| w[0].id < w[1].id), "{name}: sorted by id");
        }
        shuffle(r, &mut seen);
        shuffle(r, &mut records);
    }
    assert!(asked > 500, "the cases ask about devices ({asked})");
    println!("{name}: {VAULTS} vaults in {orders} other orders each way, {asked} devices asked about: the same decisions");
}

#[test]
fn the_reference_does_not_depend_on_order() {
    order_does_not_matter(&RustRef, "Rust");
}

#[test]
fn blood_does_not_depend_on_order() {
    let Some(blood) = Seam::blood_or_skip() else { return };
    order_does_not_matter(&blood, "Blood");
    assert_eq!(blood.traps(), 0);
}

/// Two records whose ids name one device ("vulti-device-2",
/// "vulti-device-02") are one device, the newest, in either order.
#[test]
fn two_records_of_one_device_are_one() {
    let a = gen::entry("vulti-device-2", "A", 9, "");
    let b = gen::entry("vulti-device-02", "B", 4, "{\"w\":3}");
    let check = |u: &dyn Behind| {
        let names = |e: &[_]| -> Vec<String> {
            let c = read_contents(&u.of_entries(&write_entries(e), &write_deleted(&[]), 10).unwrap()).unwrap();
            c.behind.into_iter().map(|d| d.name).collect()
        };
        assert_eq!(names(&[a.clone(), b.clone()]), ["A"]);
        assert_eq!(names(&[b.clone(), a.clone()]), ["A"]);
    };
    check(&RustRef);
    if let Some(blood) = Seam::blood_or_skip() {
        check(&blood);
    }
}
