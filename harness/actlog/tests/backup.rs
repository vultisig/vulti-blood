//! blood/actlog against vulti-core's backup.rs. What Blood leaves to its
//! caller (vault.rs's seal_authored and open_authored, private there) is done
//! here with the vault's own keys (lib.rs, `Vault`); when it is done, the
//! heads must be the same bytes, and each side reads what the other wrote.

use va_actlog::gen::*;
use va_actlog::run::run;
use va_actlog::*;
use vulti_core::backup::{self, Backup, BackupBlob, PREAMBLE_LEN};
use vulti_core::blob::{blob_id, MAX_BLOB};
use vulti_core::seal3;
use vulti_core::sync::VaultLog;
use vulti_core::vault::VaultPublic;
use vulti_core::Error;

fn cut(mut b: &[u8]) -> Vec<Vec<u8>> {
    let mut out = vec![];
    while !b.is_empty() {
        let n = u32::from_be_bytes(b[..4].try_into().unwrap()) as usize;
        out.push(b[4..4 + n].to_vec());
        b = &b[4 + n..];
    }
    out
}

fn le(n: usize) -> Vec<u8> {
    (n as u64).to_le_bytes().to_vec()
}

fn answer<T>(r: Result<T, Error>, f: impl FnOnce(T) -> Vec<u8>) -> Answer {
    r.map(|x| (true, f(x))).map_err(|e| code(&e))
}

fn tag(author: &[u8; 32], body: &[u8]) -> String {
    use hmac::{Hmac, KeyInit, Mac};
    let mut mac = Hmac::<sha2::Sha256>::new_from_slice(author).unwrap();
    mac.update(body);
    hex::encode(mac.finalize().into_bytes())
}

/// vault.rs's `seal_authored`, TRANSCRIBED: a JSON `Record` of the body and
/// its tag, sealed to the entry key.
fn seal_authored(v: &Vault, body: &str, aad: &[u8], rng: &mut Rng) -> Vec<u8> {
    let record = format!(
        "{{\"body\":{},\"auth\":\"{}\"}}",
        serde_json::to_string(body).unwrap(),
        tag(&v.author, body.as_bytes())
    );
    seal3::seal(&v.to, record.as_bytes(), aad, rng).unwrap()
}

/// vault.rs's `open_authored`, transcribed.
fn open_authored(v: &Vault, sealed: &[u8], aad: &[u8]) -> Option<String> {
    let json = v.open_sealed(sealed, aad).ok()?;
    let record: serde_json::Value = serde_json::from_slice(&json).ok()?;
    let body = record["body"].as_str()?;
    (record["auth"].as_str()? == tag(&v.author, body.as_bytes())).then(|| body.to_owned())
}

/// open_backup with Blood's parts, in Rust's order. `owned`: `owns(vault)`.
fn blood_open(v: &Vault, vault: &VaultPublic, owned: bool, head: &[u8]) -> Answer {
    let p = cut(&blood::call(22, 0, 0, head, &[], &[], &[])?.1);
    if !owned {
        return Err(OTHER_VAULT);
    }
    let body = open_authored(v, &p[1], &p[2]).ok_or(OTHER_VAULT)?;
    blood::call(26, 0, 0, body.as_bytes(), &serde_json::to_vec(vault).unwrap(), &[], &[])
}

fn opened(b: Backup) -> Vec<u8> {
    pieces([
        b.created_at.to_le_bytes().to_vec(),
        serde_json::to_vec(&b.log).unwrap(),
        vec![b.with_files as u8],
        serde_json::to_vec(&b.blobs).unwrap(),
        b.blob_bytes().to_le_bytes().to_vec(),
    ])
}

fn hex_id(r: &mut Rng) -> String {
    hex::encode(r.bytes(32))
}

/// A vault log: records by their hash, retirements and their batches; now and
/// then with names and values no log has.
fn log_json(r: &mut Rng) -> serde_json::Value {
    let odd = r.one_in(4);
    let word = |r: &mut Rng| if odd && r.one_in(3) { text(r) } else { hex_id(r) };
    let some = |r: &mut Rng| if r.one_in(50) { r.below(200) } else { r.below(5) };
    let mut records = serde_json::Map::new();
    for _ in 0..some(r) {
        let n = r.below(300) as usize;
        let sealed = r.bytes(n);
        records.insert(if odd { word(r) } else { blob_id(&sealed) }, hex::encode(sealed).into());
    }
    let (mut retired, mut batches) = (serde_json::Map::new(), serde_json::Map::new());
    for _ in 0..some(r) {
        let id = word(r);
        for _ in 0..r.below(3) {
            retired.insert(word(r), format!("b:{id}").into());
        }
        let ids: Vec<String> = (0..r.below(4)).map(|_| word(r)).collect();
        batches.insert(id, serde_json::json!({"ids": ids, "ec": word(r), "pq": word(r)}));
    }
    let mut log = serde_json::json!({"records": records, "retired": retired});
    if !batches.is_empty() || r.one_in(4) {
        log["batches"] = batches.into();
    }
    log
}

