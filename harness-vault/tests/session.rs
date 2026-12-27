//! An unlocked session: records, the change times of a save, pieces of codes,
//! what is sealed for a disk, proofs, retirements and backups.
use sha2::{Digest, Sha256};
use vulti_core::pq_identity::PqIdentity;
use vulti_core::sync::VaultLog;
use vulti_core::vault::Entry;
use vv_vault::run::{run, Tally};
use vv_vault::*;

const ENTRY_AAD: &[u8] = b"vulti/entry/v1";

struct State {
    setup: Setup,
    vaults: Vec<Vault>,
}

fn state(r: &mut Rng) -> State {
    let setup = Setup::new(r);
    let mut vaults: Vec<Vault> = (0..3).map(|_| Vault::create(setup.group(), &setup.k, r)).collect();
    vaults.push(vaults[0].decoy(r));
    State { setup, vaults }
}

fn both(t: &mut Tally, r: &mut Rng, what: &str, blood: impl FnOnce() -> Answer, rust: impl FnOnce(&mut Rng) -> Answer) -> Answer {
    let (mut rb, mut rr) = (r.clone(), r.clone());
    let b = up::with(&mut rb, blood);
    let a = rust(&mut rr);
    t.same(what, &b, &a);
    if a.is_ok() {
        t.must("the same random bytes taken", rb.next() == rr.next());
    }
    r.next();
    t.count(&match &a {
        Ok((true, _)) => format!("{what}_ok"),
        Ok(_) => format!("{what}_no"),
        Err(c) => format!("{what}_e{}", -c),
    });
    a
}

fn res<T>(r: vulti_core::Result<T>, f: impl FnOnce(T) -> Vec<u8>) -> Answer {
    r.map(|v| (true, f(v))).map_err(|e| code(&e))
}

fn opened(r: vulti_core::Result<(Entry, bool)>) -> Answer {
    r.map(|(e, a)| (a, json(&e))).map_err(|e| code(&e))
}

/// Records both sides write from the same random bytes, and both read; and
/// records nobody would write.
#[test]
fn records() {
    run("records", 21, 40_000, state, |st, r, t| {
        let v = r.pick(&st.vaults);
        let e = gen::entry(r);
        let (vj, ej, s) = (v.json(), json(&e), v.secret());
        let locked = both(t, r, "locked_save", || blood::call(13, 0, &[&vj, &ej]), |r| res(v.public.seal_entry(&e, r), |b| b));
        let saved = both(t, r, "save", || blood::with(32, 0, &s, &[], &[], &[&vj, &ej]), |r| res(v.session.seal_entry(&v.public, &e, r), |b| b));
        for sealed in [locked, saved].into_iter().flatten().map(|a| a.1) {
            let rust = opened(v.session.open_record(&sealed));
            t.must("a record opens", rust.is_ok());
            t.same("open_record", &blood::with(30, 0, &s, &[], &[], &[&sealed]), &rust);
        }

        // A record made by hand, sealed to this vault as the core seals.
        let body = if r.one_in(3) { gen::damage(r, &ej) } else { ej };
        let body = String::from_utf8_lossy(&body).into_owned();
        let mut tag = hex::encode(v.tag(body.as_bytes()));
        match r.below(9) {
            0 => tag = tag.to_uppercase(),
            1 => {
                tag.pop();
            }
            2 => tag.truncate(62),
            3 => tag.push_str("00"),
            4 => tag = String::new(),
            5 => tag.replace_range(5..6, "g"),
            6 => tag = hex::encode(st.vaults[1].tag(body.as_bytes())),
            _ => {}
        }
        let auth = if r.one_in(4) { serde_json::Value::Null } else { tag.into() };
        let mut plain = serde_json::to_vec(&serde_json::json!({ "body": body, "auth": auth })).unwrap();
        match r.below(8) {
            0 => plain = serde_json::to_vec(&serde_json::json!({ "body": body })).unwrap(),
            1 => plain = serde_json::to_vec(&serde_json::json!([body, auth])).unwrap(),
            2 => plain = gen::damage(r, &plain),
            3 => plain = gen::reshape(r, &plain),
            _ => {}
        }
        let aad: &[u8] = if r.one_in(12) { b"vulti/backup/v1" } else { ENTRY_AAD };
        let to = if r.one_in(12) { r.pick(&st.vaults) } else { v };
        let mut sealed = to.forge(&plain, aad, r);
        match r.below(12) {
            0 => {
                let at = r.below(sealed.len() as u64) as usize;
                sealed[at] ^= 1 << r.below(8);
            }
            1 => sealed.truncate(r.below(sealed.len() as u64) as usize),
            2 => sealed.push(0),
            3 => sealed[1] = r.next() as u8 % 8,
            _ => {}
        }
        let rust = opened(v.session.open_record(&sealed));
        t.count(&match &rust {
            Ok((a, _)) => format!("by_hand_opens_{}", if *a { "authenticated" } else { "proposal" }),
            Err(c) => format!("by_hand_e{}", -c),
        });
        t.same("open_record, by hand", &blood::with(30, 0, &s, &[], &[], &[&sealed]), &rust);
        t.same("open_record_cached", &blood::with(31, 0, &s, &[], &[], &[&sealed]), &rust);
        t.same("open_entry", &blood::with(47, 0, &s, &[], &[], &[&sealed]), &res(v.session.open_entry(&sealed), |e| json(&e)));
    });
}

