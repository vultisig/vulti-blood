//! Speed of every operation of activity.rs and backup.rs, one thread.
//!
//! The Rust side is the core's own two files, compiled into this program as
//! they are (build.rs), with what Blood leaves to its caller standing in for
//! `vault.rs`, `seal3.rs` and `sync.rs`: no seal, no key, no reconcile. So
//! both sides do the same work. Inputs are read once and the operation is
//! repeated. Blood and Rust runs alternate, 31 of each: the median time of
//! each, and the median of the 31 ratios.
//!   bench                         all
//!   bench <text>                  those whose name has it
//!   bench <blood|rust> <text> <times>    one, for a profiler

#![allow(dead_code)]

use std::cell::RefCell;
use std::hint::black_box;
use std::time::{Duration, Instant};
use va_actlog::gen::*;
use va_actlog::*;
use vulti_core::vault::Entry;

mod error {
    pub use vulti_core::error::*;
}
mod blob {
    pub use vulti_core::blob::*;
}
mod seal3 {
    use crate::error::Result;
    pub use vulti_core::seal3::{EC_LEN, EK_LEN, OVERHEAD};
    pub struct HybridPublic(Vec<u8>);
    impl HybridPublic {
        pub fn from_bytes(b: &[u8]) -> Result<Self> {
            Ok(Self(b.to_vec()))
        }
        pub fn to_bytes(&self) -> Vec<u8> {
            self.0.clone()
        }
    }
    pub struct HybridSecret;
    impl HybridSecret {
        pub fn random(_: &mut impl rand_core::CryptoRng) -> Self {
            Self
        }
        pub fn public(&self) -> HybridPublic {
            HybridPublic(vec![0; EC_LEN + EK_LEN])
        }
    }
    /// The plaintext, in room for a seal.
    pub fn seal(_: &HybridPublic, plain: &[u8], _: &[u8], _: &mut impl rand_core::CryptoRng) -> Result<Vec<u8>> {
        let mut out = vec![0; OVERHEAD + plain.len()];
        out[..plain.len()].copy_from_slice(plain);
        Ok(out)
    }
}
mod sync {
    use crate::error::Result;
    use serde::{Deserialize, Serialize};
    pub use vulti_core::sync::Applied;
    #[derive(Clone, Debug, Default, Serialize, Deserialize)]
    #[serde(transparent)]
    pub struct VaultLog(pub vulti_core::sync::VaultLog);
    impl VaultLog {
        pub fn add(&mut self, _: &[u8]) -> bool {
            true
        }
        pub fn merge_from(&mut self, _: &crate::vault::VaultPublic, _: &Self) -> Result<Applied> {
            unreachable!()
        }
    }
}
mod vault {
    use crate::error::{Error, Result};
    use crate::seal3::HybridPublic;
    use rand_core::CryptoRng;
    use serde::{Deserialize, Serialize};
    use std::cell::RefCell;
    pub use vulti_core::vault::Entry;

    /// vault.rs's, and its `wrapped` and `same_keys`.
    #[derive(Clone, Debug, Serialize, Deserialize)]
    pub struct VaultPublic {
        pub entry3: String,
        pub wrapped_m: String,
        pub retire_ec: p384::PublicKey,
        pub retire_pq: String,
    }
    impl VaultPublic {
        pub fn entry(&self) -> Result<HybridPublic> {
            HybridPublic::from_bytes(&[7; 1233])
        }
        pub fn wrapped(&self) -> Result<Vec<u8>> {
            hex::decode(&self.wrapped_m).map_err(|_| Error::Malformed)
        }
        pub fn same_keys(&self, other: &VaultPublic) -> bool {
            self.entry3 == other.entry3 && self.retire_ec == other.retire_ec && self.retire_pq == other.retire_pq
        }
    }

