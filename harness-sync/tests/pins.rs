//! What earlier builds of the core gave: `vault_and_sync` of vulti-core's
//! tests/hash_pins.rs, as far as it is sync.rs's, given by Blood from the same
//! fixed generator; and tests/fixtures/sync/released-fold.json, written by a
//! released core (336499a). Each pin is looked up by its name in the core's
//! own file, so a pin copied wrongly here cannot pass.
use std::collections::BTreeMap;
use vulti_core::sharing::{dkg_deal_on, dkg_finalize, KeyShare};
use vulti_core::sync::{Delta, VaultLog};
use vulti_core::totp::Totp;
use vulti_core::unlock::partial_unlock;
use vulti_core::vault::{Entry, VaultPublic};
use vulti_core::pq_share;
use vy_sync::*;

/// hash_pins.rs's: FNV-1a, 128 bits.
fn fnv(bytes: &[u8]) -> String {
    let h = bytes.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| {
        (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b)
    });
    format!("{h:032x}")
}

/// The pin `name` of the core's file, against `got` as its `pin` shows it.
fn pin(name: &str, got: &[u8]) {
    let file = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let from = file.split(&format!("\"{name}\"")).nth(1).unwrap_or_else(|| panic!("no pin {name}"));
    let call = &from[..from.find(");").unwrap()];
    let want = call.rsplit('"').nth(1).unwrap();
    let shown = if got.len() > 64 {
        format!("{} bytes, {}", got.len(), fnv(got))
    } else if name.ends_with(" id") {
        String::from_utf8(got.to_vec()).unwrap()
    } else {
        hex::encode(got)
    };
    assert_eq!(shown, want, "{name}");
    println!("pin {name}: {shown}");
}

fn ok(a: Answer) -> Vec<u8> {
    assert_eq!(a.code, 1);
    a.body
}

/// The first piece, and what follows it.
fn first(b: &[u8]) -> (Vec<u8>, &[u8]) {
    let n = u32::from_be_bytes(b[..4].try_into().unwrap()) as usize;
    (b[4..4 + n].to_vec(), &b[4 + n..])
}

fn login(id: &str, host: &str, user: &str, pw: &str, at: u64) -> Entry {
    Entry {
        id: id.into(),
        host: host.into(),
        username: user.into(),
        password: pw.into(),
        quick: true,
        created_at: at,
        updated_at: at,
        ..Entry::default()
    }
}

#[test]
fn vault_and_sync() {
    // hash_pins.rs's `vault(3)`, and what it does before the log is made.
    let rng = &mut Rng::raw(3);
    let all = [1u8, 2, 3];
    let dealt: Vec<_> = all.iter().map(|&m| dkg_deal_on::<p384::NistP384>(m, 2, b"hash-pins", rng).unwrap()).collect();
    let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
    let k = p256::Scalar::from(0x5eed_u64 + 3);
    let ks = pq_share::deal(&k, 2, &all, rng).unwrap();
    let shares: Vec<KeyShare> = all
        .iter()
        .map(|&me| {
            let got: BTreeMap<u8, p384::Scalar> = dealt.iter().zip(all).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
            dkg_finalize(me, 2, &all, b"hash-pins", &dealings, &got).unwrap().with_pq(ks[&me])
        })
        .collect();
    let v = Vault::create(shares[0].public.group_public, &k, rng);
    pin("vault", &v.json());
    let rng = &mut Rng::raw(5);
    let ch = v.public.challenge().unwrap();
    let _ = [0, 2].map(|i: usize| partial_unlock(&shares[i], &ch, rng).unwrap());
    let _ = v.session.seal_local(b"label", b"plain", rng);
    let _ = v.session.create_decoy(&shares[0].public.group_public, rng).unwrap();
    let mut entry = login("a", "x.com", "jo", "pw", 10);
    entry.totp = Some(Totp::from_secret("JBSWY3DPEHPK3PXP", "X", "jo").unwrap());
    let one = v.session.seal_entry(&v.public, &entry, rng).unwrap();
    entry.updated_at = 11;
    let two = v.session.seal_entry(&v.public, &entry, rng).unwrap();
    let proposal = v.public.seal_entry(&login("p", "y.org", "kim", "pw2", 12), rng).unwrap();

    // From here on it is Blood's.
    let mut log = br#"{"records":{},"retired":{}}"#.to_vec();
    for sealed in [&one, &two, &proposal] {
        log = first(&ok(blood::call(Call { op: 4, log: &log, a: sealed, ..Default::default() }))).0;
    }
    pin("log", &log);
    let counts = blood::call(Call { op: 7, log: &log, ..Default::default() }).body;
    pin("fingerprint", &counts[24..]);
    let saved = login("p", "y.org", "kim", "pw2", 12);
    pin("accepted entry id", &ok(blood::call(Call { op: 24, a: &proposal, ..Default::default() })));
    pin("accepted login id", &ok(blood::call(Call { op: 25, a: &json(&saved), b: &proposal, ..Default::default() })));
    pin("sketch", &first(&ok(blood::call(Call { op: 8, log: &log, a: &[6; 16], ..Default::default() }))).0);
    let secret = v.secret();
    let done = ok(up::with(rng, || blood::call(Call { op: 30, n: 20, s: &secret, v: &v.json(), log: &log, ..Default::default() })));
    let (log, rest) = first(&done);
    pin("log, reconciled", &log);
    let counts = blood::call(Call { op: 7, log: &log, ..Default::default() }).body;
    pin("fingerprint, reconciled", &counts[24..]);
    // Two entries live (rest[0] says that the log is mended).
    assert_eq!(rest[1..9], 2u64.to_be_bytes());
    let mut entries = Vec::new();
    let mut at = &rest[9..];
    for _ in 0..2 {
        let (e, after) = first(at);
        entries.push(serde_json::from_slice::<Entry>(&e).unwrap());
        at = after;
    }
    pin("code pieces", &serde_json::to_vec(&v.session.code_pieces(&entries, 2).unwrap()).unwrap());
}

/// The released device's deltas are taken in as Rust takes them, whole and
/// one after the other, packed and as JSON.
#[test]
fn a_released_log() {
    let f: serde_json::Value =
        serde_json::from_str(&std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/fixtures/sync/released-fold.json")).unwrap()).unwrap();
    let v: VaultPublic = serde_json::from_value(f["vault"].clone()).unwrap();
    let vj = serde_json::to_vec(&v).unwrap();
    let (mut log, mut mine) = (VaultLog::default(), br#"{"records":{},"retired":{}}"#.to_vec());
    for name in ["before", "after"] {
        let d: Delta = serde_json::from_value(f[name].clone()).unwrap();
        let packed = d.pack().unwrap();
        assert!(ok(blood::call(Call { op: 15, a: &serde_json::to_vec(&f[name]).unwrap(), ..Default::default() })) == packed);
        let dj = ok(blood::call(Call { op: 16, a: &packed, ..Default::default() }));
        let done = log.apply(&v, &d).unwrap();
        let got = ok(blood::call(Call { op: 10, v: &vj, log: &mine, a: &dj, ..Default::default() }));
        let (l, rest) = first(&got);
        assert!(l == log_json(&log));
        assert_eq!(rest[1..], [done.records_added as u64, done.records_retired as u64].map(u64::to_be_bytes).concat());
        mine = l;
        println!("released-fold.json {name}: {} records, {} batches", log.len(), log.batch_count());
    }
}