/// A save after the session has read a log: its fields are stamped against
/// the newest version read. The log is read by the real `reconcile`; Blood
/// reads the records left in it.
#[test]
fn saves_after_reading() {
    run("saves_after_reading", 22, 8_000, state, |st, r, t| {
        // A session of its own: what it has read is this case's.
        let own = Vault::create(st.setup.group(), &st.setup.k, r);
        let mut log = VaultLog::default();
        let first = gen::entry(r);
        let mut versions = vec![Entry { deleted: false, ..first.clone() }];
        for _ in 0..r.below(4) {
            let e = gen::edited(r, r.clone().pick(&versions));
            versions.push(e);
        }
        if r.one_in(2) {
            versions.push(gen::entry(r));
        }
        // Two with one date: which one Rust takes hangs on its hash map.
        let mut dates = std::collections::BTreeSet::new();
        for e in &mut versions {
            e.totp = e.totp.take().filter(|t| t.piece == 0);
            while !dates.insert(e.updated_at) {
                e.updated_at = e.updated_at.wrapping_add(7);
            }
        }
        for e in &versions {
            let b = if r.one_in(5) { own.public.seal_entry(e, r) } else { own.session.seal_entry(&own.public, e, r) };
            log.add(&b.unwrap());
        }
        // Until it writes nothing more: then every record in it has been read.
        // One in two is left as it was: only there do several versions of an
        // entry stay, for `stamped` to pick the newest of.
        let folded = r.one_in(2);
        t.count(if folded { "reconciled" } else { "not_reconciled" });
        if !folded {
            // Read once, through a copy that is thrown away: the session has
            // then opened every record of `log`, which keeps them all.
            let mut copy: VaultLog = serde_json::from_value(serde_json::to_value(&log).unwrap()).unwrap();
            let _ = own.session.reconcile(&own.public, &mut copy, gen::NOW, r);
        }
        let mut last = String::new();
        for _ in 0..if folded { 4 } else { 0 } {
            let _ = own.session.reconcile(&own.public, &mut log, gen::NOW, r);
            let now = serde_json::to_string(&log).unwrap();
            if now == last {
                break;
            }
            last = now;
        }
        let left: Vec<Vec<u8>> = serde_json::to_value(&log).unwrap()["records"]
            .as_object()
            .unwrap()
            .values()
            .map(|b| hex::decode(b.as_str().unwrap()).unwrap())
            .collect();
        let known: Vec<(Entry, bool)> = left.iter().filter_map(|b| own.session.open_record(b).ok()).collect();
        let (next, id_known) = match known.first() {
            Some((e, _)) if !r.one_in(8) => (gen::edited(r, e), true),
            _ => (gen::edited(r, &first), false),
        };
        t.count(if id_known { "of_an_entry_read" } else { "of_another" });
        // A date two versions share cannot be told apart: left out.
        let mut at: Vec<u64> = known.iter().filter(|(e, a)| *a && e.id == next.id).map(|(e, _)| e.updated_at).collect();
        at.sort_unstable();
        if at.windows(2).any(|w| w[0] == w[1] && w[1] == *at.last().unwrap()) {
            t.count("left_out_same_date");
            return;
        }
        // Blood reads records the log no longer has too, and forgets them.
        let gone: Vec<Vec<u8>> = (0..r.below(3)).map(|_| own.session.seal_entry(&own.public, &Entry { updated_at: u64::MAX, ..gen::edited(r, &next) }, r)).filter_map(Result::ok).collect();
        let mut read = left.clone();
        for g in gone {
            let at = r.below(read.len() as u64 + 1) as usize;
            read.insert(at, g);
        }
        let live: Vec<u8> = left.iter().flat_map(|b| Sha256::digest(b).to_vec()).collect();
        if live.is_empty() {
            return;
        }
        let kept = pieces(&read);
        let (vj, nj, s) = (own.json(), json(&next), own.secret());
        let _ = both(t, r, "save", || blood::with(32, 0, &s, &kept, &live, &[&vj, &nj]), |r| res(own.session.seal_entry(&own.public, &next, r), |b| b));
        // A record read before is not opened again.
        let one = r.pick(&left).clone();
        t.same("read again", &blood::with(31, 0, &s, &kept, &live, &[&one]), &opened(own.session.open_record(&one)));
        // The cache holds each record of the log that opens, once: not those
        // that are gone, and none again for being read again.
        t.same("remembered", &blood::with(49, 0, &s, &kept, &live, &[&one]), &res(own.session.open_record(&one), |_| (known.len() as u64).to_be_bytes().to_vec()));
        if at.len() > 1 {
            t.count("several_versions_read");
        }
        let newest = known.iter().filter(|(e, a)| *a && e.id == next.id).max_by_key(|(e, _)| e.updated_at).map(|(e, _)| e);
        t.count(if newest.is_some() { "stamped_against_one" } else { "stamped_against_none" });
        t.same("stamped", &blood::with(48, 0, &s, &kept, &live, &[&nj]), &yes(json(&vulti_core::merge::stamped(&next, newest))));
    });
}

