//! The Rust reference: vulti-core's item.rs at the pin, its results laid
//! out as seam/item.h says.

use crate::ItemOps;
use vb_kit::{Frame, Reader};
use vulti_core::item::{self, Item, Kind};

pub struct RustRef;

fn text(b: &[u8]) -> Option<&str> {
    std::str::from_utf8(b).ok()
}

/// As vault.rs reads an entry: `from_str`, so all of it must be UTF-8.
fn read(b: &[u8]) -> Option<Item> {
    serde_json::from_str(text(b)?).ok()
}

fn json(i: &Item) -> Option<Vec<u8>> {
    serde_json::to_vec(i).ok()
}

fn list<S: AsRef<str>>(f: &mut Frame, l: &[S]) {
    f.count(l.len() as u32);
    for s in l {
        f.str(s.as_ref());
    }
}

fn framed(s: &str) -> Option<Vec<u8>> {
    let mut f = Frame::new();
    f.str(s);
    Some(f.into_vec())
}

fn push_kind(f: &mut Frame, k: &Kind) {
    f.str(k.kind).str(k.name).str(k.plural).str(k.group).u8(k.titled as u8);
    list(f, k.types);
    f.count(k.fields.len() as u32);
    for x in k.fields {
        f.str(x.key).str(x.label).str(x.hint);
        f.u8(x.secret as u8).u8(x.multiline as u8).u8(x.date as u8);
        list(f, x.choices);
    }
}

fn read_list(b: &[u8]) -> Option<Vec<String>> {
    let mut r = Reader::new(b);
    let n = r.count()?;
    let mut out = Vec::new();
    for _ in 0..n {
        out.push(r.str()?.to_owned());
    }
    r.finished().then_some(out)
}

impl ItemOps for RustRef {
    fn run(&self, op: &str, a: &[&[u8]]) -> Option<Vec<u8>> {
        match op {
            "kinds" => {
                let mut f = Frame::new();
                f.count(item::kinds().len() as u32);
                item::kinds().iter().for_each(|k| push_kind(&mut f, k));
                Some(f.into_vec())
            }
            "constants" => {
                let mut f = Frame::new();
                for s in [item::CARD, item::IDENTITY, item::WIFI, item::NOTE, item::SSH, item::SECRET, item::PHOTOS] {
                    f.str(s);
                }
                list(&mut f, item::SECRET_TYPES);
                list(&mut f, item::CARD_NETWORKS);
                f.count(item::CARD_DIGITS as u32);
                Some(f.into_vec())
            }
            "kind" => {
                let mut f = Frame::new();
                push_kind(&mut f, item::kind(text(a[0])?)?);
                Some(f.into_vec())
            }
            "card_network" => Some(item::card_network(text(a[0])?)?.into()),
            "json" => json(&read(a[0])?),
            "field" => framed(read(a[0])?.field(text(a[1])?)),
            "photos" => {
                let mut f = Frame::new();
                list(&mut f, &read(a[0])?.photos());
                Some(f.into_vec())
            }
            "with_photos" => json(&read(a[0])?.with_photos(&read_list(a[1])?)),
            "id_name" => framed(&read(a[0])?.id_name()),
            "photo_label" => framed(&read(a[0])?.photo_label()),
            "display_title" => framed(&read(a[0])?.display_title()),
            "auto_title" => framed(&read(a[0])?.auto_title()),
            "search_text" => framed(&read(a[0])?.search_text()),
            "wifi_qr" => Some(read(a[0])?.wifi_qr()?.into()),
            "from_wifi_qr" => json(&Item::from_wifi_qr(text(a[0])?)?),
            _ => panic!("no operation {op}"),
        }
    }
}
