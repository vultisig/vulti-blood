//! `reconcile` and `resolve` on both sides, from the same log, `now` and
//! random bytes, all they give compared: the log, the result or the error, how
//! many random bytes they took.
//!
//! TIES. Where a log holds two authenticated versions of an entry with one
//! date, Rust's `cached_version` takes the one its `HashMap` gives last, so
//! what it writes next for that entry (its `stamps`) differs from session to
//! session. Then, and only then, the Rust is asked again with new sessions
//! until it gives what Blood gave: Blood's answer must be one that the real
//! Rust can give. An answer it does not give in `TRIES` is a mismatch.

use crate::run::Tally;
use crate::{blood, json, log_json, pieces, up, with_log, Answer, Call, Rng, Vault};
use std::cell::RefCell;
use std::collections::BTreeSet;
use vulti_core::sync::{Merge, Reconciled, Resolution, VaultLog};
use vulti_core::vault::{Entry, UnlockedVault, VaultPublic};

const TRIES: u64 = 400;

#[derive(Clone)]
pub enum Op {
    Reconcile,
    Copies,
    /// `reconcile_merging` of this entry by [`joined_notes`], or by the
    /// caller's merge inside [`merging`].
    Merging(String),
    Resolve(String, Resolution),
}

/// A merge for [`Op::Merging`]: every note there is, each line once, sorted.
pub fn joined_notes(newest: &Entry, others: &[Entry]) -> Option<Entry> {
    let all: BTreeSet<&str> = [newest].into_iter().chain(others).flat_map(|e| e.notes.lines()).collect();
    let notes = all.into_iter().collect::<Vec<_>>().join("\n");
    (notes != newest.notes).then(|| Entry { notes, ..newest.clone() })
}

/// How the harness's merges are made: the caller's own, for the core's tests.
type Merger = Box<dyn Fn(&Entry, &[Entry]) -> Option<Entry>>;

thread_local! {
    static MERGER: RefCell<Option<Merger>> = const { RefCell::new(None) };
}

fn merged(newest: &Entry, others: &[Entry]) -> Option<Entry> {
    MERGER.with(|m| match &*m.borrow() {
        Some(f) => f(newest, others),
        None => joined_notes(newest, others),
    })
}

/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vy_host_merge(newest: *const u8, nl: usize, others: *const u8, ol: usize, out: *mut u8, room: usize) -> i64 {
    let read = |b: &[u8]| serde_json::from_slice::<Entry>(b).expect("an entry Blood wrote");
    let newest = read(up::slice(newest, nl));
    let mut rest = up::slice(others, ol);
    let mut all = Vec::new();
    while !rest.is_empty() {
        let n = u32::from_be_bytes(rest[..4].try_into().unwrap()) as usize;
        all.push(read(&rest[4..4 + n]));
        rest = &rest[4 + n..];
    }
    match merged(&newest, &all) {
        Some(e) => {
            let b = json(&e);
            assert!(b.len() <= room);
            std::ptr::copy_nonoverlapping(b.as_ptr(), out, b.len());
            b.len() as i64
        }
        None => -1,
    }
}

/// Runs `f` with both sides' merges made by `merger`. It is only called in there.
pub fn merging<T>(merger: &dyn Fn(&Entry, &[Entry]) -> Option<Entry>, f: impl FnOnce() -> T) -> T {
    // The borrow ends before this returns: it is taken out again below.
    let long: &'static dyn Fn(&Entry, &[Entry]) -> Option<Entry> = unsafe { std::mem::transmute(merger) };
    MERGER.with(|m| *m.borrow_mut() = Some(Box::new(move |a, b| long(a, b))));
    let out = f();
    MERGER.with(|m| *m.borrow_mut() = None);
    out
}

/// What seam.blood's `put_reconciled` writes.
pub fn reconciled(r: &Reconciled) -> Vec<u8> {
    let mut out = Vec::new();
    let n = |out: &mut Vec<u8>, x: u64| out.extend(x.to_be_bytes());
    n(&mut out, r.entries.len() as u64);
    out.extend(pieces(r.entries.iter().map(json)));
    n(&mut out, r.deleted.len() as u64);
    for (id, at) in &r.deleted {
        out.extend(pieces([id]));
        n(&mut out, *at);
    }
    n(&mut out, r.pending.len() as u64);
    for p in &r.pending {
        out.extend(pieces([&p.record, &p.host, &p.username, &p.password, &p.notes, &p.note_line]));
        out.extend(pieces([json(&Entry {
            edit_of: p.edit_of.clone(),
            second_factor: p.second_factor.clone(),
            item: p.item.clone(),
            changes: p.changes.names(),
            ..Entry::default()
        })]));
        out.extend([p.keeps_password, p.retire, p.agent_change].map(|b| b as u8));
        n(&mut out, p.saved_at);
        n(&mut out, p.matches.len() as u64);
        out.extend(pieces(&p.matches));
    }
    n(&mut out, r.accepted as u64);
    n(&mut out, r.dropped as u64);
    n(&mut out, r.blobs.len() as u64);
    out.extend(pieces(&r.blobs));
    n(&mut out, r.gone_blobs.len() as u64);
    out.extend(pieces(&r.gone_blobs));
    out
}