/// Two or three authenticated versions of an entry with ONE `updated_at`:
/// which one a save is stamped against hangs on the order of the Rust
/// session's hash map (reports/crypto/vault/stamp_tie.rs). What must hold:
/// Rust's save is stamped against one of them, and Blood's against the one it
/// read last, by the core's own `merge::stamped`.
#[test]
fn versions_of_one_date() {
    run("versions_of_one_date", 27, 4_000, state, |st, r, t| {
        let own = Vault::create(st.setup.group(), &st.setup.k, r);
        let first = Entry { deleted: false, totp: None, ..gen::entry(r) };
        let mut versions = vec![first.clone()];
        for _ in 0..1 + r.below(2) {
            versions.push(Entry { deleted: false, totp: None, id: first.id.clone(), updated_at: first.updated_at, ..gen::edited(r, &first) });
        }
        let mut log = VaultLog::default();
        let mut sealed = vec![];
        for e in &versions {
            let Ok(b) = own.session.seal_entry(&own.public, e, r) else { return };
            log.add(&b);
            sealed.push(b);
        }
        // Read by both; through a copy, so that the log keeps them all.
        let _ = own.session.reconcile(&own.public, &mut log, gen::NOW, r);
        let read: Vec<Entry> = sealed.iter().map(|b| own.session.open_record(b).unwrap().0).collect();
        let next = Entry { id: first.id.clone(), totp: None, ..gen::edited(r, r.clone().pick(&read)) };
        let could: Vec<Vec<u8>> = read.iter().map(|e| json(&vulti_core::merge::stamped(&next, Some(e)))).collect();
        t.count(if could.iter().all(|c| *c == could[0]) { "no_matter_which" } else { "it_matters" });
        let (nj, s) = (json(&next), own.secret());
        t.same("stamped against the one read last", &blood::with(48, 0, &s, &pieces(&sealed), &[], &[&nj]), &yes(could.last().unwrap().clone()));
        let Ok(b) = own.session.seal_entry(&own.public, &next, r) else { return };
        let rust = json(&own.session.open_record(&b).unwrap().0);
        let sealed_as = |c: &Vec<u8>| {
            let mut e = vulti_core::merge::compact(serde_json::from_slice(c).unwrap());
            if e.deleted {
                (e.password_history, e.login_url) = (vec![], None);
            }
            json(&e)
        };
        t.must("Rust stamps against one of them", could.iter().any(|c| sealed_as(c) == rust));
        t.count(if sealed_as(could.last().unwrap()) == rust { "as_blood" } else { "not_as_blood" });
    });
}

#[test]
fn pieces_of_codes() {
    run("pieces_of_codes", 23, 60_000, state, |st, r, t| {
        let v = r.pick(&st.vaults);
        let all: Vec<Entry> = (0..r.below(5)).map(|_| gen::entry(r)).collect();
        let (b, s) = (entries(&all), v.secret());
        let me = if r.one_in(4) { r.next() as u8 } else { r.below(17) as u8 };
        let rust = v.session.code_pieces(&all, me);
        t.count(if rust.is_ok() { "quick_ok" } else { "quick_refused" });
        if let Ok(out) = &rust {
            t.add("pieces_made", out.iter().filter(|e| e.totp.as_ref().is_some_and(|t| t.piece == me && !t.alone)).count() as u64);
        }
        t.same("code_pieces", &blood::with(34, me as u64, &s, &[], &[], &[&b]), &res(rust, |out| entries(&out)));
        let rust = v.session.cosigner_pieces(&all, me);
        if let Ok(out) = &rust {
            t.add("cosigner_pieces_made", out.len() as u64);
        }
        t.same(
            "cosigner_pieces",
            &blood::with(35, me as u64, &s, &[], &[], &[&b]),
            &res(rust, |out| pieces(out.iter().flat_map(|(id, t)| [id.clone().into_bytes(), serde_json::to_vec(t).unwrap()]))),
        );
    });
}