fn blobs(r: &mut Rng) -> Vec<BackupBlob> {
    let mut all: Vec<BackupBlob> = (0..r.below(5)).map(|_| BackupBlob { id: hex_id(r), size: 1 + r.below(MAX_BLOB as u64) }).collect();
    if !all.is_empty() && r.one_in(4) {
        let again = r.pick(&all).clone();
        let at = r.below(all.len() as u64) as usize;
        match r.below(7) {
            0 => all[at].size = 0,
            1 => all[at].size = MAX_BLOB as u64 + r.below(2),
            2 => all[at].size = u64::MAX,
            3 => all[at].id = all[at].id.to_uppercase(),
            4 => {
                all[at].id.pop();
            }
            5 => all[at].id = text(r),
            _ => all.push(again),
        }
    }
    all
}

struct State {
    vaults: Vec<Vault>,
}

fn state(r: &mut Rng) -> State {
    let a = Vault::new(r);
    let b = Vault::new(r);
    let d = a.decoy(r);
    State { vaults: vec![a, b, d] }
}

/// backup_header by Rust and by Blood with the harness's seal, from the same
/// random bytes: the same bytes, so each side opens the other's (both do,
/// and are compared), or the same refusal. Then opened for another vault, by
/// another vault, changed, cut and lengthened.
#[test]
fn round_trips() {
    run("round trips", 21, 50_000, state, |s, r, t| {
        let i = r.below(3) as usize;
        let v = &s.vaults[i];
        let other = &s.vaults[(i + 1) % 3];
        // The vault handed in: this one, another, or this one with members
        // changed that `owns` does not look at.
        let mut vault = v.public.clone();
        let mut owned = true;
        match r.below(12) {
            0 => {
                vault = other.public.clone();
                owned = false;
            }
            1 => vault.wrapped_m = text(r),
            2 => vault.wrapped_m = vault.wrapped_m.to_uppercase(),
            3 => vault.wrapped_m = "ab".repeat(r.below(2200) as usize),
            4 => vault.entry3 = vault.entry3.to_uppercase(),
            _ => {}
        }
        let json = log_json(r);
        let log: VaultLog = serde_json::from_value(json.clone()).unwrap();
        let list = blobs(r);
        let (with_files, now) = (r.one_in(2), clock(r));
        let mut mine = r.clone();
        let rust = v.session.backup_header(&vault, &v.group, &log, &list, with_files, now, r);
        let mut plain = 0;
        let blood = (|| -> Answer {
            if !owned {
                return Err(OTHER_VAULT);
            }
            let sec1: Vec<u8> = {
                use p384::elliptic_curve::sec1::ToSec1Point;
                v.group.to_sec1_point(mine.clone().one_in(2)).as_bytes().to_vec()
            };
            let p = blood::call(
                24, now, with_files as u64, &serde_json::to_vec(&vault).unwrap(), &sec1, &serde_json::to_vec(&json).unwrap(),
                &serde_json::to_vec(&list).unwrap(),
            )?;
            let p = cut(&p.1);
            plain = p[0].len();
            let sealed = seal_authored(v, std::str::from_utf8(&p[0]).unwrap(), &p[2], &mut mine);
            blood::call(25, 0, 0, &p[1], &sealed, &[], &[])
        })();
        t.add("header bytes", plain as u64);
        t.count(&match &rust {
            Ok(_) => "written".to_string(),
            Err(e) => format!("not written: {}", code(e)),
        });
        let rust = answer(rust, |h| h);
        t.same("backup_header", &blood, &rust);
        let Ok((_, head)) = rust else { return };

        // Rust reads what is Blood's as well as Rust's (they are the same);
        // Blood reads it.
        let good = answer(v.session.open_backup(&vault, &head), opened);
        t.must("it opens", good.is_ok());
        t.same("open_backup", &blood_open(v, &vault, true, &head), &good);
        let wrote = [
            now.to_le_bytes().to_vec(), serde_json::to_vec(&log).unwrap(), vec![with_files as u8], serde_json::to_vec(&list).unwrap(),
            list.iter().map(|b| b.size).sum::<u64>().to_le_bytes().to_vec(),
        ];
        t.must("what was written is read", good == Ok((true, pieces(wrote))));
        let public = |h: &[u8]| answer(backup::backup_public(h), |p| serde_json::to_vec(&p).unwrap());
        t.same("backup_public", &blood::call(23, 0, 0, &head, &[], &[], &[]), &public(&head));

        // By another vault's session, or for another vault.
        let (who, for_whom, owned) = match r.below(3) {
            0 => (other, &other.public, true),
            1 => (v, &other.public, false),
            _ => (other, &vault, false),
        };
        let rust = answer(who.session.open_backup(for_whom, &head), opened);
        t.must("another vault", rust == Err(OTHER_VAULT));
        t.same("another vault", &blood_open(who, for_whom, owned, &head), &rust);

        // Changed.
        let mut bad = head.clone();
        let at = |r: &mut Rng, n: usize| r.below(n as u64) as usize;
        match r.below(8) {
            0 => {
                let n = at(r, bad.len());
                bad.truncate(n);
            }
            1 => bad.push(r.next() as u8),
            2 => {
                let i = at(r, 20);
                bad[i] ^= 1 << r.below(8);
            }
            3 => bad[11] = r.below(5) as u8,
            4 => {
                // A public part of another length, the head's as it was.
                let n = r.below(300) as u32;
                bad[16..20].copy_from_slice(&n.to_be_bytes());
            }
            5 => {
                let i = PREAMBLE_LEN + at(r, 500);
                bad[i] ^= 0x20;
            }
            _ => {
                let i = at(r, bad.len());
                bad[i] ^= 1 << r.below(8);
            }
        }
        let rust = answer(v.session.open_backup(&vault, &bad), opened);
        t.count(&match &rust {
            Ok(_) => "changed: opens".to_string(),
            Err(e) => format!("changed: {e}"),
        });
        t.same("changed", &blood_open(v, &vault, true, &bad), &rust);
        t.same("its public part", &blood::call(23, 0, 0, &bad, &[], &[], &[]), &public(&bad));
        t.same("its split", &blood::call(27, 0, 0, &bad, &[], &[], &[]), &answer(backup::split(&bad), |(h, _)| le(h.len())));
    });
}

