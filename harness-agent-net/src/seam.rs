//! The calls of seam/helpers_agentnet_core.h, over vulti-ffi. Each is the
//! function the original calls, with its arguments out of and its results into
//! fields; what the original's own Kotlin does around one is noted.
use crate::keys::{self, now_ms, Device, Identity, Limited};
use sha2::Digest;
use std::cell::RefCell;
use std::collections::{BTreeSet, HashMap};
use std::sync::{atomic::AtomicU32, Arc, Mutex, MutexGuard};
use vulti_ffi::*;
use zeroize::Zeroize;

enum Thing {
    Responder(Arc<SessionResponder>),
    Session(Arc<SecureSession>),
    Package { package: SharePackage, memo: Arc<QuickKeyMemo> },
    Grant(LoginGrant),
}

impl Drop for Thing {
    fn drop(&mut self) {
        match self {
            Thing::Package { package, .. } => package.logins.iter_mut().for_each(|l| {
                l.password.zeroize();
                l.notes.zeroize();
            }),
            Thing::Grant(g) => g.logins.iter_mut().for_each(|l| {
                l.password.zeroize();
                l.notes.zeroize();
                l.passphrase.zeroize();
            }),
            _ => {}
        }
    }
}

#[derive(Default)]
struct State {
    identity: Option<Arc<Identity>>,
    device: Option<Arc<Device>>,
    things: HashMap<u64, Thing>,
    last: u64,
}

static STATE: Mutex<Option<State>> = Mutex::new(None);

struct Refused(String, String);
type Answer = Result<Vec<Vec<u8>>, Refused>;

/// The name and the text the original has for it (uniffi's Kotlin).
impl From<VultiError> for Refused {
    fn from(e: VultiError) -> Refused {
        let (name, why) = match e {
            VultiError::Malformed { reason } => ("Malformed", format!("reason={reason}")),
            VultiError::NotEnoughDevices => ("NotEnoughDevices", String::new()),
            VultiError::BadPeer { device, reason } => ("BadPeer", format!("device={device}, reason={reason}")),
            VultiError::DeviceKey { reason } => ("DeviceKey", format!("reason={reason}")),
            VultiError::UnknownDevice => ("UnknownDevice", String::new()),
            VultiError::HandshakeFailed => ("HandshakeFailed", String::new()),
            VultiError::StaleShare => ("StaleShare", String::new()),
            VultiError::NotFound => ("NotFound", String::new()),
            VultiError::NeedsSecondDevice => ("NeedsSecondDevice", String::new()),
            VultiError::Other { reason } => ("Other", format!("reason={reason}")),
        };
        Refused(name.into(), why)
    }
}

fn bad(why: &str) -> Refused {
    Refused("Call".into(), why.into())
}

pub fn put(out: &mut Vec<u8>, f: &[u8]) {
    out.extend((f.len() as u32).to_be_bytes());
    out.extend(f);
}

pub fn fields(mut b: &[u8]) -> Option<Vec<&[u8]>> {
    let mut v = vec![];
    while !b.is_empty() {
        let n = u32::from_be_bytes(b.get(..4)?.try_into().ok()?) as usize;
        v.push(b.get(4..4 + n)?);
        b = &b[4 + n..];
    }
    Some(v)
}

fn flag(b: bool) -> Vec<u8> {
    vec![b'0' + u8::from(b)]
}

fn num(n: impl std::fmt::Display) -> Vec<u8> {
    n.to_string().into_bytes()
}

struct Args<'a>(&'a [&'a [u8]]);

impl Args<'_> {
    fn bytes(&self, i: usize) -> Result<Vec<u8>, Refused> {
        self.0.get(i).map(|b| b.to_vec()).ok_or_else(|| bad("too few arguments"))
    }
    /// Text as the original reads bytes from the wire: what is not UTF-8 is replaced.
    fn text(&self, i: usize) -> Result<String, Refused> {
        self.0.get(i).map(|b| String::from_utf8_lossy(b).into_owned()).ok_or_else(|| bad("too few arguments"))
    }
    fn number(&self, i: usize) -> Result<u64, Refused> {
        self.text(i)?.parse().map_err(|_| bad("not a number"))
    }
    fn flag(&self, i: usize) -> Result<bool, Refused> {
        Ok(self.text(i)? == "1")
    }
}

