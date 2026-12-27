//! What a watch and its phone do with the core, whole: the phone and the vault's second device are
//! vulti-ffi; the watch is the Blood library through its C interface ("blood"), and vulti-ffi
//! ("rust") beside it with the same inputs. In the order of Cosigner.swift and CosignWatch.swift.
//!
//!     watch-talk talk <rounds>       every check counted; ends with 1 when one fails
//!     watch-talk held <turns>        the library's places for objects: none is lost, and what the 65,536th is told
//!     watch-talk speed               each call the watch makes, both cores by turns, microseconds
//!
//! All vaults are made here. Nothing secret is printed.

use p384::elliptic_curve::sec1::ToSec1Point;
use std::collections::{BTreeMap, HashMap};
use std::hint::black_box;
use std::sync::Arc;
use std::time::Instant;
use vulti_core::pairing::{IdentityKey, SoftwareIdentity};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_core::rng::OsRng;
use vulti_ffi::*;

type Bytes = Vec<u8>;
/// Refused: the error's number in the library's answers (1 malformed, 8 unknown device, 9 handshake, 3 other).
type Got<T> = Result<T, u8>;

fn number<T>(r: Result<T, VultiError>) -> Got<T> {
    r.map_err(|e| match e {
        VultiError::Malformed { .. } => 1,
        VultiError::Other { .. } => 3,
        VultiError::DeviceKey { .. } => 7,
        VultiError::UnknownDevice => 8,
        VultiError::HandshakeFailed => 9,
        _ => 99,
    })
}

// ------------------------------------------------------------ the C interface

extern "C" {
    fn blood_op(name: *const std::ffi::c_char) -> i32;
    fn blood_call(op: i32, a: *const *const u8, n: *const usize, x: *const u64, out: *mut u8, cap: usize) -> i32;
    fn vulti_blood_thread_enter() -> i32;
    fn vulti_blood_last_trap_code() -> i32;
}