/// The header's JSON, damaged and then sealed as the vault itself would: only
/// Blood's reading of it is between the two sides.
#[test]
fn damaged_headers() {
    run("damaged headers", 22, 100_000, state, |s, r, t| {
        let (v, other) = (&s.vaults[0], &s.vaults[1]);
        let mut inside = v.public.clone();
        match r.below(10) {
            0 => inside = other.public.clone(),
            1 => inside.wrapped_m = text(r),
            2 => inside.retire_ec = other.public.retire_ec,
            3 => inside.retire_pq = other.public.retire_pq.clone(),
            4 => inside.entry3 = inside.entry3.to_uppercase(),
            _ => {}
        }
        // Short members, so that damage lands on the structure often.
        let long = r.one_in(4);
        let (mut vault, session) = (v.public.clone(), &v.session);
        if !long {
            vault.retire_pq = "00".into();
            inside.retire_pq = if inside.retire_pq == v.public.retire_pq { "00".into() } else { "01".into() };
        }
        let mut whole = serde_json::json!({
            "created_at": clock(r), "vault": inside, "log": log_json(r), "with_files": r.one_in(2), "blobs": blobs(r),
        });
        if r.one_in(3) {
            whole["later"] = serde_json::json!({"a": [1.5, null, text(r)]});
            whole["vault"]["later"] = 1.into();
            whole["log"]["mended"] = true.into();
        }
        if r.one_in(8) {
            // serde takes a struct as an array too.
            let m = &whole["vault"];
            whole["vault"] = serde_json::json!([m["entry3"], m["wrapped_m"], m["retire_ec"], m["retire_pq"]]);
        }
        let mut body = if r.one_in(3) { serde_json::to_vec_pretty(&whole) } else { serde_json::to_vec(&whole) }.unwrap();
        if !r.one_in(5) {
            // Keep the damage out of the 2,468 digits of the entry key: they
            // are only compared.
            let from = body.windows(1000).position(|w| w.iter().all(u8::is_ascii_hexdigit)).unwrap_or(0);
            let to = from + body[from..].iter().position(|b| !b.is_ascii_hexdigit()).unwrap_or(0);
            let tail = damage(r, &body[to..]);
            let front = if r.one_in(3) { damage(r, &body[..from]) } else { body[..from].to_vec() };
            body = [&front, &body[from..to], &tail].concat();
        }
        let body = String::from_utf8_lossy(&body).into_owned();
        let public = serde_json::to_vec(&backup::BackupPublic::of(&vault, &v.group).unwrap()).unwrap();
        let aad = [b"vulti/backup/v1VULTIBAK\x00\x00\x00\x02", &public[..]].concat();
        let sealed = seal_authored(v, &body, &aad, r);
        let Ok((_, head)) = blood::call(25, 0, 0, &public, &sealed, &[], &[]) else {
            t.fail("frame", "refused".into());
            return;
        };
        let rust = answer(session.open_backup(&vault, &head), opened);
        t.count(&match &rust {
            Ok(_) => "opens".to_string(),
            Err(e) => format!("{e}"),
        });
        t.same("open_backup", &blood_open(v, &vault, true, &head), &rust);
    });
}