impl State {
    fn keep(&mut self, t: Thing) -> Vec<u8> {
        self.last += 1;
        self.things.insert(self.last, t);
        num(self.last)
    }
    fn device(&self) -> Result<Arc<Device>, Refused> {
        self.device.clone().ok_or_else(|| bad("no keys"))
    }
    /// `Limited` of the original's Quick.kt.
    fn limited(&self, uses: u32) -> Result<Arc<dyn DeviceKeyProvider>, Refused> {
        Ok(Arc::new(Limited { key: self.device()?, uses: AtomicU32::new(uses), until: u64::MAX }))
    }
    fn package(&self, a: &Args) -> Result<(&SharePackage, &Arc<QuickKeyMemo>), Refused> {
        match self.things.get(&a.number(0)?) {
            Some(Thing::Package { package, memo }) => Ok((package, memo)),
            _ => Err(bad("no such package")),
        }
    }
    fn grant(&mut self, id: u64) -> Result<&mut LoginGrant, Refused> {
        match self.things.get_mut(&id) {
            Some(Thing::Grant(g)) => Ok(g),
            _ => Err(bad("no such grant")),
        }
    }
    fn session(&self, a: &Args) -> Result<&Arc<SecureSession>, Refused> {
        match self.things.get(&a.number(0)?) {
            Some(Thing::Session(s)) => Ok(s),
            _ => Err(bad("no such session")),
        }
    }

