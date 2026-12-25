//! What earlier builds of the core gave: `vault_and_sync` of vulti-core's
//! tests/hash_pins.rs, as far as it is vault.rs's, given by Blood from the
//! same fixed generator. Each pin is looked up by its name in the core's own
//! file, so a pin copied wrongly here cannot pass.
use p256::elliptic_curve::PrimeField;
use std::collections::BTreeMap;
use vulti_core::sharing::{dkg_deal_on, dkg_finalize, KeyShare};
use vulti_core::totp::Totp;
use vulti_core::unlock::partial_unlock;
use vulti_core::vault::Entry;
use vulti_core::{pq_share, sync::VaultLog};
use vv_vault::*;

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
    let shown = if got.len() > 64 { format!("{} bytes, {}", got.len(), fnv(got)) } else { hex::encode(got) };
    assert_eq!(shown, want, "{name}");
    println!("pin {name}: {shown}");
}

/// The first and the only piece, or the first of several.
fn first(b: &[u8]) -> Vec<u8> {
    let n = u32::from_be_bytes(b[..4].try_into().unwrap()) as usize;
    b[4..4 + n].to_vec()
}

fn ok(a: Answer) -> Vec<u8> {
    a.unwrap().1
}

#[test]
fn vault_and_sync() {
    // hash_pins.rs's `vault(3)`; the vault itself is Blood's.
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
    let group = up::ec(&shares[0].public.group_public);
    let kb: [u8; 32] = k.to_repr().into();
    let mut m = [0; 32];
    rng.clone().fill(&mut m);
    let s = [m, kb].concat();
    let vault = first(&ok(up::with(rng, || blood::call(20, 0, &[&group, &kb]))));
    pin("vault", &vault);

    let rng = &mut Rng::raw(5);
    let ch = ok(blood::call(11, 0, &[&vault]));
    let ch = p384::PublicKey::from_sec1_bytes(&ch).unwrap();
    let partials = [0, 2].map(|i: usize| partial_unlock(&shares[i], &ch, rng).unwrap());
    let ks: Vec<u8> = [0, 2].iter().flat_map(|&i: &usize| [&[shares[i].id][..], &shares[i].pq.unwrap().to_repr()].concat()).collect();
    let public = serde_json::to_vec(&shares[0].public).unwrap();
    let partials = serde_json::to_vec(&partials).unwrap();
    assert!(up::with(&mut rng.clone(), || blood::call(21, 0, &[&vault, &public, &partials, &ks])).is_ok());
    pin("cosign proof", &ok(blood::with(40, 0, &s, &[], &[], &[b"request"])));
    let local = ok(up::with(rng, || blood::with(38, 0, &s, &[], &[], &[b"label", b"plain"])));
    let file = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    assert!(file.contains(&format!("\"sealed for the disk\", local, \"{}\"", hex::encode(&local))));
    assert_eq!(ok(blood::with(39, 0, &s, &[], &[], &[b"label", &local])), b"plain");
    println!("pin sealed for the disk");
    pin("decoy vault", &first(&ok(up::with(rng, || blood::with(36, 0, &s, &[], &[], &[&group])))));

    let mut entry = Entry {
        id: "a".into(),
        host: "x.com".into(),
        username: "jo".into(),
        password: "pw".into(),
        quick: true,
        created_at: 10,
        updated_at: 10,
        ..Entry::default()
    };
    entry.totp = Some(Totp::from_secret("JBSWY3DPEHPK3PXP", "X", "jo").unwrap());
    let seal = |rng: &mut Rng, e: &Entry| ok(up::with(rng, || blood::with(32, 0, &s, &[], &[], &[&vault, &json(e)])));
    let sealed = seal(rng, &entry);
    pin("record", &sealed);
    assert_eq!(blood::with(30, 0, &s, &[], &[], &[&sealed]), yes(json(&entry)));
    // The log of the pin: three records, all sealed by Blood.
    let mut log = VaultLog::default();
    assert!(log.add(&sealed));
    entry.updated_at = 11;
    assert!(log.add(&seal(rng, &entry)));
    let saved = Entry {
        id: "p".into(),
        host: "y.org".into(),
        username: "kim".into(),
        password: "pw2".into(),
        quick: true,
        created_at: 12,
        updated_at: 12,
        ..Entry::default()
    };
    assert!(log.add(&ok(up::with(rng, || blood::call(13, 0, &[&vault, &json(&saved)])))));
    pin("log", &serde_json::to_vec(&log).unwrap());
    // The real session reads it, and retires what it retired: the batch's
    // signatures and the pieces are pinned with the log.
    let real: vulti_core::vault::VaultPublic = serde_json::from_slice(&vault).unwrap();
    let partials: Vec<vulti_core::unlock::PartialUnlock> = serde_json::from_slice(&partials).unwrap();
    let ks = [0, 2].map(|i: usize| (shares[i].id, shares[i].pq.unwrap()));
    let session = real.unlock(&shares[0].public, &partials, &ks).unwrap();
    let done = session.reconcile(&real, &mut log, 20, rng).unwrap();
    pin("log, reconciled", &serde_json::to_vec(&log).unwrap());
    let out = ok(blood::with(34, 2, &s, &[], &[], &[&entries(&done.entries)]));
    let mut all = Vec::new();
    let mut at = 0;
    while at < out.len() {
        let p = first(&out[at..]);
        at += 4 + p.len();
        all.push(serde_json::from_slice::<Entry>(&p).unwrap());
    }
    pin("code pieces", &serde_json::to_vec(&all).unwrap());
}