/// Heads whose public part is damaged JSON, bytes that are no UTF-8 among
/// them, and whose key is damaged DER.
#[test]
fn damaged_publics() {
    run("damaged publics", 23, 200_000, |r| Vault::new(r), |v, r, t| {
        let mut json = serde_json::to_vec(&backup::BackupPublic::of(&v.public, &v.group).unwrap()).unwrap();
        // {"p3":"<240 digits>","wrapped_m":"..."}
        let mut der = hex::decode(&json[7..247]).unwrap();
        let kind = r.below(6);
        match kind {
            0 | 1 => {
                match r.below(6) {
                    0 => {
                        let at = r.below(24) as usize;
                        der[at] = r.next() as u8;
                    }
                    1 => {
                        // The other forms of a point, and none.
                        use p384::elliptic_curve::sec1::ToSec1Point;
                        let p = v.group.to_sec1_point(true).as_bytes().to_vec();
                        der = hex::decode("3046301006072A8648CE3D020106052B81040022033200").unwrap();
                        der.extend(&p);
                        der[23] = *r.pick(&[2, 3, 4, 5, 6, 0]);
                        if r.one_in(3) {
                            let x = r.bytes(48);
                            der[24..].copy_from_slice(&x);
                        }
                    }
                    2 => {
                        // The curve point at infinity.
                        der = hex::decode("3015301006072A8648CE3D020106052B810400220301").unwrap();
                        der.extend([0, 0]);
                        der[21] = 2;
                    }
                    3 => der.push(0),
                    4 => {
                        // Lengths in more bytes than they need.
                        der = [&[0x30, 0x81, 0x76][..], &der[2..]].concat();
                    }
                    _ => {
                        let at = r.below(der.len() as u64) as usize;
                        der[at] ^= 1 << r.below(8);
                    }
                }
                let digits = if r.one_in(2) { hex::encode(&der) } else { hex::encode_upper(&der) };
                json.splice(7..247, digits.bytes());
            }
            2 => {
                // A member serde does not know, with any bytes in it.
                let more: Vec<u8> = (0..r.below(8))
                    .flat_map(|_| match r.below(8) {
                        0 => b"\\ud83d".to_vec(),
                        1 => b"\\ude00".to_vec(),
                        2 => b"\\".to_vec(),
                        3 => b"\\\\".to_vec(),
                        4 => "é😀".as_bytes().to_vec(),
                        5 => vec![r.next() as u8],
                        _ => vec![0x80 | r.next() as u8],
                    })
                    .collect();
                let at = *r.pick(&[1, json.len() - 1]);
                let member = if r.one_in(4) {
                    [b"\"".as_slice(), &more, b"\":0"].concat()
                } else {
                    [b"\"x\":\"".as_slice(), &more, b"\""].concat()
                };
                let member = if at == 1 { [&member[..], b","].concat() } else { [b",", &member[..]].concat() };
                json.splice(at..at, member);
            }
            _ => json = damage(r, &json),
        }
        let sealed = r.bytes(64 + r.clone().below(20) as usize);
        let mut head = [b"VULTIBAK\x00\x00\x00\x02".as_slice(), &((4 + json.len() + sealed.len()) as u32).to_be_bytes()].concat();
        head.extend((json.len() as u32).to_be_bytes());
        head.extend(&json);
        head.extend(&sealed);
        let rust = answer(backup::backup_public(&head), |p| serde_json::to_vec(&p).unwrap());
        t.count(match (kind, rust.is_ok(), std::str::from_utf8(&json).is_ok()) {
            (0 | 1, true, _) => "key taken",
            (0 | 1, false, _) => "key refused",
            (_, true, true) => "taken",
            (_, true, false) => "taken, not UTF-8",
            (_, false, _) => "refused",
        });
        t.same("backup_public", &blood::call(23, 0, 0, &head, &[], &[], &[]), &rust);
    });
}

