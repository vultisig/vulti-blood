//! What an open vault does with its log: `seal_entry`, `reconcile`, `resolve`, `mirror`. Logs of a few entries
//! that meet each other: small sets of ids, sites, names, passwords and dates, as harness-sync has them, so that
//! every rule has its cases; the app's own records, whole and damaged; and now and then very many.
//!
//! After each call the whole log is compared. A list's number is an object's in the library, in the Rust a count:
//! what is compared is whether it is the last one again (test.c).

use crate::common::*;
use crate::log::*;
use crate::sessions::other;
use std::sync::{Arc, Mutex};
use vulti_core::item::Item as CoreItem;
use vulti_core::vault::{Entry as E, PastPassword as Past, SecondFactor as Factor};
use vulti_ffi::*;

const DAY: u64 = 86_400;
/// The clock of these cases: dates are a few seconds around it.
const B: u64 = 100 * DAY;

type Got<T> = std::result::Result<T, VultiError>;

// ------------------------------------------------------------- the answer

/// The Rust's numbers of lists, and the places they have.
static LISTS: Mutex<(Vec<u64>, usize)> = Mutex::new((Vec::new(), 0));
const LIST_PLACES: std::ops::Range<usize> = 100..200;

/// The number the case has for a list: a place, marked when it is a new one.
fn list_place(n: u64) -> u64 {
    let mut l = LISTS.lock().unwrap();
    if l.0.is_empty() { l.0 = vec![0; LIST_PLACES.len()]; }
    if let Some(at) = l.0.iter().position(|x| *x == n) { return object((LIST_PLACES.start + at) as u8); }
    let at = l.1 % LIST_PLACES.len();
    l.1 += 1;
    l.0[at] = n;
    0x0B1E_C70B_1EC7_0C00 | (LIST_PLACES.start + at) as u64
}

fn list_of<T>(f: F, all: &[T], put: impl Fn(F, &T) -> F) -> F { all.iter().fold(f.u32(all.len() as u32), put) }
fn use_of(f: F, u: &RecentUse) -> F { f.s(&u.id).u64(u.used_at) }

fn save_of(f: F, p: &PendingSave) -> F {
    f.s(&p.record).s(&p.host).s(&p.username).s(&p.password).s(&p.notes).some(&p.edit_of, |f, s| f.s(s))
        .some(&p.second_factor, |f, s| f.s(&s.method).s(&s.detail)).bit(p.keeps_password).u64(p.saved_at).texts(&p.matches).bit(p.retire)
        .texts(&p.changes).s(&p.note_line).some(&p.item, F::item).bit(p.agent_change)
}

fn event_of(f: F, e: &ActivityEvent) -> F { f.s(&e.id).u64(e.at).u8(e.device).s(&e.kind).s(&e.site).s(&e.name).u32(e.count).bit(e.in_decoy) }

fn contents(f: F, c: &VaultContents) -> F {
    let mut f = list_of(f.entries(&c.entries), &c.pending, save_of).u32(c.accepted).u32(c.dropped);
    f = f.some(&c.decoy, |f, d| f.b(&d.vault).texts(&d.ids).u64(d.created_at).u64(d.updated_at).bit(d.retired).texts(&d.shown));
    f = list_of(f, &c.devices, |f, d| f.u8(d.id).s(&d.name).u64(d.synced_at).u64(d.watermark)).u64(c.watermark);
    f = put_behind(f, &c.behind);
    f = list_of(list_of(f, &c.recent, use_of), &c.last_used, use_of);
    f = list_of(f, &c.usage, |f, u| f.u8(u.device).s(&u.notes)).some(&c.shared, F::state);
    f = list_of(list_of(f, &c.share_status, |f, s| f.status(s)), &c.activity, event_of);
    f.texts(&c.blobs).texts(&c.gone_blobs).u64(list_place(c.list))
}

// --------------------------------------------------------- the calls, on both