    thread_local! {
        /// What each reconcile of a decoy's log gives, made before the clock starts.
        pub static RECONCILED: RefCell<Vec<Vec<Entry>>> = const { RefCell::new(vec![]) };
    }
    pub struct Reconciled {
        pub entries: Vec<Entry>,
    }
    pub struct UnlockedVault;
    impl UnlockedVault {
        pub fn open_decoy(&self, _: &VaultPublic) -> Result<Self> {
            Ok(Self)
        }
        pub fn derived_key(&self, _: &[u8]) -> [u8; 32] {
            [7; 32]
        }
        pub fn reconcile(&self, _: &VaultPublic, _: &mut crate::sync::VaultLog, _: u64, _: &mut impl CryptoRng) -> Result<Reconciled> {
            Ok(Reconciled { entries: RECONCILED.with(|r| r.borrow_mut().pop()).unwrap_or_default() })
        }
        pub fn seal_entry(&self, _: &VaultPublic, _: &Entry, _: &mut impl CryptoRng) -> Result<Vec<u8>> {
            Ok(vec![])
        }
        pub fn open_sealed(&self, sealed: &[u8], _: &[u8]) -> Result<Vec<u8>> {
            Ok(sealed[..256].to_vec())
        }
        pub fn owns(&self, _: &VaultPublic) -> bool {
            true
        }
        pub fn seal_authored(&self, _: &VaultPublic, body: String, _: &[u8], _: &mut impl CryptoRng) -> Result<Vec<u8>> {
            Ok(body.into_bytes())
        }
        pub fn open_authored(&self, sealed: &[u8], _: &[u8]) -> Result<String> {
            String::from_utf8(sealed.to_vec()).map_err(|_| Error::Decrypt)
        }
    }
}
include!(concat!(env!("OUT_DIR"), "/twins.rs"));

use activity::{ActivityBox, Event};
use vault::{UnlockedVault, VaultPublic};

type Rust = Box<dyn Fn(u64) -> (Duration, i64)>;
struct Line {
    what: &'static str,
    op: i64,
    times: u64,
    n: (u64, u64),
    args: [Vec<u8>; 4],
    rust: Rust,
}

/// Times `f` on what `ready` makes before the clock starts.
fn over<T>(times: u64, mut ready: impl FnMut() -> T, mut f: impl FnMut(T) -> usize) -> (Duration, i64) {
    let all: Vec<T> = (0..times).map(|_| ready()).collect();
    let t = Instant::now();
    let n: usize = all.into_iter().map(|x| black_box(f(black_box(x)))).sum();
    (t.elapsed(), n as i64)
}

fn plain(f: impl Fn() -> usize + 'static) -> Rust {
    Box::new(move |times| over(times, || (), |()| f()))
}

fn read(rows: &[u8]) -> Vec<Event> {
    let rows: Vec<(String, u64, u8, String, String, String, u32, u8)> = serde_json::from_slice(rows).unwrap();
    rows.into_iter()
        .map(|r| Event { id: r.0, at: r.1, device: r.2, kind: r.3, site: r.4, name: r.5, count: r.6, in_decoy: r.7 != 0 })
        .collect()
}

#[inline(never)]
fn device_of(id: &str) -> usize {
    black_box(activity::record_device(id).unwrap() as usize)
}
#[inline(never)]
fn len_of(p: &[u8]) -> usize {
    black_box(backup::header_len(p).unwrap())
}
#[inline(never)]
fn split_of(p: &[u8]) -> usize {
    black_box(backup::split(p).unwrap().0.len())
}
/// The same loop as seam.blood's `len_many` and `split_many`: at a nanosecond
/// a call, the loop around it is part of what is measured.
#[inline(never)]
fn many(f: impl Fn(&[u8]) -> usize, p: &[u8], times: u64) -> usize {
    let mut out = 0;
    for _ in 0..times {
        out += f(p);
    }
    out
}
fn bare(f: impl Fn(&[u8]) -> usize + Copy + 'static, p: Vec<u8>) -> Rust {
    Box::new(move |times| {
        let t = Instant::now();
        let n = many(f, black_box(&p), times);
        (t.elapsed(), n as i64)
    })
}

/// An event as devices make them.
fn usual(r: &mut Rng, at: u64) -> vulti_core::activity::Event {
    let mut e = event(r, 1 << 40);
    e.kind = (*r.pick(&["get", "fill", "unlock", "add", "edit", "get_none"])).into();
    e.site = (*r.pick(&["bank.com", "www.shop.example.co.uk", "login.example.org", "x.github.io"])).into();
    e.name = (*r.pick(&["", "", "Ann's phone", "MacBook"])).into();
    (e.at, e.device, e.count) = (NOW - at, 1 + r.below(3) as u8, 0);
    e
}