    fn call(&mut self, name: &str, a: &Args) -> Answer {
        let some = |h: Option<String>| Ok(h.into_iter().map(String::into_bytes).collect());
        match name {
            "keys.load" => {
                let (identity, device) = keys::load(std::path::Path::new(&a.text(0)?))?;
                let public = device.public.clone();
                self.identity = Some(Arc::new(identity));
                self.device = Some(Arc::new(device));
                Ok(vec![public])
            }
            "key.authorize" => {
                self.device()?.authorize(a.number(0)?);
                Ok(vec![])
            }
            // Vaults.ensureSlots: 5 to 11 of them.
            "slots.decoys" => {
                let n = loop {
                    let b = vulti_ffi::new_pq_identity_seed()[0];
                    if b < 252 {
                        break 5 + b % 7;
                    }
                };
                Ok((0..n).map(|_| decoy_vault_slot()).flat_map(|d| [d.tag.into_bytes(), d.blob]).collect())
            }
            "random" => {
                let mut b = vec![0; a.number(0)?.min(1 << 20) as usize];
                getrandom::fill(&mut b).map_err(|_| bad("no random bytes"))?;
                Ok(vec![b])
            }
            "sha256" => Ok(vec![sha2::Sha256::digest(a.bytes(0)?).to_vec()]),
            // Engine.kt's readScan, for what it means here: a share code with an address or without.
            "scan" => {
                let text = a.text(0)?;
                let (qr, route) = match split_qr(text.clone()) {
                    Ok(p) => (p.qr, p.tailcat),
                    Err(_) => (text.trim().to_string(), String::new()),
                };
                let offer = read_offer(qr.clone())?;
                let purpose = format!("{:?}", offer.purpose).to_lowercase();
                Ok(vec![purpose.into_bytes(), qr.into_bytes(), offer.session_id, route.into_bytes(), offer.identity])
            }
            "session.respond" => {
                let pins: Vec<Vec<u8>> = a.0[1..].iter().map(|b| b.to_vec()).collect();
                let identity = self.identity.clone().ok_or_else(|| bad("no keys"))?;
                let r = SessionResponder::new(a.text(0)?, identity, (!pins.is_empty()).then_some(pins))?;
                let response = r.response();
                Ok(vec![self.keep(Thing::Responder(r)), response])
            }
            "session.finish" => {
                let id = a.number(0)?;
                let Some(Thing::Responder(r)) = self.things.get(&id) else { return Err(bad("no such session")) };
                let s = r.complete(a.bytes(1)?)?;
                let peer = s.peer_identity();
                self.things.insert(id, Thing::Session(s));
                Ok(vec![peer])
            }
            "session.seal" => Ok(vec![self.session(a)?.seal(a.bytes(1)?)?]),
            "session.open" => Ok(vec![self.session(a)?.open(a.bytes(1)?)?]),
            "package.open" => {
                let p = open_share_package(self.limited(1)?, a.bytes(0)?, a.bytes(1)?)?;
                let mut out = vec![
                    p.vault.clone(), p.member.clone().into_bytes(), p.from.clone().into_bytes(), num(p.version), num(p.seq), num(p.logins.len()),
                    num(quick_key_operations(p.logins.clone())), num(p.roster.len()),
                ];
                let mut roster: Vec<_> = p.roster.iter().collect();
                roster.sort();
                roster.iter().for_each(|(id, key)| out.extend([num(id), key.to_vec()]));
                out.push(num(p.note_keys.len()));
                out.extend(p.note_keys.iter().cloned());
                let blobs: Vec<_> = p.logins.iter().filter_map(|l| l.file.as_ref().map(|f| f.blob.clone().into_bytes())).collect();
                out.push(num(blobs.len()));
                out.extend(blobs);
                out.insert(0, self.keep(Thing::Package { package: p, memo: QuickKeyMemo::new() }));
                Ok(out)
            }
            "package.logins" => {
                let (p, _) = self.package(a)?;
                let mut v = vec![num(p.logins.len())];
                for l in &p.logins {
                    v.extend([
                        l.id.clone().into_bytes(), l.host.clone().into_bytes(), l.username.clone().into_bytes(), l.password.clone().into_bytes(),
                        l.notes.clone().into_bytes(), flag(l.deleted), flag(l.retired_at != 0), flag(l.file.is_some()), flag(l.owner_code),
                    ]);
                }
                for l in &p.ask_first {
                    let why = l.health.as_ref().map(|h| h.why.join(",")).unwrap_or_default();
                    v.extend([l.id.clone(), l.host.clone(), l.username.clone()].map(String::into_bytes));
                    v.push(flag(l.owner_code));
                    v.extend([why, l.kind.clone(), l.title.clone(), l.key_type.clone()].map(String::into_bytes));
                }
                Ok(v)
            }
            // QuickTier.sharedSites, without the notes.
            "package.sites" => {
                let (p, _) = self.package(a)?;
                let live = p.logins.iter().filter(|l| !l.deleted && l.file.is_none() && !l.host.is_empty());
                let mut sites: Vec<String> = live.map(|l| site_of_login(l.host.clone()).unwrap_or_else(|| l.host.to_lowercase())).collect();
                // As the JVM orders text: by UTF-16 units.
                sites.sort_by(|a, b| a.encode_utf16().cmp(b.encode_utf16()));
                sites.dedup();
                Ok(sites.into_iter().map(String::into_bytes).collect())
            }
            "package.find" => {
                let (p, _) = self.package(a)?;
                Ok(found(quick_find_in_entries(p.logins.clone(), a.text(1)?)?))
            }
            // QuickTier.buildShared, a piece at a time: the memo carries on where the key stopped.
            "package.build" => {
                let (p, memo) = self.package(a)?;
                let until = now_ms() + a.number(1)?;
                let key = Arc::new(Limited { key: self.device()?, uses: AtomicU32::new(u32::MAX), until });
                let names = slot_names(&p.logins);
                match QuickStore::rebuild_with(key, memo.clone(), p.logins.clone(), ((names + 4 + 15) / 16 * 16 - names) as u32) {
                    Ok(store) => {
                        let (n, bytes) = (memo.count(), store.to_bytes()?);
                        memo.clear();
                        Ok(vec![num(n), bytes])
                    }
                    Err(VultiError::DeviceKey { .. }) => Ok(vec![num(memo.count())]),
                    Err(e) => Err(e.into()),
                }
            }
            "quick.find" => Ok(found(store(a.bytes(0)?)?.find_with_files(self.limited(1)?, a.text(1)?)?)),
            "quick.upsert" => {
                let store = store(a.bytes(0)?)?;
                let (host, edit_of) = (a.text(1)?, a.text(2)?);
                let c = Credential {
                    username: a.text(3)?, password: a.text(4)?, totp: None, notes: a.text(5)?, passkey: None, recent: false, home: String::new(),
                };
                if edit_of.is_empty() {
                    store.upsert(self.limited(2)?, host, c)?;
                } else {
                    store.upsert_edit(self.limited(2)?, host, edit_of, c)?;
                }
                Ok(vec![store.to_bytes()?])
            }
            "entry.seal" => {
                // vault now_s | site username password notes edit_of method detail keeps retire label changes note_line quick
                let edit = !a.text(6)?.is_empty();
                let now = a.number(1)?;
                let method = a.text(7)?;
                let list = a.text(12)?;
                let entry = Entry {
                    id: vulti_ffi::new_pq_identity_seed()[..16].iter().map(|b| format!("{b:02x}")).collect(),
                    host: a.text(2)?, username: a.text(3)?, password: a.text(4)?, notes: a.text(5)?, quick: true, created_at: now, updated_at: now,
                    edit_of: edit.then(|| a.text(6)).transpose()?,
                    second_factor: (!method.is_empty()).then(|| Ok::<_, Refused>(SecondFactor { method, detail: a.text(8)? })).transpose()?,
                    keeps_password: edit && a.flag(9)?,
                    retired_at: if a.flag(10)? { now } else { 0 },
                    label: a.text(11)?,
                    changes: if edit { list.split(',').filter(|s| !s.is_empty()).map(str::to_string).collect() } else { vec![] },
                    note_line: if edit { a.text(13)? } else { String::new() },
                    ..Entry::default()
                };
                let sealed = Vault::from_bytes(a.bytes(0)?)?.seal_entry(entry.clone())?;
                let id = accepted_save_id(entry, sealed.clone());
                let same = id == accepted_entry_id(sealed.clone());
                Ok(vec![sealed, if same { vec![] } else { id.into_bytes() }])
            }
            "vault.check" => {
                Vault::from_bytes(a.bytes(0)?)?.unlock_challenge()?;
                Ok(vec![])
            }
            "note.seal" => {
                let note = UnsyncedNote { site: a.text(1)?, username: a.text(2)?, kind: a.text(3)?, at: a.number(4)?, by: String::new() };
                Ok(vec![seal_unsynced_note(a.bytes(0)?, note)?])
            }
            "grant.open" => {
                let g = open_login_grant(self.device()?, a.bytes(0)?, a.bytes(1)?)?;
                let mut out = vec![g.id.clone().into_bytes(), g.member.clone().into_bytes(), num(g.until), g.purpose.clone().into_bytes(), num(g.logins.len())];
                out.extend(g.logins.iter().map(|l| l.id.clone().into_bytes()));
                out.insert(0, self.keep(Thing::Grant(g)));
                Ok(out)
            }
            // AutoSync.refreshGrant: the values of now, for the logins it still holds.
            "grant.refresh" => {
                let new = self.grant(a.number(1)?)?.logins.clone();
                let mut changed = vec![];
                for l in &mut self.grant(a.number(0)?)?.logins {
                    if let Some(n) = new.iter().find(|n| n.id == l.id && *n != l) {
                        *l = n.clone();
                        changed.push(l.id.clone().into_bytes());
                    }
                }
                Ok(changed)
            }
            "grant.only" => {
                let ids: Vec<String> = (1..a.0.len()).map(|i| a.text(i)).collect::<Result<_, _>>()?;
                let g = self.grant(a.number(0)?)?;
                g.logins.retain(|l| ids.contains(&l.id));
                Ok(g.logins.iter().map(|l| l.id.clone().into_bytes()).collect())
            }
            "grant.seal" => {
                let g = self.grant(a.number(0)?)?.clone();
                Ok(vec![seal_login_grant(a.bytes(1)?, g)?])
            }
            "grant.login" => {
                let id = a.text(1)?;
                let g = self.grant(a.number(0)?)?;
                Ok(g.logins.iter().find(|l| l.id == id).map(|l| {
                    [&l.kind, &l.password, &l.notes, &l.passphrase, &l.public].map(|s| s.clone().into_bytes()).to_vec()
                }).unwrap_or_default())
            }
            "blob.id" => some(Some(file_blob_id(a.bytes(0)?))),
            "blob.most" => Ok(vec![num(max_blob_size())]),
            "drop" => {
                self.things.remove(&a.number(0)?);
                Ok(vec![])
            }
            "site.typed" => some(site_typed_host(a.text(0)?)),
            "site.login" => some(site_typed_host(a.text(0)?.trim().trim_end_matches('.').to_string())),
            "site.query" => some(site_query(a.text(0)?)),
            "labels" => Ok(login_labels().into_iter().map(String::into_bytes).collect()),
            "methods" => Ok(second_factor_methods().into_iter().map(String::into_bytes).collect()),
            "label.clean" => some(clean_label(a.text(0)?)),
            "label.name" => some(Some(login_label_name(a.text(0)?))),
            "note.line" => some(Some(with_note_line(a.text(0)?, a.text(1)?))),
            "words" => some(Some(generate_password(PasswordStyle { words: a.number(0)? as u8, digits: true, special: a.flag(1)? })?)),
            "host.name" => {
                let mut b = [0u8; 256];
                // SAFETY: the buffer is as long as said, and its last byte stays 0.
                let ok = unsafe { libc::gethostname(b.as_mut_ptr().cast(), b.len() - 1) } == 0;
                Ok(if ok { vec![b.split(|c| *c == 0).next().unwrap().to_vec()] } else { vec![] })
            }
            _ => Err(bad("no such call")),
        }
    }
}