pub type Given = vulti_core::Result<Option<Reconciled>>;

pub fn rust(u: &UnlockedVault, v: &VaultPublic, log: &mut VaultLog, op: &Op, now: u64, rng: &mut Rng) -> Given {
    match op {
        Op::Reconcile => u.reconcile(v, log, now, rng).map(Some),
        Op::Copies => u.reconcile_copies(v, log, now, rng).map(Some),
        Op::Merging(id) => u.reconcile_merging(v, log, now, rng, Some(&Merge { id, merge: &merged })).map(Some),
        Op::Resolve(record, how) => u.resolve(v, log, record, how.clone(), now, rng).map(|()| None),
    }
}

pub fn blood(secret: &[u8], vault: &[u8], log: &[u8], mended: bool, op: &Op, now: u64, rng: &mut Rng) -> Answer {
    let (n, a, b) = match op {
        Op::Reconcile => (30, "", ""),
        Op::Copies => (31, "", ""),
        Op::Merging(id) => (32, id.as_str(), ""),
        Op::Resolve(r, Resolution::Reject) => (33, r.as_str(), ""),
        Op::Resolve(r, Resolution::AddAsNew) => (34, r.as_str(), ""),
        Op::Resolve(r, Resolution::Update { entry_id }) => (35, r.as_str(), entry_id.as_str()),
    };
    let c = Call { op: n, n: now, mended, s: secret, v: vault, log, a: a.as_bytes(), b: b.as_bytes(), ..Default::default() };
    up::with(rng, || blood::call(c))
}

pub fn answer(log: &VaultLog, given: &Given) -> Answer {
    let body = match given {
        Ok(Some(r)) => Ok(reconciled(r)),
        Ok(None) => Ok(vec![]),
        Err(e) => return Answer { code: crate::code(e), ..with_log(log, true, Ok(vec![])) },
    };
    with_log(log, true, body)
}

/// Whether two authenticated versions of an entry in `log` have one date.
pub fn has_tie(u: &UnlockedVault, log: &VaultLog) -> bool {
    let v: serde_json::Value = serde_json::to_value(log).unwrap();
    let mut seen = BTreeSet::new();
    let blobs = v["records"].as_object().unwrap().values();
    blobs
        .filter_map(|b| hex::decode(b.as_str().unwrap()).ok())
        .filter_map(|b| u.open_record(&b).ok())
        .filter(|(_, authenticated)| *authenticated)
        .any(|(e, _)| !seen.insert((e.id, e.updated_at)))
}

/// A session as both sides know it.
pub struct Side<'a> {
    pub session: &'a UnlockedVault,
    pub public: &'a VaultPublic,
    /// Its `m` and `k`.
    pub secret: Vec<u8>,
}

impl Vault {
    pub fn side(&self) -> Side<'_> {
        Side { session: &self.session, public: &self.public, secret: self.secret() }
    }
}

/// Both sides, from `log` as it is and `rng` as it is; both go on from where
/// Rust left them. `again` makes a new session of the same vault.
pub fn both(
    t: &mut Tally, what: &str, v: &Side, again: &dyn Fn() -> UnlockedVault, log: &mut VaultLog, mended: bool, op: &Op, now: u64, rng: &mut Rng,
) -> Given {
    let (before, start) = (log.clone(), rng.clone());
    let (vault, lj) = (serde_json::to_vec(v.public).unwrap(), log_json(log));
    let mut rb = rng.clone();
    let b = blood(&v.secret, &vault, &lj, mended, op, now, &mut rb);
    let mut given = rust(v.session, v.public, log, op, now, rng);
    let mut a = answer(log, &given);
    let same = |a: &Answer, b: &Answer, x: &Rng, y: &Rng| a == b && x.clone().next() == y.clone().next();
    if !same(&a, &b, rng, &rb) && has_tie(v.session, &before) {
        for _ in 0..crate::run::env("VY_TRIES", TRIES) {
            let (mut l, mut r) = (before.clone(), start.clone());
            let g = rust(&again(), v.public, &mut l, op, now, &mut r);
            let x = answer(&l, &g);
            if same(&x, &b, &r, &rb) {
                (*log, *rng, given, a) = (l, r, g, x);
                t.count("ties_that_mattered");
                break;
            }
        }
    }
    t.same(what, &b, &a);
    t.must("the same random bytes taken", rb.next() == rng.clone().next());
    t.count(&format!("{what}_{}", if a.code < 0 { format!("e{}", -a.code) } else { "ok".into() }));
    given
}