/// A session or a vault, and its place.
#[derive(Clone, Copy)]
pub struct On<'a> { u: (u8, &'a UnlockedVault), v: (u8, &'a Vault) }

fn sealed(on: On, e: &Entry) -> Got<Vec<u8>> {
    fresh();
    let got = on.u.1.seal_entry(on.v.1, e.clone());
    case("unlocked_vault_seal_entry", &[&F::default().entry(e).0], &[object(on.u.0), object(on.v.0)], blob(&got));
    how("seal_entry", &got);
    got
}

fn reconcile(on: On, l: (u8, &VaultLog), now: u64) -> Got<VaultContents> {
    fresh();
    let before = json(l.1);
    let got = on.u.1.reconcile(on.v.1, l.1, now);
    let answer = match &got { Ok(c) => Some(contents(F::default().u8(0), c).0), Err(e) => failed(e) };
    case("unlocked_vault_reconcile", &[], &[object(on.u.0), object(on.v.0), object(l.0), now], answer);
    log_says(l.0, l.1);
    how("reconcile", &got);
    seen(format!("the log is {}", if json(l.1) == before { "as it was" } else { "another" }));
    if let Ok(c) = &got { tally(c, now); }
    got
}

/// What the answers held, to know what was reached.
fn tally(c: &VaultContents, now: u64) {
    saw("entries", c.entries.len() as u64);
    for p in &c.pending {
        let what = if p.retire { "a retire" } else if p.item.is_some() { "an edit of a note" } else if p.agent_change { "an agent's" } else if p.edit_of.is_some() { "an edit" } else { "an add" };
        seen(format!("a save waits: {what}"));
        if p.matches.len() > 1 { seen("a save waits for several"); }
        if p.second_factor.is_some() { seen("a save has a second factor"); }
        if !p.note_line.is_empty() { seen("a save has a note line"); }
    }
    saw("accepted", c.accepted as u64);
    saw("dropped", c.dropped as u64);
    match &c.decoy { Some(d) => { seen(format!("decoy, retired {}", d.retired)); saw("decoy shows more than its ids", (d.shown.len() > d.ids.len()) as u64); }, None => seen("no decoy") }
    for d in &c.devices { seen(if d.synced_at == 0 { "device: unknown time" } else if d.synced_at > now + DAY { "device: far ahead" } else { "device" }); }
    for b in &c.behind { seen(if b.unknown { "behind: unknown" } else if b.missing > 0 { "behind: some" } else { "behind: none" }); }
    if c.last_used.len() > c.recent.len() { seen("more last uses than Recent"); }
    if c.last_used.len() < c.entries.len() { seen("an entry without a last use"); }
    saw("usage", c.usage.len() as u64);
    match &c.shared { Some(s) => { seen("shared"); saw("members", s.members.len() as u64); }, None => seen("not shared") }
    saw("share status", c.share_status.len() as u64);
    saw("activity", c.activity.len() as u64);
    saw("blobs", c.blobs.len() as u64);
    saw("gone blobs", c.gone_blobs.len() as u64);
}

fn resolution(f: F, how: &SaveResolution) -> F {
    match how { SaveResolution::Update { entry_id } => f.u8(0).s(entry_id), SaveResolution::AddAsNew => f.u8(1), SaveResolution::Reject => f.u8(2) }
}

fn resolve(on: On, l: (u8, &VaultLog), record: &str, how_: SaveResolution, now: u64) {
    fresh();
    let got = on.u.1.resolve(on.v.1, l.1, record.into(), how_.clone(), now);
    changes("unlocked_vault_resolve", &[record.as_bytes(), &resolution(F::default(), &how_).0], &[object(on.u.0), object(on.v.0), object(l.0), now],
        match &got { Ok(()) => Some(vec![0]), Err(e) => failed(e) });
    log_says(l.0, l.1);
    how(match how_ { SaveResolution::Reject => "reject", SaveResolution::AddAsNew => "add as new", _ => "update" }, &got);
}

fn mirror(on: On, l: (u8, &VaultLog), wanted: &[Entry], now: u64) -> Got<bool> {
    fresh();
    let got = on.u.1.mirror(on.v.1, l.1, wanted.to_vec(), now);
    changes("unlocked_vault_mirror", &[&F::default().entries(wanted).0], &[object(on.u.0), object(on.v.0), object(l.0), now],
        match &got { Ok(c) => Some(vec![0, *c as u8]), Err(e) => failed(e) });
    log_says(l.0, l.1);
    how("mirror", &got);
    if let Ok(c) = got { seen(format!("mirror: changed {c}")); }
    got
}

/// Whether the Rust says the same each time `call` is made with the same random bytes by a new session
/// on a copy of the log: where two versions have one date it may not (`V::ties`), and there is nothing to compare.
fn steady(v: &V, l: &VaultLog, call: impl Fn(&UnlockedVault, &VaultLog) -> String) -> bool {
    let start = GIVEN.lock().unwrap().0;
    let bytes = json(l);
    let mut said: Option<String> = None;
    let mut same = true;
    for _ in 0..16 {
        let (u, copy) = (v.rust_session(), VaultLog::from_bytes(bytes.clone()).unwrap());
        GIVEN.lock().unwrap().0 = start;
        let now = format!("{}{:?}", call(&u, &copy), json(&copy));
        same = *said.get_or_insert_with(|| now.clone()) == now;
        if !same { break; }
    }
    GIVEN.lock().unwrap().0 = start;
    fresh();
    if !same { seen("the Rust answers differently from run to run: left out"); }
    same
}
fn steady_reconcile(v: &V, l: &VaultLog, now: u64) -> bool {
    v.ties(l).is_empty() || steady(v, l, |u, l| format!("{:?}", u.reconcile(&v.v, l, now).map(|c| VaultContents { list: 0, ..c })))
}
fn steady_mirror(v: &V, l: &VaultLog, wanted: &[Entry], now: u64) -> bool { steady(v, l, |u, l| format!("{:?}", u.mirror(&v.v, l, wanted.to_vec(), now))) }

// ------------------------------------------------------------ made-up entries

fn host(r: &mut Rng) -> String {
    match r.below(12) {
        0 => r.pick(&crate::slice::HOSTS).into(),
        1 | 2 => r.pick(&["okta.com", "acme.okta.com", "evil.okta.com", "okta.com..", "acme.okta.com."]).into(),
        3 => r.pick(&["www.bank.com", "BANK.com.", "login.bank.com.."]).into(),
        4 => "x.org".into(),
        _ => "bank.com".into(),
    }
}
fn date(r: &mut Rng) -> u64 { match r.below(40) { 0 => u64::MAX - r.below(3), 1 => 0, 2 => B + 100 + r.below(5), _ => B + r.below(12) } }
fn password(r: &mut Rng) -> String { if r.chance(12) { format!("a password that is longer than any text that lies in the entry {}", r.below(3)) } else { format!("pw{}", r.below(4)) } }
fn code(r: &mut Rng) -> Option<vulti_core::totp::Totp> {
    r.chance(4).then(|| {
        if r.chance(9) { return vulti_core::totp::Totp::owner_marker(); }
        let mut t = vulti_core::totp::Totp::from_secret(r.pick(&["JBSWY3DPEHPK3PXP", "GEZDGNBVGY3TQOJQ"]), "X", "al").unwrap();
        t.piece = if r.chance(12) { 2 } else { 0 };
        t
    })
}
fn notes(r: &mut Rng) -> String { r.pick(&["", "", "", "one", "one\ntwo", "two", " two \r\nthree\n", "\n"]).into() }
fn label(r: &mut Rng) -> String { r.pick(&["", "", "", "work", " Work ", "mine", "a label that is longer than any may be"]).into() }

fn item(r: &mut Rng, note: bool) -> CoreItem {
    let mut fields: std::collections::BTreeMap<String, String> = [("text".to_string(), notes(r))].into();
    if r.chance(3) { fields.insert("photos".into(), "a,b".into()); }
    CoreItem { kind: if note || r.chance(2) { "note".into() } else { "card".into() }, title: r.pick(&["", "t", "u"]).into(), fields, folder: r.pick(&["", "f"]).into() }
}

fn file(r: &mut Rng) -> vulti_core::blob::FileRef {
    vulti_core::blob::FileRef { blob: format!("blob{}", r.below(3)), label: "f".into(), name: "n".into(), mime: "m".into(), size: 1, key: "key".into(), folder: String::new() }
}

/// Any entry at all, as the other parts have them.
fn any(r: &mut Rng) -> E { let mut e = crate::entries::entry(r); if let Some(t) = &mut e.totp { t.piece = 0; } e.into() }

/// A login, or now and then something else, with an id among a few; some have the id that a locked save for their login gets.
fn an_entry(r: &mut Rng) -> E {
    if r.chance(30) { return any(r); }
    let at = date(r);
    let mut e = E {
        id: format!("id{}", r.below(4)), host: host(r), username: r.pick(&["al", "al", "al", "bo", ""]).into(), password: password(r), notes: notes(r),
        quick: r.chance(2), created_at: at.min(B + r.below(6)), updated_at: at, totp: code(r).filter(|t| t.piece == 0 || r.chance(20)),
        login_url: r.chance(5).then(|| "https://login.bank.com/signin?action=login".into()),
        second_factor: r.chance(5).then(|| Factor { method: r.pick(&["app", "sms"]).into(), detail: String::new() }), label: label(r), retired_at: if r.chance(6) { 99 } else { 0 },
        password_history: (0..if r.chance(3) { r.below(12) } else { 0 }).map(|_| Past { password: format!("pw{}", r.below(20)), replaced_at: B - 10 + r.below(12) }).collect(),
        alt_hosts: if r.chance(8) { vec![host(r)] } else { vec![] }, ..E::default()
    };
    match r.below(24) {
        0 | 3 => { e.item = Some(item(r, false)); (e.host, e.username, e.password, e.totp) = Default::default(); }
        1 => e.file = Some(file(r)),
        2 => e.passkey = any(r).passkey,
        _ => {}
    }
    if r.chance(5) { e.id = vulti_core::sync::accepted_save_id(&e, &[]); }
    if r.chance(5) {
        e.deleted = true;
        if r.chance(2) { e = E { id: e.id, created_at: e.created_at, updated_at: e.updated_at, deleted: true, file: e.file, ..E::default() }; }
    }
    e
}

/// `e` changed on some device, dated near it: often one second on, as an app and a fold date a deletion.
fn edited(r: &mut Rng, e: &E) -> E {
    let o = an_entry(r);
    let mut out = e.clone();
    match r.below(9) {
        0 | 1 => { out.password = password(r); out.carry_password_history(e, date(r)); }
        2 => out.notes = o.notes,
        3 => out.username = o.username,
        4 => out.label = o.label,
        5 => out.host = o.host,
        6 => out.totp = o.totp,
        _ => { out.deleted = !e.deleted; if r.chance(2) { out.password = String::new(); } }
    }
    out.updated_at = match r.below(5) { 0 => e.updated_at, 1 | 2 => e.updated_at.saturating_add(1), _ => date(r).max(e.updated_at) };
    out
}

/// What a locked device writes: an Add, an Edit of one of `known`, a Retire, something that stands alone, or what it may not.
fn a_save(r: &mut Rng, known: &[E]) -> E {
    let mut e = an_entry(r);
    e.password_history.clear();
    e.id = format!("s{}", r.below(3));
    e.deleted = r.chance(30);
    e.retired_at = 0;
    if e.item.is_none() { e.totp = code(r); }
    if !known.is_empty() && r.chance(2) {
        let k = r.pick_of(known);
        if k.item.is_none() { (e.host, e.username) = (k.host.clone(), k.username.clone()); }
    }
    if r.chance(2) {
        e.edit_of = Some(e.username.clone());
        if r.chance(4) { e.username = "cy".into(); }
        e.keeps_password = r.chance(3);
        if !r.chance(4) {
            const FIELDS: [&str; 7] = ["password", "username", "notes", "note_line", "totp", "second_factor", "label"];
            e.changes = FIELDS.iter().filter(|_| r.chance(3)).map(|f| f.to_string()).collect();
        }
        if e.changes.iter().any(|c| c == "note_line") { e.note_line = r.pick(&["two", " four ", ""]).into(); }
        e.agent_change = r.chance(10);
        if r.chance(6) { e.retired_at = e.updated_at; }
    }
    if r.chance(10) {
        let id = known.iter().filter(|k| k.item.is_some()).map(|k| k.id.clone()).next().unwrap_or("id1".into());
        e = E {
            id: e.id, updated_at: e.updated_at, item: Some(item(r, true)), edit_of: Some(id), notes: e.notes,
            changes: ["title", "notes"].iter().filter(|_| r.chance(2)).map(|f| f.to_string()).collect(), ..E::default()
        };
    }
    e
}

/// Notes of an app record, some written otherwise or damaged.
fn hurt_json(r: &mut Rng, s: String, names: &[&str]) -> String {
    match r.below(9) { 0 => String::from_utf8_lossy(&other(r, s.as_bytes(), names)).into_owned(), 1 => r.pick(&["", "null", "{}", "[]", "[1]", "x", "\"\\ud800\""]).into(), _ => s }
}

/// One of the app's own records, whole or damaged.
fn app_record(r: &mut Rng, known: &[E]) -> E {
    let mut ids: Vec<String> = (0..r.below(6)).map(|_| if known.is_empty() || r.chance(5) { format!("id{}", r.below(5)) } else { r.pick_of(known).id.clone() }).collect();
    if r.chance(3) { ids.push(r.pick(&["vulti-shared", "vulti-share-status-1", "vulti-device-1"]).into()); }
    let at = match r.below(12) { 0 => B + 3650 * DAY + r.below(3), 1 => B + DAY + 15 + r.below(8), 2 => B - 40 * DAY, 3 => u64::MAX - r.below(2), _ => B + r.below(20) };
    let number = |r: &mut Rng| -> String { r.pick(&["0", "1", "1", "2", "2", "3", "+1", "01", "255", "256", "", "x", "-1", "1 "]).into() };
    let mut e = E { updated_at: at, created_at: if r.chance(2) { at } else { B - r.below(9) }, ..E::default() };
    let when = |r: &mut Rng| match r.below(9) { 0 => 0, 1 => u64::MAX, 2 => B + 400 * DAY, _ => B + r.below(20) };
    match r.below(9) {
        0 | 1 => {
            e.id = format!("vulti-device-{}", number(r));
            e.username = r.pick(&["Phone", "Mac", "é🔑", ""]).into();
            let (w, s) = (when(r), when(r));
            let n = match r.below(4) { 0 => String::new(), 1 => format!("{{\"w\":{w},\"s\":{s}}}"), _ => format!("{{\"w\":{w}}}") };
            e.notes = hurt_json(r, n, &["w", "s"]);
        }
        2 => {
            e.id = "vulti-decoy".into();
            let vault = r.pick(&["", "7b7d", "AbCd", "+f+0", "0", "zz", "é"]);
            let retired = r.pick(&["", "", ",\"retired\":true", ",\"retired\":false", ",\"retired\":null"]);
            let n = format!("{{\"vault\":\"{vault}\",\"ids\":{}{retired}}}", serde_json::to_string(&ids).unwrap());
            e.notes = hurt_json(r, n, &["vault", "ids"]);
        }
        3 => {
            e.id = format!("vulti-recent-{}", number(r));
            let n = serde_json::to_string(&ids.iter().map(|i| (i, when(r))).collect::<Vec<_>>()).unwrap();
            e.notes = match r.below(9) { 0 => n.replacen("[[", "[[1,", 1), 1 => n.replacen(']', ",7]", 1), 2 => n.replacen("]]", "],[]]", 1), 3 => n[..n.len() - 1].into(), 4 => format!(" {n} "), _ => n };
        }
        4 => { e.id = format!("vulti-uses-{}", number(r)); e.notes = r.pick(&["{\"v\":1,\"since\":1,\"u\":{}}", "", "é\"\\"]).into(); }
        5 => {
            e.id = format!("vulti-activity-{}", number(r));
            let rows: Vec<String> = (0..if r.chance(6) { 130 } else { r.below(6) }).map(|_| format!("[\"{:016x}\",{},{},\"{}\",\"{}\",\"{}\",{},{}]", r.below(400), when(r), r.below(4),
                r.pick(&["get", "add", "unlock", "new\\u0041"]), r.pick(&["bank.com", ""]), r.pick(&["", "Phone"]), r.below(3), r.below(2))).collect();
            let n = format!("[{}]", rows.join(","));
            e.notes = match r.below(9) { 0 => n[1..].into(), 1 => n.replacen(",0]", ",2]", 1), _ => format!("{n}{}", " ".repeat(r.below(40) as usize)) };
        }
        6 => { e.id = "vulti-shared".into(); e.notes = crate::sharing::note(r); }
        7 => { let s = crate::sharing::state(r); e = E { updated_at: e.updated_at, created_at: e.created_at, ..crate::sharing::shared(&s).into() }; }
        _ => {
            let members = (0..r.below(4)).map(|_| MemberStatus { member: r.pick(&["m1", "m2", "m3", "m4", ""]).into(), last_seen: 100 + r.below(8), synced: r.pick(&["", "aa", "zz"]).into(), sent: r.pick(&["", "cc"]).into(), sent_seq: 100 + r.below(8), synced_version: r.below(110) }).collect();
            let s: E = share_status_entry(ShareStatus { device: r.below(5) as u8, members, created_at: e.created_at, updated_at: e.updated_at }).unwrap().into();
            e = s;
            if r.chance(5) { e.id = format!("vulti-share-status-{}", number(r)); }
            e.notes = hurt_json(r, e.notes.clone(), &["members", "member", "last_seen"]);
        }
    }
    if r.chance(12) { (e.password, e.retired_at, e.label) = (password(r), r.below(2) * 5, label(r)); }
    if r.chance(25) { e = E { id: e.id, updated_at: e.updated_at, deleted: true, ..E::default() }; }
    e
}

// ---------------------------------------------------------------- the rounds

/// What a session has read twice with one date (`V::ties`), as of the last log it read.
type Ties = std::collections::BTreeSet<String>;

/// Records of several devices, put into the log `l`.
fn write_some(r: &mut Rng, v: &V, on: &[On], ties: &[Ties], stranger: &V, l: (u8, &VaultLog), known: &mut Vec<E>) {
    for _ in 0..1 + r.below(5) {
        let s = match r.below(24) {
            0 => (0..30).map(|_| r.next() as u8).collect(),
            1 => { let e = an_entry(r); stranger.written(&E { totp: None, ..e }) }
            // As a later version may write it.
            2 => v.record(r#"{"id":"a","host":"bank.com","password":{"v":2}}"#, true),
            3 => v.record(r.pick(&["{}", "", "\u{e9}", "[1]"]), false),
            4..=9 => { let e = a_save(r, known); let s = v.saved(&e); if r.chance(6) { let again = v.saved(&e); add(l.0, l.1, &again); } s }
            10 => { let e: Entry = a_save(r, known).into(); let s = v.v.seal_entry(e.clone()); fresh(); let Ok(s) = s else { continue }; s }
            11..=14 => v.written(&app_record(r, known)),
            k => {
                let e = if known.is_empty() || r.chance(2) { an_entry(r) } else { let x = r.pick_of(known).clone(); edited(r, &x) };
                known.push(e.clone());
                if k < 18 {
                    let mut e = e;
                    if r.chance(12) { if let Some(t) = &mut e.totp { t.piece = 2; } }
                    if r.chance(3) { for f in vulti_core::merge::FIELDS { if r.chance(3) { e.stamps.insert(f.to_string(), date(r)); } } }
                    v.written(&e)
                } else {
                    let to = r.below(on.len() as u64) as usize;
                    if ties[to].contains(&e.id) { continue; }
                    match sealed(on[to], &e.into()) { Ok(s) => s, Err(_) => continue }
                }
            }
        };
        // A forged record beside it now and then; by numbers of its own, so that all else stays as it was.
        let mut f = Rng(s.iter().fold(l.0 as u64 + 1, |n, b| n.wrapping_mul(0x100_0000_01b3) ^ *b as u64) | 1);
        add(l.0, l.1, &s);
        if f.chance(8) { let e = an_entry(&mut f); add(l.0, l.1, &v.forged(&mut f, &e)); }
    }
    if r.chance(5) {
        // One login added on several devices before they met.
        let (e, pw) = (an_entry(r), password(r));
        for i in 0..2 + r.below(3) {
            let x = E { id: format!("ap{i}"), host: e.host.clone(), username: e.username.clone(), password: pw.clone(), file: None, item: None, passkey: None, deleted: r.chance(20), ..an_entry(r) };
            add(l.0, l.1, &v.written(&x));
            known.push(x);
        }
    }
    if r.chance(5) {
        // A login, deleted or not, while a change waits for it or for its shared host as a whole; perhaps another on that host.
        let hosts = ["acme.okta.com", "evil.okta.com", "okta.com", "bank.com"];
        let (one, two) = (r.pick(&hosts), r.pick(&hosts));
        let was = E { id: "sh0".into(), host: one.into(), updated_at: B, username: "al".into(), password: password(r), ..E::default() };
        let gone = E { id: "sh0".into(), deleted: true, updated_at: B + *r.pick_of(&[1, 2, 5]), ..E::default() };
        let more = E { id: "sh1".into(), host: two.into(), password: password(r), updated_at: date(r), ..was.clone() };
        let mut edit = E { id: "sh2".into(), host: r.pick(&[one, one, "okta.com", "okta.com.."]).into(), password: password(r), updated_at: B - 2 + r.below(8), edit_of: Some("al".into()), ..was.clone() };
        if r.chance(2) { edit.changes = vec!["password".into()]; }
        if r.chance(6) {
            // An Add, and the deletion of the entry it became before, dated about the same.
            edit.edit_of = None;
            let id = vulti_core::sync::accepted_save_id(&edit, &[]);
            add(l.0, l.1, &v.written(&E { id, deleted: true, updated_at: edit.updated_at + 1 - r.below(3), ..E::default() }));
        }
        for e in [Some(was), r.chance(2).then_some(gone), r.chance(2).then_some(more)].into_iter().flatten() { add(l.0, l.1, &v.written(&e)); known.push(e); }
        add(l.0, l.1, &v.saved(&edit));
    }
    if r.chance(12) {
        // This device's own clock is behind: two others are far ahead of it, and none synced lately.
        for d in 1..4 { add(l.0, l.1, &v.written(&E { id: format!("vulti-device-{d}"), username: "D".into(), notes: format!("{{\"w\":{}}}", B + 60 * DAY), updated_at: B + (60 + d) * DAY, ..E::default() })); }
    }
    if r.chance(6) {
        // Early copies of a login, as this version and as a released one names them, beside it.
        let hosts: &[&str] = *r.pick_of(&[&["acme.okta.com"][..], &["10.0.0.1", "10.0.0.01"], &["127.0.0.1", "127.1"], &["bank.com", "www.bank.com"]]);
        let id_for = |host: &str| vulti_core::sync::accepted_save_id(&E { host: host.into(), username: "al".into(), ..E::default() }, &[]);
        for i in 0..2 + r.below(2) {
            let host = r.pick(hosts);
            let id = match r.below(4) { 0 => id_for(&vulti_core::sites::released_site(host).unwrap()), 1 => id_for(host), _ => format!("typed{i}") };
            let e = E { id, host: host.into(), username: "al".into(), file: None, item: None, passkey: None, deleted: false, ..an_entry(r) };
            add(l.0, l.1, &v.written(&e));
            known.push(e);
        }
    }
}

/// Of what waits, two or three resolved.
fn answer_some(r: &mut Rng, v: &V, on: On, ties: &mut Ties, l: (u8, &VaultLog), c: &VaultContents, now: u64) {
    for p in c.pending.iter().take(3) {
        let mut to = p.matches.first().cloned().unwrap_or("id0".into());
        if let Some(e) = c.entries.iter().find(|e| p.retire && e.retired_at != 0) { to = e.id.clone(); }
        let how = match r.below(5) {
            0 => SaveResolution::Reject, 1 => SaveResolution::AddAsNew,
            2 if r.chance(3) => SaveResolution::Update { entry_id: format!("id{}", r.below(4)) },
            _ => SaveResolution::Update { entry_id: to },
        };
        let record = if r.chance(30) { "none".into() } else { p.record.clone() };
        let read = v.ties(l.1);
        if matches!(&how, SaveResolution::Update { entry_id } if read.contains(entry_id)) { continue; }
        ties.extend(read);
        resolve(on, l, &record, how, now + 1);
    }
}

/// Sessions of one vault as two devices have them, each with its own log; what they write meets.
fn meetings(r: &mut Rng, v: &V, stranger: &V, scale: u64) {
    // What the session of all rounds has read twice with one date: the Rust seals after either (`cached_version`).
    let mut kept = Ties::new();
    for n in 0..260 * scale {
        if n % 40 == 0 { eprintln!("round {n}"); }
        let u2 = v.session(60);
        let on = [On { u: (v.at + 1, &v.u), v: (v.at, &v.v) }, On { u: (60, &u2), v: (v.at, &v.v) }];
        let logs: Vec<Arc<VaultLog>> = (0..2).map(|i| { case("vault_log_new", &[], &[], makes(61 + i)); VaultLog::new() }).collect();
        let l = [(61, &*logs[0]), (62, &*logs[1])];
        let mut known: Vec<E> = Vec::new();
        let mut ties = [std::mem::take(&mut kept), Ties::new()];
        for _ in 0..1 + r.below(3) {
            let i = r.below(2) as usize;
            write_some(r, v, &on, &ties, stranger, l[i], &mut known);
            let now = if r.chance(20) { date(r) } else { B + r.below(20) };
            let w = if r.chance(4) { 1 - i } else { i };
            let who = on[w];
            if !steady_reconcile(v, l[i].1, now) { break; }
            ties[w] = v.ties(l[i].1);
            let Ok(c) = reconcile(who, l[i], now) else {
                // The same again: whether it fails for good.
                let _ = reconcile(who, l[i], now.wrapping_add(1));
                // What it had read of other logs is still there beside this one's.
                ties[w].extend(v.ids(l[i].1));
                break;
            };
            known.extend(c.entries.iter().map(|e| e.clone().into()));
            answer_some(r, v, who, &mut ties[w], l[i], &c, now.min(u64::MAX - 1));
            // Nothing new: the list is the same one. Then one of the two devices takes what the other has.
            if !steady_reconcile(v, l[i].1, now) { break; }
            ties[w] = v.ties(l[i].1);
            match reconcile(who, l[i], now) {
                Ok(again) => seen(format!("the list is the same: {}", again.list == c.list)),
                Err(_) => ties[w].extend(v.ids(l[i].1)),
            }
            if r.chance(2) {
                let d = l[i].1.delta_for(l[1 - i].1.summary().unwrap()).unwrap();
                let got = l[1 - i].1.apply(&v.v, d.clone()).unwrap();
                changes("vault_log_apply", &[&d], &[object(l[1 - i].0), object(v.at)], Some(F::default().u8(0).u32(got.records_added).u32(got.records_retired).0));
                if !steady_reconcile(v, l[1 - i].1, now) { break; }
                ties[1 - i] = v.ties(l[1 - i].1);
                if reconcile(on[1 - i], l[1 - i], now).is_err() { ties[1 - i].extend(v.ids(l[1 - i].1)); }
            }
            // A device's own record after a sync, as an app writes it: past the one that was read.
            if r.chance(2) {
                let d = DeviceSeen { id: 1 + r.below(3) as u8, name: "Phone".into(), synced_at: B + r.below(30), watermark: if r.chance(4) { 0 } else { c.watermark } };
                let mut e = device_entry(d);
                if r.chance(9) { e.deleted = true; }
                if ties[w].contains(&e.id) { break; }
                if let Ok(s) = sealed(who, &e) { add(l[i].0, l[i].1, &s); }
                if !steady_reconcile(v, l[i].1, now) { break; }
                ties[w] = v.ties(l[i].1);
                if reconcile(who, l[i], now).is_err() { ties[w].extend(v.ids(l[i].1)); }
            }
        }
        [kept, _] = ties;
        for at in 60..63 { ends(at); }
    }
}

/// The decoy's note names the sharing records, which are entries still when it is read, and what is none.
fn decoy_names(r: &mut Rng, v: &V) {
    let on = On { u: (v.at + 1, &v.u), v: (v.at, &v.v) };
    for retired in [true, false] {
        case("vault_log_new", &[], &[], makes(63));
        let l = VaultLog::new();
        let status: E = share_status_entry(ShareStatus { device: 1, members: vec![], created_at: B, updated_at: B }).unwrap().into();
        let shared = E { id: "vulti-shared".into(), notes: crate::sharing::note(r), created_at: B, updated_at: B, ..E::default() };
        let ids = [shared.id.as_str(), &status.id, "vulti-device-1", "gone"];
        let note = format!("{{\"vault\":\"7b7d\",\"ids\":{},\"retired\":{retired}}}", serde_json::to_string(&ids).unwrap());
        let decoy = E { id: "vulti-decoy".into(), notes: note, created_at: B, updated_at: B, ..E::default() };
        for e in [&status, &shared, &decoy] { add(63, &l, &v.written(e)); }
        let _ = reconcile(on, (63, &l), B);
        ends(63);
    }
}

/// What cannot be: numbers of nothing, frames that do not read, a vault that is another's or damaged, room.
fn refusals(r: &mut Rng, v: &V, stranger: &V) {
    let on = On { u: (v.at + 1, &v.u), v: (v.at, &v.v) };
    case("vault_log_new", &[], &[], makes(63));
    let l = VaultLog::new();
    let e: Entry = an_entry(r).into();
    let f = F::default().entry(&e).0;
    let none = F::default().entries(&[]).0;
    for bad in [object(200), 0, r.next()] {
        for (u, vault, log) in [(bad, object(v.at), object(63)), (object(v.at + 1), bad, object(63)), (object(v.at + 1), object(v.at), bad), (object(v.at), object(v.at), object(63)), (object(v.at + 1), object(63), object(63)), (object(v.at + 1), object(v.at), object(v.at))] {
            closed("unlocked_vault_reconcile", &[], &[u, vault, log, B]);
            closed("unlocked_vault_resolve", &[b"x", &[2]], &[u, vault, log, B]);
            closed("unlocked_vault_mirror", &[&none], &[u, vault, log, B]);
            if log == object(63) { closed("unlocked_vault_seal_entry", &[&f], &[u, vault]); }
        }
    }
    let o = [object(v.at + 1), object(v.at)];
    let device = F::default().entry(&device_entry(DeviceSeen { id: 1, name: "x".into(), synced_at: 1, watermark: 1 })).0;
    closed("unlocked_vault_seal_entry", &[&device], &[o[0], object(200)]);
    for bad in [&b""[..], b"\x01", &f[..f.len() - 1]] { case("unlocked_vault_seal_entry", &[bad], &o, None); }
    for bad in [&b""[..], &[1, 0, 0, 0], &[255; 9]] { case("unlocked_vault_mirror", &[bad], &[o[0], o[1], object(63), B], None); }
    for bad in [&b""[..], &[0], &[3], &[1, 0], &[0, 1, 0, 0, 0, 0xff]] { case("unlocked_vault_resolve", &[b"x", bad], &[o[0], o[1], object(63), B], None); }
    case("unlocked_vault_resolve", &[b"\xff", &[2]], &[o[0], o[1], object(63), B], None);
    let _ = reconcile(on, (63, &l), B);
    resolve(on, (63, &l), "none", SaveResolution::Reject, B);
    ends(63);

    // The vault's public part damaged, or another vault's: sealing and signing may fail in the middle.
    let whole = v.v.to_bytes().unwrap();
    for n in 0..60 {
        // The entry key's point or length changed: the vault reads, and nothing can be sealed to it.
        let text = String::from_utf8(whole.clone()).unwrap();
        let b = match n % 6 {
            0 => stranger.v.to_bytes().unwrap(),
            1 => text.replacen("\"entry3\":\"0", "\"entry3\":\"7", 1).into_bytes(),
            2 => text.replacen("\"entry3\":\"0", "\"entry3\":\"", 1).into_bytes(),
            3 => text.replacen("\"entry3\":\"", "\"entry3\":\"00", 1).into_bytes(),
            _ => other(r, &whole, &["entry3", "retire_pq", "retire_ec", "wrapped_m"]),
        };
        let got = Vault::from_bytes(b.clone());
        case("vault_from_bytes", &[&b], &[], made(&got, 64));
        let Ok(w) = got else { continue };
        case("vault_log_new", &[], &[], makes(63));
        let l = VaultLog::new();
        let u = v.session(65);
        let on = On { u: (65, &u), v: (64, &w) };
        let mut known = vec![];
        for _ in 0..3 { let e = an_entry(r); add(63, &l, &v.written(&e)); known.push(e); }
        for _ in 0..3 { let e = a_save(r, &known); add(63, &l, &v.saved(&e)); }
        let _ = sealed(on, &an_entry(r).into());
        let mut e = an_entry(r); e.totp = Some(vulti_core::totp::Totp { piece: 3, ..vulti_core::totp::Totp::from_secret("JBSWY3DP", "", "").unwrap() });
        let _ = sealed(on, &e.into());
        if !v.ties(&l).is_empty() { for at in [63, 64, 65] { ends(at); } continue; }
        if let Ok(c) = reconcile(on, (63, &l), B) { answer_some(r, v, on, &mut Ties::new(), (63, &l), &c, B); }
        let _ = reconcile(on, (63, &l), B);
        let wanted: Vec<Entry> = known.iter().map(|e| e.clone().into()).collect();
        if steady(v, &l, |u, l| format!("{:?}", u.mirror(&w, l, wanted.clone(), B))) { let _ = mirror(on, (63, &l), &wanted, B); }
        for at in [63, 64, 65] { ends(at); }
    }
}

/// `resolve` and `mirror` with arguments that may be damaged: each on a log and a session of its own.
fn once(r: &mut Rng, v: &V) {
    for _ in 0..40 {
        let l = VaultLog::new();
        let e = E { deleted: false, item: None, file: None, ..an_entry(r) };
        l.add(v.written(&e));
        l.add(v.saved(&E { id: "s".into(), password: "another".into(), updated_at: B, ..e.clone() }));
        let bytes = json(&l);
        for which in 0..2 {
            let l = log_of(66, &bytes).unwrap();
            let u = v.session(67);
            fresh();
            let o = [object(67), object(v.at), object(66), B];
            if which == 0 {
                let Some(p) = u.reconcile(&v.v, &VaultLog::from_bytes(bytes.clone()).unwrap(), B).ok().and_then(|c| c.pending.first().cloned()) else { fresh(); ends(66); ends(67); continue };
                // Of the session's memory of what it read nothing is left in this: another one.
                ends(67);
                let u = v.session(67);
                let how = SaveResolution::Update { entry_id: p.matches[0].clone() };
                fresh();
                let got = u.resolve(&v.v, &l, p.record.clone(), how.clone(), B);
                case("unlocked_vault_resolve", &[p.record.as_bytes(), &resolution(F::default(), &how).0], &o, match &got { Ok(()) => Some(vec![0]), Err(e) => failed(e) });
            } else {
                let wanted: Vec<Entry> = (0..r.below(4)).map(|_| an_entry(r).into()).collect();
                if !steady_mirror(v, &l, &wanted, B) { ends(66); ends(67); continue; }
                fresh();
                let got = u.mirror(&v.v, &l, wanted.clone(), B);
                case("unlocked_vault_mirror", &[&F::default().entries(&wanted).0], &o, match &got { Ok(c) => Some(vec![0, *c as u8]), Err(e) => failed(e) });
            }
            ends(66); ends(67);
        }
    }
}

/// A decoy that is made to follow a vault's entries.
fn mirrors(r: &mut Rng, v: &V, scale: u64) {
    for _ in 0..60 * scale {
        let u = v.session(68);
        let on = On { u: (68, &u), v: (v.at, &v.v) };
        case("vault_log_new", &[], &[], makes(69));
        let l = VaultLog::new();
        if r.chance(3) { let mut known = vec![]; write_some(r, v, &[on], &[Ties::new()], v, (69, &l), &mut known); }
        for _ in 0..r.below(4) { let e = app_record(r, &[]); add(69, &l, &v.written(&e)); }
        let mut wanted: Vec<Entry> = (0..r.below(8)).map(|i| { let mut e = an_entry(r); if !r.chance(4) { e.id = format!("w{i}"); } e.into() }).collect();
        let mut now = if r.chance(15) { date(r) } else { B + r.below(20) };
        for _ in 0..2 + r.below(4) {
            if !steady_mirror(v, &l, &wanted, now) { break; }
            let _ = mirror(on, (69, &l), &wanted, now);
            if !steady_mirror(v, &l, &wanted, now) { break; }
            let _ = mirror(on, (69, &l), &wanted, now);
            if r.chance(3) { if !steady_reconcile(v, &l, now) { break; } let _ = reconcile(on, (69, &l), now); }
            for _ in 0..1 + r.below(3) {
                match r.below(8) {
                    0 if !wanted.is_empty() => { let i = r.below(wanted.len() as u64) as usize; wanted.remove(i); }
                    1 => wanted.push(an_entry(r).into()),
                    2 => { let d = DeviceSeen { id: r.below(4) as u8, name: r.pick(&["Phone", "Mac"]).into(), synced_at: if r.chance(4) { B + 900 * DAY } else { B + r.below(40) }, watermark: r.below(3) }; wanted.push(device_entry(d)); }
                    3 => { let e = app_record(r, &[]); wanted.push(e.into()); }
                    4 => { let e = an_entry(r); add(69, &l, &v.written(&e)); }
                    _ if !wanted.is_empty() => { let i = r.below(wanted.len() as u64) as usize; let id = wanted[i].id.clone(); let e: E = wanted[i].clone().into(); wanted[i] = edited(r, &e).into(); if !r.chance(5) { wanted[i].id = id; } }
                    _ => {}
                }
            }
            if !r.chance(3) { now = now.wrapping_add(r.below(4)); }
        }
        ends(68); ends(69);
    }
}

/// Logs that have retired much, near the number of batches at which a reconcile signs them all again.
fn many_batches(r: &mut Rng, v: &V, stranger: &V) {
    for _ in 0..10 {
        // The Rust's own reconciles stop just before they would merge them, and sometimes after.
        let count = |l: &VaultLog| serde_json::from_slice::<serde_json::Value>(&json(l)).unwrap()["batches"].as_object().map_or(0, |b| b.len());
        let mut l = grown(r, v, stranger, None, 30);
        let most = 31 + r.below(3) as usize;
        while count(&l) < most { l = grown(r, v, stranger, Some(&l), 1); }
        l.add(b"junk".to_vec());
        let u = v.session(65);
        log_of(63, &json(&l)).unwrap();
        if steady_reconcile(v, &l, B) {
            let before = count(&l);
            let _ = reconcile(On { u: (65, &u), v: (v.at, &v.v) }, (63, &l), B);
            seen(format!("batches merged: {}", count(&l) < before));
        }
        ends(63); ends(65);
    }
}

/// The app's own records together, all whole: what one says of another. Retired logins that the decoy names or not,
/// members and what each device knows of them, devices whose numbers and texts sort apart.
fn records_together(r: &mut Rng, v: &V) {
    let u = v.session(65);
    let on = On { u: (65, &u), v: (v.at, &v.v) };
    for _ in 0..40 {
        let l = VaultLog::new();
        for i in 0..6u64 { l.add(v.written(&E { id: format!("r{i}"), host: format!("s{i}.com"), username: "al".into(), password: "p".into(), created_at: B, updated_at: B + i, retired_at: r.below(2) * 9, ..E::default() })); }
        let ids: Vec<String> = (0..6).filter(|_| r.chance(2)).map(|i| format!("r{i}")).collect();
        l.add(v.written(&decoy_entry(DecoyState { vault: vec![1], ids, created_at: B, updated_at: B, retired: !r.chance(4), shown: vec![] }).unwrap().into()));
        let mut s = crate::sharing::state(r);
        s.base = String::new();
        while s.members.len() < 2 { s.members = crate::sharing::state(r).members; }
        let who: Vec<String> = s.members.iter().map(|m| m.id.clone()).collect();
        l.add(v.written(&E { updated_at: B, ..crate::sharing::shared(&s).into() }));
        for device in [2u8, 10, 100, 3] {
            if r.chance(4) { continue; }
            let members = who.iter().map(|m| MemberStatus { member: m.clone(), last_seen: 200 + r.below(9), synced: format!("s{}", r.below(9)), sent: format!("t{}", r.below(9)), sent_seq: 200 + r.below(9), synced_version: 200 + r.below(9) }).collect();
            l.add(v.written(&share_status_entry(ShareStatus { device, members, created_at: B, updated_at: B + r.below(3) }).unwrap().into()));
        }
        log_of(63, &json(&l)).unwrap();
        let _ = reconcile(on, (63, &l), B + 20);
        ends(63);
    }
    ends(65);
    // A device whose clock was years ahead, and is right again: the decoy follows it back; not a day ahead.
    for (far, to) in [(900 * DAY, 5), (DAY, 5), (900 * DAY, 900 * DAY), (5, 900 * DAY)] {
        let u = v.session(65);
        let on = On { u: (65, &u), v: (v.at, &v.v) };
        case("vault_log_new", &[], &[], makes(63));
        let l = VaultLog::new();
        for at in [far, to] {
            let wanted = [device_entry(DeviceSeen { id: 1, name: "Phone".into(), synced_at: B + at, watermark: 7 })];
            assert!(steady_mirror(v, &l, &wanted, B));
            let _ = mirror(on, (63, &l), &wanted, B);
        }
        let _ = reconcile(on, (63, &l), B);
        ends(63); ends(65);
    }
}

/// Records under each other's names, as a damaged log has them: two versions of one login and others beside them.
fn swapped(r: &mut Rng, v: &V) {
    for _ in 0..20 {
        let l = VaultLog::new();
        let e = E { id: "e".into(), deleted: false, updated_at: B, ..an_entry(r) };
        l.add(v.written(&e));
        l.add(v.written(&E { password: "newer".into(), updated_at: B + 1, ..e.clone() }));
        for i in 0..r.below(4) { l.add(v.written(&E { id: format!("o{i}"), ..an_entry(r) })); }
        let mut all: serde_json::Value = serde_json::from_slice(&json(&l)).unwrap();
        let records = all["records"].as_object_mut().unwrap();
        let names: Vec<String> = records.keys().cloned().collect();
        let mut sealed: Vec<_> = names.iter().map(|n| records[n].clone()).collect();
        sealed.rotate_left(1 + r.below(names.len() as u64 - 1) as usize);
        for (n, s) in names.iter().zip(sealed) { records[n] = s; }
        let bytes = serde_json::to_vec(&all).unwrap();
        let l = log_of(63, &bytes).unwrap();
        let u = v.session(65);
        let on = On { u: (65, &u), v: (v.at, &v.v) };
        if steady_reconcile(v, &l, B + 20) { for _ in 0..2 { let _ = reconcile(on, (63, &l), B + 20); } }
        ends(63); ends(65);
    }
}

/// Once, in every seed: a record of uses whose pairs are not pairs, and an item with photos to mirror.
/// Found now and then by the drawn ones, so a broken copy could pass.
fn exact(v: &V) {
    let u = v.session(65);
    let on = On { u: (65, &u), v: (v.at, &v.v) };
    let at = B + 9;
    for uses in ["[[\"one\",AT]]", "[[\"one\",AT,7]]", "[[\"one\"]]", "[[]]", "[[\"one\",AT],[\"one\",AT,7]]", "[[\"one\",AT],[]]"] {
        case("vault_log_new", &[], &[], makes(63));
        let l = VaultLog::new();
        l.add(v.written(&E { id: "one".into(), host: "bank.com".into(), username: "al".into(), password: "p".into(), updated_at: B, ..E::default() }));
        l.add(v.written(&E { id: "vulti-recent-1".into(), notes: uses.replace("AT", &at.to_string()), updated_at: B, ..E::default() }));
        log_of(63, &json(&l)).unwrap();
        let _ = reconcile(on, (63, &l), B + 20);
        ends(63);
    }
    for photos in [None, Some("a,b")] {
        let mut fields: std::collections::BTreeMap<String, String> = [("text".to_string(), "t".to_string())].into();
        if let Some(p) = photos { fields.insert("photos".into(), p.into()); }
        let item = CoreItem { kind: "note".into(), title: "t".into(), fields, folder: String::new() };
        let e = E { id: "photo".into(), updated_at: B, item: Some(item), ..E::default() };
        case("vault_log_new", &[], &[], makes(63));
        let l = VaultLog::new();
        let wanted: Vec<Entry> = vec![e.into()];
        assert!(steady_mirror(v, &l, &wanted, B));
        let _ = mirror(on, (63, &l), &wanted, B);
        ends(63);
    }
    ends(65);
}

/// Once: thousands of entries, and many devices' rival records, saves for one login, deletions and early copies.
fn large(r: &mut Rng, v: &V) {
    let u = v.session(70);
    let on = On { u: (70, &u), v: (v.at, &v.v) };
    let l = VaultLog::new();
    for i in 0..5000u64 {
        let mut e = E { id: format!("{i:032x}"), host: format!("site{}.com", i % 3000), username: format!("user{}", i % 7), password: format!("a password of entry {i}"), notes: "notes ".repeat(r.below(9) as usize), created_at: B - 5000 + if i % 2 == 0 { i } else { 7 }, updated_at: B - 5000 + i, ..E::default() };
        if i % 50 == 0 { e.item = Some(item(r, true)); }
        l.add(v.written(&e));
        if i % 5 == 0 { e.notes = "changed".into(); e.updated_at += 60; l.add(v.written(&e)); }
        if i % 11 == 0 { l.add(v.written(&E { id: e.id.clone(), deleted: true, updated_at: e.updated_at + 9, ..E::default() })); }
    }
    let uses: Vec<(String, u64)> = (0..500u64).map(|i| (format!("{i:032x}"), B - i)).collect();
    for d in 1..4 { l.add(v.written(&E { id: format!("vulti-recent-{d}"), notes: serde_json::to_string(&uses).unwrap(), updated_at: B, ..E::default() })); }
    seen(format!("large: {} records", l.count()));
    log_of(71, &json(&l)).unwrap();
    let c = reconcile(on, (71, &l), B).unwrap();
    let wanted: Vec<Entry> = c.entries.iter().step_by(4).cloned().collect();
    let again = reconcile(on, (71, &l), B).unwrap();
    assert!(again.list == c.list);
    ends(71);
    case("vault_log_new", &[], &[], makes(71));
    let decoy = VaultLog::new();
    mirror(on, (71, &decoy), &wanted, B).unwrap();
    ends(71);

    // Hostile: 40 entries and 400 saves of one login, 60 versions of one entry, 200 devices, junk.
    let l = VaultLog::new();
    for i in 0..40u64 { l.add(v.written(&E { id: format!("same{i}"), host: "bank.com".into(), username: "al".into(), password: format!("p{i}"), updated_at: B + i, ..E::default() })); }
    for i in 0..400u64 { l.add(v.saved(&E { id: format!("s{i}"), host: "bank.com".into(), username: "al".into(), password: format!("q{}", i % 300), edit_of: (i % 3 == 0).then(|| "al".into()), notes: "\"".repeat(i as usize), updated_at: B + i % 9, ..E::default() })); }
    for i in 0..60u64 { let e = E { id: "rival".into(), updated_at: B + i % 20, ..edited(r, &E { host: "x.org".into(), notes: format!("n{i}"), ..E::default() }) }; l.add(v.written(&E { totp: None, ..e })); }
    for i in 0..256u64 { l.add(v.written(&E { id: format!("vulti-device-{i}"), username: format!("D{i}"), notes: format!("{{\"w\":{}}}", B + i % 7), updated_at: B + i, ..E::default() })); }
    for _ in 0..300 { l.add((0..1300).map(|_| r.next() as u8).collect()); }
    for i in 0..30u64 { let e = E { id: "vulti-shared".into(), notes: crate::sharing::note(r), updated_at: B + i, ..E::default() }; l.add(v.written(&e)); }
    log_of(71, &json(&l)).unwrap();
    let c = reconcile(on, (71, &l), B + 5).unwrap();
    assert!(c.pending.len() > 200);
    answer_some(r, v, on, &mut Ties::new(), (71, &l), &c, B + 5);
    reconcile(on, (71, &l), B + 6).unwrap();
    ends(71); ends(70);
}

pub fn cases(r: &mut Rng, scale: u64) {
    let (v, stranger) = (a_vault(20), a_vault(22));
    refusals(r, &v, &stranger);
    once(r, &v);
    swapped(r, &v);
    meetings(r, &v, &stranger, scale);
    mirrors(r, &v, scale);
    many_batches(r, &v, &stranger);
    exact(&v);
    large(r, &v);
    records_together(r, &v);
    decoy_names(r, &v);
    for at in 20..24 { ends(at); }
    print_seen();
}