/// header_len of every sort of preamble, `frame`'s lengths at their limits,
/// split and read_blobs of files whole, cut, with more in them, and of lists
/// that do not fit them.
#[test]
fn files() {
    run("files", 24, 100_000, |_| (), |_, r, t| {
        let len = match r.below(6) {
            0 => 60 + r.below(8),
            1 => (256 << 20) + 4096 + r.below(8),
            2 => r.next() & 0xffff_ffff,
            _ => 64 + r.below(100),
        } as u32;
        let mut p = [b"VULTIBAK\x00\x00\x00\x02".as_slice(), &len.to_be_bytes()].concat();
        if r.one_in(5) {
            let at = r.below(12) as usize;
            p[at] ^= 1 << r.below(8);
        }
        if r.one_in(5) {
            p.truncate(r.below(17) as usize);
        }
        t.same("header_len", &blood::call(20, 0, 0, &p, &[], &[], &[]), &answer(backup::header_len(&p), le));

        let parts: Vec<Vec<u8>> = (0..r.below(5)).map(|_| { let n = 1 + r.below(200) as usize; r.bytes(n) }).collect();
        let mut list: Vec<BackupBlob> = parts.iter().map(|b| BackupBlob { id: blob_id(b), size: b.len() as u64 }).collect();
        let mut rest = parts.concat();
        match r.below(8) {
            0 => rest.push(0),
            1 => {
                rest.pop();
            }
            2 if !rest.is_empty() => {
                let at = r.below(rest.len() as u64) as usize;
                rest[at] ^= 1;
            }
            3 if !list.is_empty() => {
                let at = r.below(list.len() as u64) as usize;
                list[at].size = *r.pick(&[0, 1, 500, u64::MAX, u64::MAX - 100, i64::MAX as u64]);
            }
            4 if !list.is_empty() => {
                let at = r.below(list.len() as u64) as usize;
                list[at].id = list[at].id.to_uppercase();
            }
            5 => list.reverse(),
            _ => {}
        }
        let b = Backup { created_at: 0, log: VaultLog::default(), with_files: true, blobs: list };
        let rust = backup::read_blobs(&b, &rest);
        t.count(&match &rust {
            Ok(_) => "blobs read".to_string(),
            Err(e) => format!("blobs: {}", code(e)),
        });
        let start = rest.as_ptr() as usize;
        let rust = answer(rust, |all| {
            all.iter().flat_map(|(_, b)| { let from = b.as_ptr() as usize - start; [le(from), le(from + b.len())] }).flatten().collect()
        });
        t.same("read_blobs", &blood::call(28, 0, 0, &serde_json::to_vec(&b.blobs).unwrap(), &rest, &[], &[]), &rust);

        p.extend(rest);
        t.same("split", &blood::call(27, 0, 0, &p, &[], &[], &[]), &answer(backup::split(&p), |(h, _)| le(h.len())));
    });
}

/// A public part of the most a reader takes, and one more: `frame` refuses
/// what cannot be read back (backup.rs's own test, through both sides).
#[test]
fn lengths() {
    const MAX: u64 = 256 << 20;
    for (public, sealed, want) in [
        (0, 64, Some(68)), (4096, MAX, Some(4 + 4096 + MAX)), (4097, 64, None), (0, 63, None), (0, MAX + 1, None), (0, u64::MAX, None),
        (4096, 64, Some(4164)), (u64::MAX, 64, None),
    ] {
        let got = blood::call(21, public, sealed, &[], &[], &[], &[]);
        let want: Answer = want.map(|n: u64| (true, [(public as u32).to_le_bytes(), (n as u32).to_le_bytes()].concat())).ok_or(MALFORMED);
        assert_eq!(got, want, "{public} {sealed}");
    }
}