#[test]
fn this_disk_and_proofs() {
    run("this_disk_and_proofs", 24, 60_000, state, |st, r, t| {
        let v = r.pick(&st.vaults);
        let s = v.secret();
        let n = r.below(40) as usize;
        let label = r.bytes(n);
        let n = if r.one_in(10) { r.below(5000) } else { r.below(80) } as usize;
        let plain = r.bytes(n);
        let sealed = both(t, r, "seal_local", || blood::with(38, 0, &s, &[], &[], &[&label, &plain]), |r| yes(v.session.seal_local(&label, &plain, r)));
        let mut sealed = sealed.unwrap().1;
        let mut under = label.clone();
        match r.below(8) {
            0 => {
                let at = r.below(sealed.len() as u64) as usize;
                sealed[at] ^= 1 << r.below(8);
            }
            1 => sealed.truncate(r.below(42) as usize),
            2 => sealed.push(0),
            3 => under.push(0),
            _ => {}
        }
        let w = if r.one_in(8) { r.pick(&st.vaults) } else { v };
        let rust = res(w.session.open_local(&under, &sealed), |b| b);
        t.count(if rust.is_ok() { "open_local_ok" } else { "open_local_refused" });
        t.same("open_local", &blood::with(39, 0, &w.secret(), &[], &[], &[&under, &sealed]), &rust);

        let proof = v.session.cosign_proof(&plain).to_vec();
        t.same("cosign_proof", &blood::with(40, 0, &s, &[], &[], &[&plain]), &yes(proof.clone()));
        let mut p = proof;
        match r.below(5) {
            0 => p[r.clone().below(32) as usize] ^= 1 << r.below(8),
            1 => p.truncate(r.below(32) as usize),
            2 => p.push(0),
            _ => {}
        }
        let ok = w.session.cosign_proof_ok(&plain, &p);
        t.count(if ok { "proof_ok" } else { "proof_refused" });
        t.same("cosign_proof_ok", &blood::with(41, 0, &w.secret(), &[], &[], &[&plain, &p]), &flag(ok));
        // `derived_key` is private: from the source.
        let key = Sha256::new().chain_update(&label).chain_update(v.keys.author()).finalize().to_vec();
        t.same("derived_key", &blood::with(46, 0, &s, &[], &[], &[&label]), &yes(key));
    });
}

/// `sign_retirement` through the real `reconcile`, which signs the ids of
/// what it retires with the first 32 random bytes it draws; and alone.
#[test]
fn retirements() {
    use p384::ecdsa::signature::Signer;
    run("retirements", 25, 1_500, state, |st, r, t| {
        let v = r.pick(&st.vaults);
        let s = v.secret();
        let mut log = VaultLog::default();
        for i in 0..1 + r.below(3) {
            // Bytes that open as nothing: dropped, so retired.
            let mut junk = v.forge(b"{}", ENTRY_AAD, r);
            junk.push(i as u8);
            log.add(&junk);
        }
        let mut rr = r.clone();
        v.session.reconcile(&v.public, &mut log, 1, &mut rr).unwrap();
        let j = serde_json::to_value(&log).unwrap();
        let batch = j["batches"].as_object().unwrap().values().next().expect("a batch").clone();
        let ids: Vec<&str> = batch["ids"].as_array().unwrap().iter().map(|i| i.as_str().unwrap()).collect();
        let mut message = b"vulti/retire-batch/v3".to_vec();
        message.extend((ids.len() as u32).to_be_bytes());
        for id in ids {
            message.extend((id.len() as u32).to_be_bytes());
            message.extend(id.as_bytes());
        }
        let mut rb = r.clone();
        let b = up::with(&mut rb, || blood::with(42, 0, &s, &[], &[], &[&message]));
        let want = (|| {
            let ec = p384::ecdsa::Signature::from_der(&hex::decode(batch["ec"].as_str()?).ok()?).ok()?;
            Some([&ec.to_bytes()[..], &hex::decode(batch["pq"].as_str()?).ok()?].concat())
        })();
        t.same("the signatures of a batch", &b, &yes(want.unwrap()));
        t.must("the same random bytes taken", rb.next() == rr.next());

        // Any message, by the crates vault.rs signs with.
        let n = r.below(300) as usize;
        let message = r.bytes(n);
        let (mut rb, mut rr) = (r.clone(), r.clone());
        let b = up::with(&mut rb, || blood::with(42, 0, &s, &[], &[], &[&message]));
        let ec: p384::ecdsa::Signature = p384::ecdsa::SigningKey::from_slice(&v.keys.0[176..224]).unwrap().sign(&message);
        let pq = PqIdentity::from_seed(v.keys.0[224..256].try_into().unwrap()).sign_in(b"vulti/retire/v3", &message, &mut rr).unwrap();
        t.same("sign_retirement", &b, &yes([&ec.to_bytes()[..], &pq[..]].concat()));
    });
}