fn lines(set: u64) -> Vec<Line> {
    let mut rng = Rng::for_case(1, 1 + set);
    let r = &mut rng;
    let mut all: Vec<Line> = vec![];
    let none = || -> Vec<u8> { vec![] };
    let of = |n: u64, r: &mut Rng| -> Vec<u8> { rows(&(0..n).map(|i| usual(r, i * 60)).collect::<Vec<_>>()) };
    macro_rules! line {
        ($what:expr, $op:expr, $times:expr, $n:expr, [$a:expr, $b:expr, $c:expr, $d:expr], $rust:expr) => {
            all.push(Line { what: $what, op: $op, times: $times, n: $n, args: [$a, $b, $c, $d], rust: $rust })
        };
    }

    line!("`Event::new`", 1, 5000, (NOW, 0), [b"get".to_vec(), b"www.bank.com".to_vec(), "Ann's phone".into(), vec![9; 8]],
        plain(|| Event::new(black_box("get"), black_box("www.bank.com"), black_box("Ann's phone"), 0, NOW, &mut vulti_core::rng::OsRng).id.len()));
    let list = of(18, r);
    let mine = read(&list);
    line!("`Event::line`, 18 events", 2, 500, (0, 0), [list, none(), none(), none()], plain(move || mine.iter().map(|e| black_box(e.line()).len()).sum()));
    for (what, n, times) in [("`newest`, 35 events", 35, 300), ("`newest`, 300 events", 300, 40), ("`newest`, 2,000 events", 2000, 6)] {
        let list = of(n, r);
        let mine = read(&list);
        line!(what, 3, times, (0, 0), [list, none(), none(), none()],
            Box::new(move |times| over(times, || mine.clone(), |l| black_box(activity::newest(l)).len())));
    }
    for (what, n, times) in [("`record_entry`, 35 events", 35, 100), ("`record_entry`, 300 events", 300, 20)] {
        let list = of(n, r);
        let mine = read(&list);
        line!(what, 4, times, (1, NOW), [list, none(), none(), none()], plain(move || black_box(activity::record_entry(1, &mine, NOW)).notes.len()));
    }
    let records: Vec<Entry> = (1..4)
        .map(|d| vulti_core::activity::record_entry(d, &(0..60).map(|i| usual(r, i * 60 + d as u64)).collect::<Vec<_>>(), NOW - d as u64))
        .collect();
    let e = records[0].clone();
    line!("`read_record`", 5, 300, (0, 0), [json(&e), none(), none(), none()], plain(move || black_box(activity::read_record(&e)).unwrap().1.len()));
    line!("`record_device`", 6, 100_000, (0, 0), [b"vulti-activity-2".to_vec(), none(), none(), none()],
        plain(|| device_of(black_box("vulti-activity-2"))));
    let l = records.clone();
    line!("`events_of`, 3 records", 7, 100, (0, 0), [entries(&records), none(), none(), none()], plain(move || black_box(activity::events_of(&l)).len()));
    let vault_entries: Vec<Entry> = records.iter().cloned().chain((0..200).map(|_| login(r))).collect();
    let l = vault_entries.clone();
    line!("`logins_of`, 203 entries", 10, 100, (0, 0), [entries(&vault_entries), none(), none(), none()], plain(move || black_box(activity::logins_of(&l)).len()));

    let v = Vault::new(r);
    let public: VaultPublic = serde_json::from_value(serde_json::to_value(&v.public).unwrap()).unwrap();
    let vault_json = serde_json::to_vec(&public).unwrap();
    let more = of(2, r);
    let (l, m, p) = (records.clone(), read(&more), public.clone());
    line!("`add_to`, 3 records, 2 events", 8, 60, (1, NOW + 5), [entries(&records), more, none(), none()],
        Box::new(move |times| over(times, || m.clone(), |m| {
            let mut log = sync::VaultLog::default();
            black_box(activity::add_to(&UnlockedVault, &p, &mut log, &l, 1, m, NOW + 5, &mut vulti_core::rng::OsRng).unwrap()).unwrap().notes.len()
        })));
    let wanted: Vec<Entry> = vault_entries[3..23].to_vec();
    let decoys: Vec<Entry> = (1..3).map(|d| vulti_core::activity::record_entry(d, &(0..20).map(|i| usual(r, i * 60 + d as u64)).collect::<Vec<_>>(), NOW - 99)).collect();
    let (l, w, p, ds) = (records.clone(), wanted.clone(), public.clone(), decoys.clone());
    line!("`keep_decoy_with`, 3 and 2 records", 9, 20, (1, NOW + 5), [vec![7; 32], entries(&records), entries(&decoys), entries(&wanted)],
        Box::new(move |times| {
            let mut n = 0;
            let mut sum = Duration::ZERO;
            for _ in 0..times {
                vault::RECONCILED.with(|r| *r.borrow_mut() = vec![ds.clone()]);
                let (mut a, mut b) = (sync::VaultLog::default(), sync::VaultLog::default());
                let t = Instant::now();
                black_box(activity::keep_decoy_with(&UnlockedVault, &p, &mut a, &l, &p, &mut b, 1, &w, NOW + 5, &mut vulti_core::rng::OsRng).unwrap());
                sum += t.elapsed();
                n += 3;
            }
            (sum, n)
        }));

    let mut b = b"VAB3".to_vec();
    b.extend(r.bytes(activity::BOX_SIZE - 4));
    let x = b.clone();
    line!("`ActivityBox::from_bytes`, `to_bytes`", 11, 40, (0, 0), [b.clone(), none(), none(), none()],
        plain(move || black_box(ActivityBox::from_bytes(&x).unwrap().to_bytes()).len()));
    line!("`ActivityBox::new` without its seals", 12, 40, (0, 0), [r.bytes(2064), r.bytes(360_960), r.bytes(1233), none()],
        plain(|| black_box(ActivityBox::new(&mut Fast).to_bytes()).len()));
    let e = usual(r, 0);
    let held: Vec<_> = (0..3).map(|i| ("www.bank.com".to_string(), format!("ann{i}"), "correct horse".to_string())).collect();
    let row = rows(std::slice::from_ref(&vulti_core::activity::Event { kind: "get".into(), ..e.clone() }));
    let (e, h, p) = (read(&row).remove(0), held.clone(), public.clone());
    let x = RefCell::new(ActivityBox::from_bytes(&b).unwrap());
    line!("`ActivityBox::record`, 3 logins", 13, 300, (0, 0), [b.clone(), row, logins(&held), r.bytes(2820)],
        plain(move || {
            x.borrow_mut().record(&p, &e, &h, &mut Fast).unwrap();
            512
        }));
    let (h, p) = (vec![("bank.com".to_string(), "ann".to_string(), "pw".to_string()); 10], public.clone());
    let x = RefCell::new(ActivityBox::from_bytes(&b).unwrap());
    let given = logins(&h);
    // The key the stand-in for the decoy vault gives.
    line!("`ActivityBox::set_decoy`, 10 logins", 15, 100, (0, 0), [b.clone(), vec![7; 32], vec![7; 1233], given],
        plain(move || !x.borrow_mut().set_decoy(&UnlockedVault, &p, &h).unwrap() as usize));
    let mut cell = vec![0; 256];
    let row = rows(&[usual(r, 0)]);
    let row = &row[1..row.len() - 1];
    cell[..4].copy_from_slice(&(row.len() as u32).to_be_bytes());
    cell[4..4 + row.len()].copy_from_slice(row);
    let mut x = b.clone();
    let half = seal3::OVERHEAD + 256;
    for i in 0..activity::BOX_CELLS {
        let at = activity::BOX_SIZE - (activity::BOX_CELLS - i) * 2 * half;
        x[at..at + 256].copy_from_slice(&cell);
    }
    let x = ActivityBox::from_bytes(&x).unwrap();
    line!("`ActivityBox::open` without its seals", 16, 20, (1, 0), [cell, none(), none(), none()],
        plain(move || black_box(x.open(&UnlockedVault, 1)).iter().map(|e| e.id.len()).sum()));

    let mut log = sync::VaultLog::default();
    for _ in 0..200 {
        log.0.add(&r.bytes(1500));
    }
    let list: Vec<backup::BackupBlob> = (0..20).map(|i| backup::BackupBlob { id: hex::encode(r.bytes(32)), size: 1000 + i }).collect();
    let blobs = serde_json::to_vec(&list).unwrap();
    let sec1 = {
        use p384::elliptic_curve::sec1::ToSec1Point;
        v.group.to_sec1_point(true).as_bytes().to_vec()
    };
    let head = UnlockedVault.backup_header(&public, &v.group, &log, &list, true, NOW, &mut Fast).unwrap();
    let h = head.clone();
    line!("`header_len`", 20, 100_000, (0, 0), [head[..16].to_vec(), none(), none(), none()], bare(len_of, h[..16].to_vec()));
    let h = head.clone();
    line!("`split`", 27, 100_000, (0, 0), [head.clone(), none(), none(), none()], bare(split_of, h));
    let h = head.clone();
    line!("`backup_public`", 23, 2_000, (0, 0), [head.clone(), none(), none(), none()], plain(move || black_box(backup::backup_public(&h).unwrap()).wrapped_m.len()));
    let (p, g, l, bl) = (public.clone(), v.group, log.clone(), list.clone());
    line!("`backup_header` without its seal, 200 records", 24, 10, (NOW, 1), [vault_json.clone(), sec1, serde_json::to_vec(&log).unwrap(), blobs.clone()],
        plain(move || black_box(UnlockedVault.backup_header(&p, &g, &l, &bl, true, NOW, &mut Fast).unwrap()).len()));
    let (h, p) = (head.clone(), public.clone());
    let public_len = u32::from_be_bytes(head[16..20].try_into().unwrap()) as usize;
    line!("`open_backup` without its seal, 200 records", 26, 10, (0, 0), [head, vault_json, none(), none()],
        plain(move || black_box(UnlockedVault.open_backup(&p, &h).unwrap()).blobs.len() + 27 + public_len));
    let big = r.bytes(4 << 20);
    let list = vec![backup::BackupBlob { id: vulti_core::blob::blob_id(&big), size: big.len() as u64 }];
    let blobs = serde_json::to_vec(&list).unwrap();
    let opened = backup::Backup { created_at: 0, log: Default::default(), with_files: true, blobs: list };
    let x = big.clone();
    line!("`read_blobs`, one of 4 MiB", 28, 2, (0, 0), [blobs, big, none(), none()], plain(move || black_box(backup::read_blobs(&opened, &x).unwrap()).len()));
    all
}