fn store(bytes: Vec<u8>) -> Result<Arc<QuickStore>, Refused> {
    Ok(if bytes == b"new" { QuickStore::new() } else { QuickStore::from_bytes(bytes)? })
}

fn found(all: Vec<FoundLogin>) -> Vec<Vec<u8>> {
    all.into_iter().flat_map(|f| {
        [f.site.into_bytes(), f.username.into_bytes(), f.password.into_bytes(), f.notes.into_bytes(), b"1".to_vec(), flag(f.file.is_some())]
    }).collect()
}

/// QuickTier.slotNames: how many names the store seals, for its decoys.
fn slot_names(entries: &[Entry]) -> usize {
    let live = || entries.iter().filter(|e| !e.deleted);
    let host = |h: &str| normalize_host(h.to_string()).ok();
    let sites: BTreeSet<String> = live()
        .filter(|e| e.quick && e.retired_at == 0 && (!e.password.is_empty() || e.totp.is_some() || e.passkey.is_some()))
        .filter_map(|e| match &e.passkey {
            Some(p) => host(&p.rp_id),
            None => site_of_login(e.host.clone()),
        })
        .collect();
    let name = |t: &str| t.trim().to_lowercase().split_whitespace().collect::<Vec<_>>().join(" ");
    let mut names: BTreeSet<String> = live().filter_map(|e| e.file.as_ref()).map(|f| name(&f.label)).filter(|n| !n.is_empty()).collect();
    for i in live().filter(|e| e.retired_at == 0).filter_map(|e| e.item.as_ref()) {
        let word = match i.kind.as_str() {
            "card" if i.fields.get("number").is_some_and(|n| !n.trim().is_empty()) => "card",
            "identity" => "id",
            "wifi" => "wifi",
            "note" => "note",
            "ssh" => "ssh",
            _ => continue,
        };
        names.insert(name(&item_title(i.clone())));
        names.insert(word.into());
        names.extend(i.fields.get("document").map(|d| name(d)));
    }
    sites.len() + names.iter().filter(|n| !n.contains('.')).count()
}