/// `seal_authored` and `open_authored`, through a real backup's header.
#[test]
fn authored() {
    run("authored", 26, 10_000, state, |st, r, t| {
        let v = r.pick(&st.vaults);
        let s = v.secret();
        let mut rr = r.clone();
        let head = v.session.backup_header(&v.public, &v.group, &VaultLog::default(), &[], r.one_in(2), gen::clock(r), &mut rr).unwrap();
        // MAGIC 8, version 4, header length 8, then the public part's length.
        let n = u32::from_be_bytes(head[16..20].try_into().unwrap()) as usize;
        let (_, sealed) = head[20..].split_at(n);
        let aad = [&b"vulti/backup/v1VULTIBAK"[..], &2u32.to_be_bytes(), &head[20..20 + n]].concat();
        let b = blood::with(45, 0, &s, &[], &[], &[sealed, &aad]);
        t.must("blood opens a backup's header", b.is_ok());
        let Ok((_, body)) = b else { return };
        t.must("its body is the header's", serde_json::from_slice::<serde_json::Value>(&body).is_ok_and(|b| b["vault"]["entry3"] == v.public.entry3.as_str()));
        // And seals it again, byte for byte, from the same random bytes.
        let bytes = head[20 + n..].to_vec();
        let mut rb = rr.clone();
        let again = v.session.backup_header(&v.public, &v.group, &VaultLog::default(), &[], true, 9, &mut rr).unwrap();
        let m = u32::from_be_bytes(again[16..20].try_into().unwrap()) as usize;
        let aad2 = [&b"vulti/backup/v1VULTIBAK"[..], &2u32.to_be_bytes(), &again[20..20 + m]].concat();
        let body2 = blood::with(45, 0, &s, &[], &[], &[&again[20 + m..], &aad2]).unwrap().1;
        let b = up::with(&mut rb, || blood::with(44, 0, &s, &[], &[], &[&v.json(), &body2, &aad2]));
        t.same("seal_authored", &b, &yes(again[20 + m..].to_vec()));
        t.must("the same random bytes taken", rb.next() == rr.next());

        // Changed, of another vault, a record's: both refuse or neither.
        let mut bad = head.clone();
        let w = if r.one_in(4) { r.pick(&st.vaults) } else { v };
        match r.below(4) {
            0 => {
                let at = 20 + n + r.below(bytes.len() as u64) as usize;
                bad[at] ^= 1 << r.below(8);
            }
            1 => {
                // A body with no tag, or a wrong one.
                let auth = if r.one_in(2) { serde_json::Value::Null } else { hex::encode(r.bytes(32)).into() };
                let plain = serde_json::to_vec(&serde_json::json!({ "body": String::from_utf8(body).unwrap(), "auth": auth })).unwrap();
                bad.truncate(20 + n);
                bad.extend(v.forge(&plain, &aad, r));
            }
            _ => {}
        }
        // The header's length is in the preamble; keep it true.
        let len = (4 + bad[20..].len()) as u64;
        bad[..20].copy_from_slice(&head[..20]);
        let old = u32::from_be_bytes(head[12..16].try_into().unwrap()) as u64;
        t.must("the preamble is read as it is written", old == (4 + head[20..].len()) as u64);
        bad[12..16].copy_from_slice(&(len as u32).to_be_bytes());
        let rust = w.session.open_backup(&w.public, &bad).is_ok();
        let b = blood::with(45, 0, &w.secret(), &[], &[], &[&bad[20 + n..], &aad]);
        t.count(if rust { "authored_opens" } else { "authored_refused" });
        t.must("opened or refused alike", b.is_ok() == rust);
    });
}