/// tests/fixtures/sync/released-fold.json: a vault and its logs written by a
/// released core (336499a). Blood unlocks it from the stored shares, reads
/// the stored vault and every stored record, and gives the vault back as it
/// was stored.
#[test]
fn a_released_vault() {
    let f: serde_json::Value =
        serde_json::from_str(&std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/fixtures/sync/released-fold.json")).unwrap()).unwrap();
    let real: vulti_core::vault::VaultPublic = serde_json::from_value(f["vault"].clone()).unwrap();
    let shares: Vec<KeyShare> = serde_json::from_value(f["shares"].clone()).unwrap();
    let vault = serde_json::to_vec(&real).unwrap();
    assert_eq!(blood::call(10, 0, &[&serde_json::to_vec(&f["vault"]).unwrap()]), yes(vault.clone()));
    let rng = &mut Rng::raw(1);
    let ch = real.challenge().unwrap();
    let partials = [0, 1].map(|i: usize| partial_unlock(&shares[i], &ch, rng).unwrap());
    let ks = [0, 1].map(|i: usize| (shares[i].id, shares[i].pq.unwrap()));
    let session = real.unlock(&shares[0].public, &partials, &ks).unwrap();
    let group = shares[0].public.group_public;
    let kb: Vec<u8> = ks.iter().flat_map(|(id, k)| [&[*id][..], &k.to_repr()].concat()).collect();
    let b = up::with(&mut rng.clone(), || {
        blood::call(21, 0, &[&vault, &serde_json::to_vec(&shares[0].public).unwrap(), &serde_json::to_vec(&partials).unwrap(), &kb])
    });
    assert_eq!(b, yes(pieces(session_pieces(&session, &group, &mut rng.clone()))));

    // Its m, for Blood's session: from the same partials.
    let x_r = vulti_core::unlock::combine(&shares[0].public, &ch, &partials).unwrap();
    let k = pq_share::interpolate(&ks).unwrap();
    let m = up::unwrap(&hex::decode(&real.wrapped_m).unwrap(), &x_r, &k.to_repr(), &group).unwrap();
    let mut read = 0;
    for log in ["before", "after"] {
        for blob in f[log]["records"].as_array().unwrap() {
            let sealed = hex::decode(blob.as_str().unwrap()).unwrap();
            let rust = session.open_record(&sealed).map(|(e, a)| (a, json(&e))).map_err(|e| code(&e));
            assert!(rust.is_ok());
            assert_eq!(blood::with(30, 0, &m, &[], &[], &[&sealed]), rust);
            read += 1;
        }
    }
    assert!(read >= 2);
    println!("released-fold.json: the vault unlocked, {read} records read alike");
}
