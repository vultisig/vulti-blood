//! The layouts of seam/behind.h.

use crate::reference::behind::{DeviceBehind, Seen};
use crate::reference::lib_rs::{Contents, DeviceSeen, Entry};
use vb_kit::{Frame, Reader};

/// A list that is the whole of `src`.
fn whole<T>(src: &[u8], mut item: impl FnMut(&mut Reader) -> Option<T>) -> Option<Vec<T>> {
    let mut r = Reader::new(src);
    let v = list(&mut r, &mut item)?;
    r.finished().then_some(v)
}

fn list<T>(r: &mut Reader, item: &mut impl FnMut(&mut Reader) -> Option<T>) -> Option<Vec<T>> {
    let n = r.count()?;
    let mut v = Vec::new();
    for _ in 0..n {
        v.push(item(r)?);
    }
    Some(v)
}

fn behind(r: &mut Reader) -> Option<DeviceBehind> {
    Some(DeviceBehind {
        id: r.u8()?,
        name: r.str()?.to_owned(),
        last_seen: r.u64()?,
        missing: r.u32()?,
        oldest_missing: r.u64()?,
        unknown: flag(r)?,
    })
}

/// 0 or 1.
fn flag(r: &mut Reader) -> Option<bool> {
    match r.u8()? {
        0 => Some(false),
        1 => Some(true),
        _ => None,
    }
}

fn seen(r: &mut Reader) -> Option<DeviceSeen> {
    Some(DeviceSeen {
        id: r.u8()?,
        name: r.str()?.to_owned(),
        synced_at: r.u64()?,
        watermark: r.u64()?,
    })
}

pub fn read_behind(src: &[u8]) -> Option<Vec<DeviceBehind>> {
    whole(src, behind)
}

pub fn read_seen(src: &[u8]) -> Option<Vec<DeviceSeen>> {
    whole(src, seen)
}

pub fn read_read(src: &[u8]) -> Option<Vec<Seen>> {
    whole(src, |r| Some(Seen { device: seen(r)?, unknown: flag(r)? }))
}

pub fn read_deleted(src: &[u8]) -> Option<Vec<(String, u64)>> {
    whole(src, |r| Some((r.str()?.to_owned(), r.u64()?)))
}

pub fn read_times(src: &[u8]) -> Option<Vec<u64>> {
    whole(src, |r| r.u64())
}

pub fn read_entries(src: &[u8]) -> Option<Vec<Entry>> {
    whole(src, |r| {
        Some(Entry {
            id: r.str()?.to_owned(),
            username: r.str()?.to_owned(),
            updated_at: r.u64()?,
            notes: r.str()?.to_owned(),
        })
    })
}

pub fn read_contents(src: &[u8]) -> Option<Contents> {
    let mut r = Reader::new(src);
    let c = Contents {
        devices: list(&mut r, &mut seen)?,
        watermark: r.u64()?,
        behind: list(&mut r, &mut behind)?,
    };
    r.finished().then_some(c)
}

fn put_behind(f: &mut Frame, v: &[DeviceBehind]) {
    f.count(v.len() as u32);
    for d in v {
        f.u8(d.id).str(&d.name).u64(d.last_seen).u32(d.missing).u64(d.oldest_missing).u8(d.unknown as u8);
    }
}

fn put_seen(f: &mut Frame, v: &[DeviceSeen]) {
    f.count(v.len() as u32);
    for d in v {
        f.u8(d.id).str(&d.name).u64(d.synced_at).u64(d.watermark);
    }
}

pub fn write_behind(v: &[DeviceBehind]) -> Vec<u8> {
    let mut f = Frame::new();
    put_behind(&mut f, v);
    f.into_vec()
}

pub fn write_seen(v: &[DeviceSeen]) -> Vec<u8> {
    let mut f = Frame::new();
    put_seen(&mut f, v);
    f.into_vec()
}

pub fn write_read(v: &[Seen]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    for s in v {
        let d = &s.device;
        f.u8(d.id).str(&d.name).u64(d.synced_at).u64(d.watermark).u8(s.unknown as u8);
    }
    f.into_vec()
}

pub fn write_deleted(v: &[(String, u64)]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    for (id, at) in v {
        f.str(id).u64(*at);
    }
    f.into_vec()
}

pub fn write_times(v: &[u64]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    for &t in v {
        f.u64(t);
    }
    f.into_vec()
}

pub fn write_entries(v: &[Entry]) -> Vec<u8> {
    let mut f = Frame::new();
    f.count(v.len() as u32);
    for e in v {
        f.str(&e.id).str(&e.username).u64(e.updated_at).str(&e.notes);
    }
    f.into_vec()
}

pub fn write_contents(c: &Contents) -> Vec<u8> {
    let mut f = Frame::new();
    put_seen(&mut f, &c.devices);
    f.u64(c.watermark);
    put_behind(&mut f, &c.behind);
    f.into_vec()
}