const ROOM: usize = 1 << 20;   // as Swift's first (VBRuntime.swift)
struct C { op: HashMap<&'static str, i32>, out: Bytes }
impl C {
    fn new() -> C { assert_eq!(unsafe { vulti_blood_thread_enter() }, 0); C { op: HashMap::new(), out: vec![0; ROOM] } }
    fn find(&mut self, name: &'static str) -> i32 {
        *self.op.entry(name).or_insert_with(|| { let n = std::ffi::CString::new(name).unwrap(); let op = unsafe { blood_op(n.as_ptr()) }; assert!(op >= 0, "no {name}"); op })
    }
    /// The answer as it is framed. It is wiped behind, as Swift does.
    fn raw(&mut self, name: &'static str, s: &[&[u8]], x: &[u64]) -> Bytes {
        let op = self.find(name);
        let (mut a, mut n) = ([std::ptr::null(); 4], [0usize; 4]);
        for (i, s) in s.iter().enumerate() { a[i] = s.as_ptr(); n[i] = s.len(); }
        let got = unsafe { blood_call(op, a.as_ptr(), n.as_ptr(), x.as_ptr(), self.out.as_mut_ptr(), ROOM) };
        assert!(got > 0 && unsafe { vulti_blood_last_trap_code() } == 0, "{name}: {got}");
        let v = self.out[..got as usize].to_vec();
        self.out[..got as usize].fill(0);
        v
    }
    fn ok(&mut self, name: &'static str, s: &[&[u8]], x: &[u64]) -> Got<Bytes> { let v = self.raw(name, s, x); if v[0] == 0 { Ok(v[1..].to_vec()) } else { Err(v[0]) } }
    fn bytes(&mut self, name: &'static str, s: &[&[u8]], x: &[u64]) -> Got<Bytes> { self.ok(name, s, x).map(|v| v[4..].to_vec()) }
    fn object(&mut self, name: &'static str, s: &[&[u8]], x: &[u64]) -> Got<u64> { self.ok(name, s, x).map(|v| u64::from_le_bytes(v[..8].try_into().unwrap())) }
    fn end(&mut self, h: u64) { assert_eq!(self.raw("object_end", &[], &[h]), [1]); }
}
fn put(to: &mut Bytes, b: &[u8]) { to.extend((b.len() as u32).to_le_bytes()); to.extend(b); }
fn list(all: &[Bytes]) -> Bytes { let mut v = (all.len() as u32).to_le_bytes().to_vec(); for b in all { put(&mut v, b); } v }
fn texts(mut v: &[u8]) -> Vec<Bytes> { let mut out = vec![]; while v.len() >= 4 { let n = u32::from_le_bytes(v[..4].try_into().unwrap()) as usize; out.push(v[4..4 + n].to_vec()); v = &v[4 + n..]; } out }

// ------------------------------------------------------------ devices

struct Keys(SoftwareIdentity);
impl Keys {
    fn new() -> Arc<Keys> { Arc::new(Keys(SoftwareIdentity::generate(&mut OsRng))) }
    fn point(&self) -> Bytes { self.0.public_key().unwrap().to_sec1_point(false).as_bytes().to_vec() }
    fn seed(&self) -> Bytes { self.0.pq().unwrap().seed().to_vec() }
    fn signs(&self, m: &[u8]) -> Bytes { self.0.sign(m).unwrap() }
}
impl IdentityKeyProvider for Keys {
    fn public_key(&self) -> Result<Bytes, VultiError> { Ok(self.point()) }
    fn sign(&self, m: Bytes) -> Result<Bytes, VultiError> { Ok(self.signs(&m)) }
    fn pq_seed(&self) -> Result<Bytes, VultiError> { Ok(self.seed()) }
}
struct Part(SoftwareDeviceKey);
impl Part {
    fn new() -> Arc<Part> { Arc::new(Part(SoftwareDeviceKey::generate(&mut OsRng))) }
    fn point(&self) -> Bytes { self.0.public_key().unwrap().to_sec1_point(false).as_bytes().to_vec() }
    fn shared(&self, peer: &[u8]) -> Bytes { self.0.ecdh(&vulti_core::PublicKey::from_sec1_bytes(peer).unwrap()).unwrap().to_vec() }
}
impl DeviceKeyProvider for Part { fn ecdh(&self, peer: Bytes) -> Result<Bytes, VultiError> { Ok(self.shared(&peer)) } }

/// The calls of the watch. An object is its place in a list (Rust) or its number (Blood).
trait Watch {
    fn new_pq_seed(&mut self) -> Bytes;
    fn ids(&mut self) -> (u8, u8);
    fn split_qr(&mut self, qr: &str) -> Got<[Bytes; 3]>;
    /// Purpose (1 to 6), identity, session id.
    fn read_offer(&mut self, qr: &str) -> Got<(u8, Bytes, Bytes)>;
    fn respond(&mut self, qr: &str, me: &Arc<Keys>, allowed: Option<Vec<Bytes>>) -> Got<u64>;
    fn response(&mut self, r: u64) -> Bytes;
    fn complete(&mut self, r: u64, finish: &[u8]) -> Got<u64>;
    fn peer(&mut self, s: u64) -> Bytes;
    fn seal(&mut self, s: u64, plain: &[u8]) -> Got<Bytes>;
    fn open(&mut self, s: u64, sealed: &[u8]) -> Got<Bytes>;
    fn open_part(&mut self, key: &Arc<Part>, own: &[u8], sealed: &[u8]) -> Got<Bytes>;
    fn enroll(&mut self, id: u8, public: &[u8], parts: &[Bytes]) -> Got<u64>;
    fn share_from(&mut self, b: &[u8]) -> Got<u64>;
    fn share_bytes(&mut self, k: u64) -> Got<Bytes>;
    /// Device id, epoch, the vault's key.
    fn share_says(&mut self, k: u64) -> (u8, u32, Bytes);
    fn unlock(&mut self, k: u64, challenge: &[u8], allowed: &[Bytes]) -> Got<Bytes>;
    fn pack(&mut self, delta: bool, b: &[u8]) -> Bytes;
    fn unpack(&mut self, b: &[u8]) -> Got<Bytes>;
    fn end(&mut self, h: u64);
}

enum Held { Responder(Arc<SessionResponder>), Session(Arc<SecureSession>), Share(Arc<KeyShare>) }
#[derive(Default)]
struct Rust { held: HashMap<u64, Held>, next: u64 }
impl Rust {
    fn hold(&mut self, h: Held) -> u64 { self.next += 1; self.held.insert(self.next, h); self.next }
    fn responder(&self, r: u64) -> &SessionResponder { let Held::Responder(x) = &self.held[&r] else { panic!() }; x }
    fn session(&self, r: u64) -> &SecureSession { let Held::Session(x) = &self.held[&r] else { panic!() }; x }
    fn share(&self, r: u64) -> &KeyShare { let Held::Share(x) = &self.held[&r] else { panic!() }; x }
}
const PURPOSES: [SessionPurpose; 6] = [SessionPurpose::Pair, SessionPurpose::Unlock, SessionPurpose::Reshare, SessionPurpose::Share, SessionPurpose::Sync, SessionPurpose::Cosign];
impl Watch for Rust {
    fn new_pq_seed(&mut self) -> Bytes { new_pq_identity_seed() }
    fn ids(&mut self) -> (u8, u8) { (cosigner_first_id(), cosigner_last_id()) }
    fn split_qr(&mut self, qr: &str) -> Got<[Bytes; 3]> { number(split_qr(qr.into())).map(|s| [s.qr.into(), s.vault_name.into(), s.tailcat.into()]) }
    fn read_offer(&mut self, qr: &str) -> Got<(u8, Bytes, Bytes)> { number(read_offer(qr.into())).map(|o| (PURPOSES.iter().position(|p| *p == o.purpose).unwrap() as u8 + 1, o.identity, o.session_id)) }
    fn respond(&mut self, qr: &str, me: &Arc<Keys>, allowed: Option<Vec<Bytes>>) -> Got<u64> { number(SessionResponder::new(qr.into(), me.clone(), allowed)).map(|r| self.hold(Held::Responder(r))) }
    fn response(&mut self, r: u64) -> Bytes { self.responder(r).response() }
    fn complete(&mut self, r: u64, finish: &[u8]) -> Got<u64> { number(self.responder(r).complete(finish.into())).map(|s| self.hold(Held::Session(s))) }
    fn peer(&mut self, s: u64) -> Bytes { self.session(s).peer_identity() }
    fn seal(&mut self, s: u64, plain: &[u8]) -> Got<Bytes> { number(self.session(s).seal(plain.into())) }
    fn open(&mut self, s: u64, sealed: &[u8]) -> Got<Bytes> { number(self.session(s).open(sealed.into())) }
    fn open_part(&mut self, key: &Arc<Part>, own: &[u8], sealed: &[u8]) -> Got<Bytes> { number(open_enroll_part(key.clone(), own.into(), sealed.into())) }
    fn enroll(&mut self, id: u8, public: &[u8], parts: &[Bytes]) -> Got<u64> { number(enroll_cosigner(id, public.into(), parts.to_vec())).map(|k| self.hold(Held::Share(k))) }
    fn share_from(&mut self, b: &[u8]) -> Got<u64> { number(KeyShare::from_bytes(b.into())).map(|k| self.hold(Held::Share(k))) }
    fn share_bytes(&mut self, k: u64) -> Got<Bytes> { number(self.share(k).to_bytes()) }
    fn share_says(&mut self, k: u64) -> (u8, u32, Bytes) { let k = self.share(k); (k.device_id(), k.epoch(), k.vault_public_key()) }
    fn unlock(&mut self, k: u64, challenge: &[u8], allowed: &[Bytes]) -> Got<Bytes> { number(cosign_unlock(self.share(k), challenge.into(), allowed.to_vec())) }
    fn pack(&mut self, delta: bool, b: &[u8]) -> Bytes { if delta { pack_delta(b.into()) } else { pack_summary(b.into()) } }
    fn unpack(&mut self, b: &[u8]) -> Got<Bytes> { number(unpack_sync(b.into())) }
    fn end(&mut self, h: u64) { assert!(self.held.remove(&h).is_some()); }
}

impl Watch for C {
    fn new_pq_seed(&mut self) -> Bytes { let v = self.raw("new_pq_identity_seed", &[], &[]); v[4..].to_vec() }
    fn ids(&mut self) -> (u8, u8) { (self.raw("cosigner_first_id", &[], &[])[0], self.raw("cosigner_last_id", &[], &[])[0]) }
    fn split_qr(&mut self, qr: &str) -> Got<[Bytes; 3]> { self.ok("split_qr", &[qr.as_bytes()], &[]).map(|v| texts(&v).try_into().unwrap()) }
    fn read_offer(&mut self, qr: &str) -> Got<(u8, Bytes, Bytes)> { self.ok("read_offer", &[qr.as_bytes()], &[]).map(|v| { let mut t = texts(&v[1..]).into_iter(); (v[0], t.next().unwrap(), t.next().unwrap()) }) }
    fn respond(&mut self, qr: &str, me: &Arc<Keys>, allowed: Option<Vec<Bytes>>) -> Got<u64> {
        let pins = allowed.map_or(vec![0], |a| [vec![1], list(&a)].concat());
        let step = self.object("session_responder_new_begin", &[qr.as_bytes(), &pins], &[])?;
        let made = self.bytes("session_responder_new_sign", &[&me.point(), &me.seed()], &[step]).and_then(|m| self.object("session_responder_new_end", &[&me.signs(&m)], &[step]));
        self.end(step);
        made
    }
    fn response(&mut self, r: u64) -> Bytes { self.raw("session_responder_response", &[], &[r])[4..].to_vec() }
    fn complete(&mut self, r: u64, finish: &[u8]) -> Got<u64> { self.object("session_responder_complete", &[finish], &[r]) }
    fn peer(&mut self, s: u64) -> Bytes { self.raw("secure_session_peer_identity", &[], &[s])[4..].to_vec() }
    fn seal(&mut self, s: u64, plain: &[u8]) -> Got<Bytes> { self.bytes("secure_session_seal", &[plain], &[s]) }
    fn open(&mut self, s: u64, sealed: &[u8]) -> Got<Bytes> { self.bytes("secure_session_open", &[sealed], &[s]) }
    fn open_part(&mut self, key: &Arc<Part>, own: &[u8], sealed: &[u8]) -> Got<Bytes> {
        let point = self.bytes("open_enroll_part_begin", &[own, sealed], &[])?;
        self.bytes("open_enroll_part_finish", &[own, sealed, &key.shared(&point)], &[])
    }
    fn enroll(&mut self, id: u8, public: &[u8], parts: &[Bytes]) -> Got<u64> { self.object("enroll_cosigner", &[public, &list(parts)], &[id as u64]) }
    fn share_from(&mut self, b: &[u8]) -> Got<u64> { self.object("key_share_from_bytes", &[b], &[]) }
    fn share_bytes(&mut self, k: u64) -> Got<Bytes> { self.bytes("key_share_to_bytes", &[], &[k]) }
    fn share_says(&mut self, k: u64) -> (u8, u32, Bytes) {
        (self.raw("key_share_device_id", &[], &[k])[0], u32::from_le_bytes(self.raw("key_share_epoch", &[], &[k]).try_into().unwrap()), self.raw("key_share_vault_public_key", &[], &[k])[4..].to_vec())
    }
    fn unlock(&mut self, k: u64, challenge: &[u8], allowed: &[Bytes]) -> Got<Bytes> { self.bytes("cosign_unlock", &[challenge, &list(allowed)], &[k]) }
    fn pack(&mut self, delta: bool, b: &[u8]) -> Bytes { self.raw(if delta { "pack_delta" } else { "pack_summary" }, &[b], &[])[4..].to_vec() }
    fn unpack(&mut self, b: &[u8]) -> Got<Bytes> { self.bytes("unpack_sync", &[b], &[]) }
    fn end(&mut self, h: u64) { C::end(self, h) }
}

// ------------------------------------------------------------ the vault's own devices, on vulti-ffi

fn setup() -> Vec<Arc<KeyShare>> {
    let all: Vec<_> = (1..4).map(|i| SetupSession::new(i, b"watch talk".to_vec()).unwrap()).collect();
    let dealings: Vec<_> = all.iter().map(|s| s.dealing().unwrap()).collect();
    (1..4u8).map(|me| all[me as usize - 1].finalize(dealings.clone(), all.iter().zip(1..).map(|(s, i)| (i, s.share_for(me).unwrap())).collect()).unwrap()).collect()
}
/// Every share anew, by devices 1 and 2: the vault's key stays, the epoch goes up.
fn reshare(old: &[Arc<KeyShare>]) -> Vec<Arc<KeyShare>> {
    let public = old[0].public_shares().unwrap();
    let s: Vec<_> = old[..2].iter().map(|k| ReshareSession::new(k, vec![1, 2]).unwrap()).collect();
    let dealings: Vec<_> = s.iter().map(|s| s.dealing().unwrap()).collect();
    (1..4u8).map(|me| reshare_finalize(me, public.clone(), vec![1, 2], dealings.clone(), s.iter().zip(1..).map(|(s, i)| (i, s.share_for(me).unwrap())).collect()).unwrap()).collect()
}

#[derive(Default)]
struct Count { good: BTreeMap<String, u64>, bad: BTreeMap<String, u64> }
impl Count { fn that(&mut self, what: &str, ok: bool) { *(if ok { &mut self.good } else { &mut self.bad }).entry(what.into()).or_default() += 1; } }

/// Two parts of the phone and the second device for co-signer `id`, sealed to its part key.
fn parts(k: &[Arc<KeyShare>], id: u8, key: &[u8]) -> [Bytes; 2] {
    let seed = new_enroll_seed();
    [0, 1].map(|i| seal_enroll_part(enroll_part(&k[i], vec![1, 2], id, seed.clone()).unwrap(), key.into()).unwrap())
}

/// A session of the phone's `purpose`, answered by the watch: the phone's end and the watch's.
fn session(w: &mut dyn Watch, purpose: usize, phone: &Arc<Keys>, me: &Arc<Keys>, pins: Option<Vec<Bytes>>, theirs: Option<Vec<Bytes>>, c: &mut Count) -> Option<(Arc<SecureSession>, u64)> {
    let offer = SessionInitiator::new(PURPOSES[purpose], phone.clone()).unwrap();
    let qr = offer.qr();
    // The app takes the text itself then: `(try? splitQr(text: text))?.qr ?? text`.
    c.that("splitQr refuses a bare offer, which has no name", w.split_qr(&qr) == Err(1));
    let full = qr_with_vault(qr.clone(), "a vault".into()).unwrap_or_else(|_| panic!("a link"));
    c.that("splitQr with a vault's name", w.split_qr(&full).is_ok_and(|s| s[0] == qr.as_bytes() && s[1] == b"a vault" && s[2].is_empty()));
    let info = w.read_offer(&qr).ok()?;
    c.that("readOffer: purpose and who offers", info.0 as usize == purpose + 1 && info.1[..65] == phone.point()[..]);
    c.that("readOffer refuses a cut offer", w.read_offer(&qr[..qr.len() - 2]).is_err());
    let r = match w.respond(&qr, me, pins) { Ok(r) => r, Err(e) => { c.that("SessionResponder refuses a phone that is not pinned", e == 8 || e == 9); return None; } };
    let response = w.response(r);
    let made = match offer.finish(response, theirs) { Ok(m) => m, Err(_) => { w.end(r); return None; } };
    let mut wrong = made.finish_message.clone(); let n = wrong.len() / 2; wrong[n] ^= 1;
    if purpose == 0 { c.that("complete refuses a damaged finish", w.complete(r, &wrong).is_err()); w.end(r); return None; }
    let s = w.complete(r, &made.finish_message);
    c.that("SessionResponder.complete opens the session", s.is_ok());
    c.that("a second complete is refused", w.complete(r, &made.finish_message).is_err());
    w.end(r);
    let s = s.ok()?;
    c.that("peerIdentity: each side sees the other", w.peer(s) == own_identity(phone.clone()).unwrap() && made.session.peer_identity() == own_identity(me.clone()).unwrap());
    Some((made.session, s))
}

/// One message each way, whole; and what may not open.
fn messages(w: &mut dyn Watch, p: &SecureSession, s: u64, size: usize, c: &mut Count) {
    let m: Bytes = (0..size).map(|i| (i * 7) as u8).collect();
    let up = w.seal(s, &m).unwrap();
    c.that("the phone opens what the watch sealed", p.open(up.clone()).is_ok_and(|x| x == m));
    c.that("the phone does not open it twice", p.open(up).is_err());
    let down = p.seal(m.clone()).unwrap();
    let mut bad = down.clone(); bad[size / 2] ^= 4;
    c.that("the watch refuses a damaged message", w.open(s, &bad).is_err());
    c.that("and then opens the whole one", w.open(s, &down).is_ok_and(|x| x == m));
    c.that("but not twice", w.open(s, &down).is_err());
}

fn opens(vault: &Vault, k: &KeyShare, id: u8, challenge: &[u8], theirs: &Got<Bytes>) -> bool {
    let Ok(theirs) = theirs else { return false };
    let public = share_with_cosigner(k, id).unwrap().public_shares().unwrap();
    vault.unlock(public, vec![k.partial_unlock(challenge.into()).unwrap(), theirs.clone()]).is_ok()
}

fn round(w: &mut dyn Watch, twin: &mut Rust, n: u64, c: &mut Count) {
    let (phone, stranger, me, key) = (Keys::new(), Keys::new(), Keys::new(), Part::new());
    let own = key.point();
    let shares = setup();
    let (vault, other) = (Vault::create(&shares[0]).unwrap(), Vault::create(&setup()[0]).unwrap());
    let allowed = vec![vault.unlock_challenge().unwrap(), other.unlock_challenge().unwrap()];
    let id = 6 + (n % 10) as u8;
    c.that("cosignerFirstId, cosignerLastId", w.ids() == (6, 15));
    let (a, b) = (w.new_pq_seed(), w.new_pq_seed());
    c.that("newPqIdentitySeed: 32 bytes, another each time", a.len() == 32 && b.len() == 32 && a != b);

    // Joining: unpinned, asked by a person.
    session(w, 0, &phone, &me, None, None, c);
    let Some((p, s)) = session(w, 5, &phone, &me, None, None, c) else { c.that("a session to join", false); return };
    messages(w, &p, s, 1 + n as usize * 37 % 3000, c);
    let mut state = vec![];
    for (epoch, k) in [shares.clone(), reshare(&shares)].iter().enumerate() {
        let sealed = parts(k, id, &own);
        // Over the session, as the phone sends them.
        let got: Vec<Got<Bytes>> = sealed.iter().map(|x| { let on = p.seal(x.clone()).unwrap(); let x = w.open(s, &on).unwrap(); w.open_part(&key, &own, &x) }).collect();
        c.that("openEnrollPart as the Rust opens it", got.iter().zip(&sealed).all(|(g, x)| g.is_ok() && *g == twin.open_part(&key, &own, x)));
        c.that("openEnrollPart refuses another's part", w.open_part(&Part::new(), &own, &sealed[0]).is_err());
        let got: Vec<Bytes> = got.into_iter().flatten().collect();
        let public = k[0].public_shares().unwrap();
        c.that("enrollCosigner refuses one part twice", got.len() == 2 && w.enroll(id, &public, &[got[0].clone(), got[0].clone()]).is_err());
        let Ok(h) = w.enroll(id, &public, &got) else { c.that("enrollCosigner", false); return };
        let t = twin.enroll(id, &public, &got).unwrap();
        c.that("the share's bytes are the Rust's", w.share_bytes(h).is_ok_and(|b| b == twin.share_bytes(t).unwrap()));
        c.that("deviceId, epoch, vaultPublicKey", w.share_says(h) == (id, epoch as u32, shares[0].vault_public_key()) && w.share_says(h) == twin.share_says(t));
        twin.end(t);
        let kept = w.share_bytes(h).unwrap(); w.end(h);
        state.push((kept, k.clone()));
    }
    w.end(s);

    // Helping: pinned, both ways.
    let pins = vec![own_identity(phone.clone()).unwrap()];
    let mine = vec![own_identity(me.clone()).unwrap()];
    let refused = session(w, 4, &stranger, &me, Some(pins.clone()), None, c).is_none();
    c.that("a phone that is no owner gets nothing", refused);
    let Some((p, s)) = session(w, 4, &phone, &me, Some(pins), Some(mine), c) else { c.that("a pinned session", false); return };
    let ask = allowed[0].clone();
    let mut answers = vec![];
    for (kept, k) in &state {
        // Read from the keychain each time, as CosignerStore does.
        let h = w.share_from(kept).unwrap();
        let on = w.unlock(h, &ask, &allowed).and_then(|x| w.seal(s, &x)).map(|x| p.open(x).unwrap());
        c.that("cosignUnlock: the phone's vault opens with it", opens(&vault, &k[0], id, &ask, &on));
        c.that("and with the second device's share", opens(&vault, &k[1], id, &ask, &on));
        c.that("cosignUnlock refuses a challenge that is not the vault's", w.unlock(h, &ask, &allowed[1..].to_vec()).is_err() && w.unlock(h, b"", &allowed).is_err());
        let decoy = w.unlock(h, &allowed[1], &allowed);
        c.that("the second vault's challenge is answered and opens nothing here", decoy.is_ok() && !opens(&vault, &k[0], id, &ask, &decoy));
        answers.push(on);
        w.end(h);
    }
    // After a key change the old share opens nothing with the new ones, nor the new with the old.
    c.that("an old share is no use after a key change", !opens(&vault, &state[1].1[0], id, &ask, &answers[0]) && !opens(&vault, &state[0].1[0], id, &ask, &answers[1]));
    c.that("fromBytes refuses half a share", w.share_from(&state[0].0[..state[0].0.len() / 2]).is_err());
    // Never sent to a watch today; the channel's code has them.
    for (delta, text) in [(false, &br#"{"v":3,"devices":{}}"#[..]), (true, br#"{"records":[]}"#), (true, b"nothing")] {
        let packed = w.pack(delta, text);
        c.that("packSummary, packDelta, unpackSync as the Rust", packed == twin.pack(delta, text) && w.unpack(&packed) == twin.unpack(&packed));
    }
    c.that("unpackSync refuses what is no pack", w.unpack(&[9, 9, 9]) == twin.unpack(&[9, 9, 9]));
    w.end(s);
}

// ------------------------------------------------------------ speed

fn row(name: &str, rust: &mut dyn FnMut(&mut Rust), blood: &mut dyn FnMut(&mut C), r: &mut Rust, b: &mut C) -> bool {
    fn time(n: u32, f: &mut dyn FnMut()) -> f64 { let t = Instant::now(); for _ in 0..n { f(); } t.elapsed().as_secs_f64() * 1e6 / n as f64 }
    let once = time(1, &mut || rust(r)).max(time(1, &mut || blood(b))).max(0.02);
    let n = (3000.0 / once).clamp(1.0, 50_000.0) as u32;
    let (mut x, mut y): (Vec<f64>, Vec<f64>) = (0..21).map(|_| (time(n, &mut || rust(r)), time(n, &mut || blood(b)))).unzip();
    x.sort_by(f64::total_cmp); y.sort_by(f64::total_cmp);
    let (x, y) = (x[10], y[10]);
    println!("| {name} | {x:.2} | {y:.2} | {:.2} |", y / x);
    y > x
}

fn speed() {
    let (mut r, mut b) = (Rust::default(), C::new());
    let (phone, me, key) = (Keys::new(), Keys::new(), Part::new());
    let own = key.point();
    let k = setup();
    let vault = Vault::create(&k[0]).unwrap();
    let ask = vault.unlock_challenge().unwrap();
    let allowed = vec![ask.clone(), Vault::create(&setup()[0]).unwrap().unlock_challenge().unwrap()];
    let public = k[0].public_shares().unwrap();
    let sealed = parts(&k, 6, &own);
    let open: Vec<Bytes> = sealed.iter().map(|x| r.open_part(&key, &own, x).unwrap()).collect();
    let h = r.enroll(6, &public, &open).unwrap();
    let kept = r.share_bytes(h).unwrap();
    let (hr, hb) = (h, b.share_from(&kept).unwrap());
    let qr = SessionInitiator::new(SessionPurpose::Sync, phone.clone()).unwrap().qr();
    let named = qr_with_vault(qr.clone(), "a vault".into()).unwrap();
    let pins = vec![own_identity(phone.clone()).unwrap()];
    let mut over = 0;
    println!("| Call | Rust, µs | Blood, µs | Blood / Rust |\n|---|--:|--:|--:|");
    macro_rules! both { ($name:expr, |$w:ident| $body:expr) => { over += row($name, &mut |$w| { let _ = black_box($body); }, &mut |$w| { let _ = black_box($body); }, &mut r, &mut b) as u32; }; }
    // Two calls that do nothing: what the way through the C interface costs here, names looked up and answers copied.
    both!("cosignerFirstId and cosignerLastId", |w| w.ids());
    both!("splitQr, with a vault's name", |w| w.split_qr(&named));
    both!("readOffer", |w| w.read_offer(&qr));
    both!("SessionResponder.init, pinned", |w| { let x = w.respond(&qr, &me, Some(pins.clone())).unwrap(); w.end(x) });
    // `complete` needs a session of its own each time: made whole, the phone's part (vulti-ffi) in both.
    both!("a whole session: init, response, the phone's finish, complete, peerIdentity", |w| {
        let i = SessionInitiator::new(SessionPurpose::Sync, phone.clone()).unwrap();
        let x = w.respond(&i.qr(), &me, None).unwrap();
        let f = i.finish(w.response(x), None).unwrap();
        let s = w.complete(x, &f.finish_message).unwrap(); w.peer(s); w.end(s); w.end(x) });
    both!("openEnrollPart", |w| w.open_part(&key, &own, &sealed[0]));
    both!("enrollCosigner", |w| { let x = w.enroll(6, &public, &open).unwrap(); w.end(x) });
    both!("KeyShare.fromBytes", |w| { let x = w.share_from(&kept).unwrap(); w.end(x) });
    over += row("KeyShare.toBytes", &mut |w| { black_box(w.share_bytes(hr)).unwrap(); }, &mut |w| { black_box(w.share_bytes(hb)).unwrap(); }, &mut r, &mut b) as u32;
    over += row("KeyShare.deviceId, epoch, vaultPublicKey", &mut |w| { black_box(w.share_says(hr)); }, &mut |w| { black_box(w.share_says(hb)); }, &mut r, &mut b) as u32;
    over += row("cosignUnlock", &mut |w| { black_box(w.unlock(hr, &ask, &allowed)).unwrap(); }, &mut |w| { black_box(w.unlock(hb, &ask, &allowed)).unwrap(); }, &mut r, &mut b) as u32;
    let end = |w: &mut dyn Watch| { let i = SessionInitiator::new(SessionPurpose::Sync, phone.clone()).unwrap(); let x = w.respond(&i.qr(), &me, None).unwrap(); let f = i.finish(w.response(x), None).unwrap(); (f.session, w.complete(x, &f.finish_message).unwrap()) };
    let ((pr, sr), (pb, sb)) = (end(&mut r), end(&mut b));
    for (name, n) in [("SecureSession.seal, 300 bytes", 300), ("SecureSession.seal, 60,000 bytes", 60_000)] {
        let m = vec![7; n];
        over += row(name, &mut |w| { black_box(w.seal(sr, &m)).unwrap(); }, &mut |w| { black_box(w.seal(sb, &m)).unwrap(); }, &mut r, &mut b) as u32;
    }
    // Each message opens once: the phone seals one for each, in both.
    for (name, n) in [("SecureSession.open, 300 bytes, with the phone's seal", 300), ("SecureSession.open, 60,000 bytes, with the phone's seal", 60_000)] {
        let m = vec![7; n];
        over += row(name, &mut |w| { let x = pr.seal(m.clone()).unwrap(); black_box(w.open(sr, &x)).unwrap(); }, &mut |w| { let x = pb.seal(m.clone()).unwrap(); black_box(w.open(sb, &x)).unwrap(); }, &mut r, &mut b) as u32;
    }
    both!("newPqIdentitySeed", |w| w.new_pq_seed());
    println!("\n{over} over 1.00");
}

/// How many objects the library can hold at once, and that an ended one gives its place back.
fn held(turns: u64) {
    let (mut b, key) = (C::new(), Part::new());
    let (k, own) = (setup(), key.point());
    let open: Vec<Bytes> = parts(&k, 6, &own).iter().map(|x| b.open_part(&key, &own, x).unwrap()).collect();
    let public = k[0].public_shares().unwrap();
    let first = b.enroll(6, &public, &open).unwrap();
    let kept = b.share_bytes(first).unwrap();
    b.end(first);
    // Made and ended, one after another; and refused ones, which hold nothing.
    for n in 0..turns { let h = b.share_from(&kept).unwrap_or_else(|e| panic!("turn {n}: {e}")); b.end(h); }
    for _ in 0..turns { assert!(b.share_from(&kept[..kept.len() / 2]).is_err()); }
    println!("{turns} shares made and ended, {turns} refused: no place lost");
    // Held, until the library says no.
    let op = b.find("key_share_from_bytes");
    let mut out = [0u8; 64];
    let mut all = vec![];
    let said = loop {
        let got = unsafe { blood_call(op, [kept.as_ptr()].as_ptr(), [kept.len()].as_ptr(), std::ptr::null(), out.as_mut_ptr(), 64) };
        if got != 9 || out[0] != 0 { break got; }
        all.push(u64::from_le_bytes(out[1..9].try_into().unwrap()));
        assert!(all.len() <= 1 << 20);
    };
    println!("{} held at once, then the answer {said}", all.len());
    assert_eq!((all.len(), said), (65_535, -3));
    assert!(all.iter().step_by(4096).all(|h| b.share_bytes(*h).unwrap() == kept));
    b.end(all.pop().unwrap());
    all.push(b.share_from(&kept).expect("one ended, one more fits"));
    for h in all { b.end(h); }
    let h = b.share_from(&kept).unwrap(); b.end(h);
    println!("all of them answer; one ended lets one in; all ended: as at the start");
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args[0] == "speed" { return speed(); }
    if args[0] == "held" { return held(args[1].parse().unwrap()); }
    let rounds: u64 = args[1].parse().unwrap();
    let mut wrong = 0;
    for (name, mut w) in [("rust", Box::new(Rust::default()) as Box<dyn Watch>), ("blood", Box::new(C::new()))] {
        let (mut c, mut twin) = (Count::default(), Rust::default());
        for n in 0..rounds {
            // What a broken copy answers may stop this program's own steps: that counts as wrong too.
            if std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| round(&mut *w, &mut twin, n, &mut c))).is_err() { c.that("a round that stopped", false); }
        }
        let bad: u64 = c.bad.values().sum();
        println!("{name}: {rounds} rounds, {} checks of {} kinds, {bad} wrong", c.good.values().sum::<u64>() + bad, c.good.len());
        for (k, v) in &c.bad { println!("  WRONG {v}: {k}"); }
        if args.len() > 2 { for (k, v) in &c.good { println!("  {v}  {k}"); } }
        wrong += bad;
    }
    std::process::exit((wrong > 0) as i32);
}
