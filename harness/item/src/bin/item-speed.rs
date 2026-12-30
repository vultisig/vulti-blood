//! Every public operation of `item` beside vulti-core's, on inputs read once:
//! see vb_kit::speed. An item and what holds a secret are wiped on both sides.
use std::hint::black_box;
use vb_item::gen;
use vb_kit::speed::{blood, lib, many, row};
use vulti_core::item::{self, Item};
use zeroize::Zeroizing;

type Op = unsafe extern "C" fn(i64, u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> u64;

fn main() {
    let l = lib("item");
    let f: Op = unsafe { l.sym("vbb_item").unwrap() };
    let call = |op, json: &[u8], arg: &str, n| blood(|ns, len| unsafe { f(op, n, json.as_ptr(), json.len(), arg.as_ptr(), arg.len(), ns, len) });

    let card = [("issuer", "ANZ"), ("cardholder", "A Smith"), ("number", "4000 0000 0000 0002"), ("expiry", "08/29"), ("cvv", "000"), ("pin", "0000")];
    let id = [("document", "Passport"), ("name", "Zoë Müller"), ("number", "X1234567"), ("issuer", "AUS, Canberra"), ("expires", "2031-01-02"), ("photos", "a1b2c3,d4e5f6")];
    let wifi = [("ssid", "Home;5G"), ("password", "correct:horse,battery")];
    let ssh = [("public_key", "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ me@laptop")];
    let note = [("type", "API key"), ("secret", "sk-0123456789")];
    let items = [
        ("a card", gen::plain("card", "", &card).into_bytes()),
        ("an ID", gen::plain("identity", "", &id).into_bytes()),
        ("Wi-Fi", gen::plain("wifi", "Home", &wifi).into_bytes()),
        ("an SSH key", gen::plain("ssh", "", &ssh).into_bytes()),
        ("a secret key", gen::plain("secret", "Exchange", &note).into_bytes()),
        ("a large ID", gen::big_item()),
    ];
    for (what, json) in &items {
        let it: Item = serde_json::from_slice(json).unwrap();
        let ids = vec!["0123456789abcdef".to_string(); 2];
        let r = |op: i64, name: &str, rust: &dyn Fn(&Item) -> u64| {
            row(&format!("{name}, {what}"), &|n| call(op, json, "issuer", n), &|n| many(n, || rust(black_box(&it))));
        };
        let text = std::str::from_utf8(json).unwrap();
        row(&format!("read, {what}"), &|n| call(1, json, "", n), &|n| many(n, || serde_json::from_str::<Item>(black_box(text)).unwrap().kind.len() as u64));
        r(3, "written", &|i| Zeroizing::new(serde_json::to_string(i).unwrap()).len() as u64);
        row(&format!("read, with_photos, {what}"), &|n| call(2, json, &ids[0], n), &|n| {
            many(n, || serde_json::from_str::<Item>(black_box(text)).unwrap().with_photos(&ids).field(item::PHOTOS).len() as u64)
        });
        r(4, "field", &|i| i.field(black_box("issuer")).len() as u64);
        r(5, "photos", &|i| i.photos().len() as u64);
        r(6, "id_name", &|i| i.id_name().len() as u64);
        r(7, "photo_label", &|i| i.photo_label().len() as u64);
        r(8, "display_title", &|i| i.display_title().len() as u64);
        r(9, "auto_title", &|i| i.auto_title().len() as u64);
        r(10, "search_text", &|i| i.search_text().len() as u64);
        if *what == "Wi-Fi" || *what == "a card" {
            r(11, "wifi_qr", &|i| i.wifi_qr().map_or(0, |s| Zeroizing::new(s).len() as u64));
        }
    }
    let long = format!("WIFI:T:WPA;S:{};P:{};;", "Home\\;5G ".repeat(8), "a\\:b\\\\c ".repeat(8));
    for (what, qr) in [("a code", "WIFI:T:WPA;S:Home;P:correct horse battery;;"), ("a long one, escaped", &long), ("no code", "https://example.com/")] {
        row(&format!("from_wifi_qr, {what}"), &|n| call(20, qr.as_bytes(), "", n), &|n| many(n, || Item::from_wifi_qr(black_box(qr)).map_or(0, |i| i.title.len() as u64)));
    }
    for number in ["4000 0000 0000 0002", "3095-0000-0000-00", "9999"] {
        row(&format!("card_network, {number}"), &|n| call(21, number.as_bytes(), "", n), &|n| many(n, || item::card_network(black_box(number)).map_or(0, |s| s.len() as u64)));
    }
    for kind in ["card", "ssh", "passport"] {
        row(&format!("kind, {kind}"), &|n| call(22, kind.as_bytes(), "", n), &|n| many(n, || item::kind(black_box(kind)).map_or(0, |k| k.fields.len() as u64)));
    }
}