/// Random bytes that take no time to speak of.
struct Fast;
impl rand_core::TryRng for Fast {
    type Error = core::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> {
        Ok(7)
    }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        Ok(7)
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Self::Error> {
        dst.fill(7);
        Ok(())
    }
}
impl rand_core::TryCryptoRng for Fast {}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    // Eight sets of inputs, one round each in turn.
    let sets: Vec<Vec<Line>> = (0..8).map(lines).collect();
    let all = &sets[0];
    let blood = |l: &Line, times: u64| blood::again(l.op, times, l.n, [&l.args[0], &l.args[1], &l.args[2], &l.args[3]]);
    if let [side, what, times] = &args[..] {
        let l = all.iter().find(|l| l.what.contains(what.as_str())).unwrap();
        let times = times.parse().unwrap();
        return println!("{}", if side == "blood" { blood(l, times) } else { (l.rust)(times).1 });
    }
    println!("| Operation | Rust µs | Blood µs | Blood / Rust |\n|---|---|---|---|");
    for (at, l) in all.iter().enumerate().filter(|(_, l)| args.first().is_none_or(|a| l.what.contains(a.as_str()))) {
        for l in sets.iter().map(|s| &s[at]) {
            let (b, r) = (blood(l, 3), (l.rust)(3).1);
            if b != r {
                println!("{}: NOT THE SAME WORK: {b} and {r}", l.what);
            }
        }
        let mut t = [vec![], vec![]];
        for round in 0..31 {
            let l = &sets[round % sets.len()][at];
            let s = Instant::now();
            black_box(blood(l, l.times));
            t[0].push(s.elapsed().as_secs_f64() * 1e6 / l.times as f64);
            t[1].push((l.rust)(l.times).0.as_secs_f64() * 1e6 / l.times as f64);
        }
        let mid = |mut t: Vec<f64>| {
            t.sort_by(f64::total_cmp);
            t[15]
        };
        let ratio = mid(t[0].iter().zip(&t[1]).map(|(b, r)| b / r).collect());
        let [b, r] = t.map(mid);
        println!("| {} | {r:.3} | {b:.3} | {ratio:.2} |", l.what);
    }
}