fn state() -> MutexGuard<'static, Option<State>> {
    STATE.lock().unwrap_or_else(|p| p.into_inner())
}

/// One framed call, and its framed answer.
pub fn run(request: &[u8]) -> Vec<u8> {
    let answer = match fields(request) {
        Some(f) if !f.is_empty() => {
            let name = String::from_utf8_lossy(f[0]).into_owned();
            let mut s = state();
            let s = s.get_or_insert_with(State::default);
            std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| s.call(&name, &Args(&f[1..])))).unwrap_or_else(|_| Err(bad("the core failed")))
        }
        _ => Err(bad("not a call")),
    };
    let size = match &answer {
        Ok(v) => v.iter().map(|x| x.len() + 4).sum(),
        Err(r) => r.0.len() + r.1.len() + 8,
    };
    let mut out = Vec::with_capacity(size + 6);
    match answer {
        Ok(mut v) => {
            put(&mut out, b"ok");
            v.iter().for_each(|x| put(&mut out, x));
            v.iter_mut().for_each(Zeroize::zeroize);
        }
        Err(Refused(kind, why)) => {
            put(&mut out, b"no");
            put(&mut out, kind.as_bytes());
            put(&mut out, why.as_bytes());
        }
    }
    out
}

thread_local!(static ANSWER: RefCell<Vec<u8>> = const { RefCell::new(vec![]) });

/// # Safety
/// `request` has `len` bytes.
#[no_mangle]
pub unsafe extern "C" fn vh_agentnet_call(request: *const u8, len: u64) -> i64 {
    let request: &[u8] = if len == 0 { &[] } else { std::slice::from_raw_parts(request, len as usize) };
    let out = run(request);
    let n = out.len() as i64;
    ANSWER.with(|a| a.replace(out)).zeroize();
    n
}

/// # Safety
/// `out` has room for `cap` bytes.
#[no_mangle]
pub unsafe extern "C" fn vh_agentnet_take(out: *mut u8, cap: u64) {
    let mut a = ANSWER.with(RefCell::take);
    if !a.is_empty() {
        std::ptr::copy_nonoverlapping(a.as_ptr(), out, a.len().min(cap as usize));
    }
    a.zeroize();
}
