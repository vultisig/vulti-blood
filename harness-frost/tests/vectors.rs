//! Known answers on both sides: the RFC 9591 Ed25519 vector, read from
//! frost-ed25519 3.0.0's own tests/helpers/vectors.json in the local cargo
//! registry, and RFC 8032's tests 1 to 3, which are typed in
//! blood/frost/frost_tests.blood and here, and checked here against
//! ed25519-dalek signing from the seed (so a typing error cannot pass).

use vf_frost::*;

fn unhex(s: &str) -> Vec<u8> {
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

fn a32(s: &str) -> [u8; 32] {
    unhex(s).try_into().unwrap()
}

/// Every value of `"key": "…"` in the file, in order.
fn values(json: &str, key: &str) -> Vec<String> {
    let pat = format!("\"{key}\": \"");
    let mut out = Vec::new();
    let mut rest = json;
    while let Some(i) = rest.find(&pat) {
        rest = &rest[i + pat.len()..];
        let end = rest.find('"').unwrap();
        out.push(rest[..end].to_string());
        rest = &rest[end..];
    }
    out
}

fn vectors_json() -> String {
    let home = std::env::var("CARGO_HOME").unwrap_or_else(|_| format!("{}/.cargo", std::env::var("HOME").unwrap()));
    let src = std::path::Path::new(&home).join("registry/src");
    for e in std::fs::read_dir(&src).expect("the cargo registry") {
        let p = e.unwrap().path().join("frost-ed25519-3.0.0/tests/helpers/vectors.json");
        if p.exists() {
            return std::fs::read_to_string(p).unwrap();
        }
    }
    panic!("frost-ed25519 3.0.0's vectors.json is not in the cargo registry");
}

#[test]
fn rfc9591_ed25519_vector() {
    let j = vectors_json();
    let one = |k: &str| values(&j, k).remove(0);
    let key = a32(&one("verifying_key_key"));
    let msg = unhex(&one("message"));
    let shares = values(&j, "participant_share");
    // The signers are participants 1 and 3 of 1, 2, 3.
    assert!(j.contains("\"participant_list\": [\n      1,\n      3\n    ]"));
    let ids = [1u16, 3];
    let secrets = [a32(&shares[0]), a32(&shares[2])];
    let hr = values(&j, "hiding_nonce_randomness");
    let br = values(&j, "binding_nonce_randomness");
    let hn = values(&j, "hiding_nonce");
    let bn = values(&j, "binding_nonce");
    let hc = values(&j, "hiding_nonce_commitment");
    let bc = values(&j, "binding_nonce_commitment");
    let bf = values(&j, "binding_factor");
    let zs = values(&j, "sig_share");
    let sig = one("sig");
    assert_eq!((hr.len(), bf.len(), zs.len()), (2, 2, 2));

    type Commit = fn(&[u8; 32], &[u8; 64]) -> Result<([u8; 64], [u8; 64]), i64>;
    type Factors = fn(&[Signer], &[u8; 32], &[u8]) -> Result<Vec<[u8; 32]>, i64>;
    type Sign = fn(&[u8; 64], &[u8; 64], &Member, &[u8; 32], u16, &[Signer], &[u8]) -> Result<[u8; 32], i64>;
    type Aggregate = fn(&[Signer], &[u8], &[Entry], &[u8; 32], &[Entry], u16) -> Result<[u8; 64], i64>;
    let sides: [(&str, Commit, Factors, Sign, Aggregate); 2] = [
        ("blood", blood::commit, blood::binding_factors, blood::sign, blood::aggregate),
        ("rust", rust::commit, rust::binding_factors, rust::sign, rust::aggregate),
    ];
    for (side, commit, factors, sign, aggregate) in sides {
        let mut members = Vec::new();
        let mut signers = Vec::new();
        let mut nonces = Vec::new();
        for i in 0..2 {
            let random: [u8; 64] = unhex(&format!("{}{}", hr[i], br[i])).try_into().unwrap();
            let (n, c) = commit(&secrets[i], &random).unwrap();
            assert_eq!(hex(&n), format!("{}{}", hn[i], bn[i]), "{side}: nonces of {}", ids[i]);
            assert_eq!(hex(&c), format!("{}{}", hc[i], bc[i]), "{side}: commitments of {}", ids[i]);
            let vs = rust::pt(5, &[0; 32], &[0; 32], &secrets[i]).1;
            members.push(Member { id: ids[i], secret: secrets[i], verifying_share: vs });
            signers.push((ids[i], c));
            nonces.push(n);
        }
        let rho = factors(&signers, &key, &msg).unwrap();
        let mut shares = Vec::new();
        for i in 0..2 {
            assert_eq!(hex(&rho[i]), bf[i], "{side}: binding factor of {}", ids[i]);
            let z = sign(&nonces[i], &signers[i].1, &members[i], &key, 2, &signers, &msg).unwrap();
            assert_eq!(hex(&z), zs[i], "{side}: signature share of {}", ids[i]);
            shares.push((ids[i], z));
        }
        let vs: Vec<Entry> = members.iter().map(|m| (m.id, m.verifying_share)).collect();
        let s = aggregate(&signers, &msg, &shares, &key, &vs, 2).unwrap();
        assert_eq!(hex(&s), sig, "{side}: signature");
        assert!(rust::ed_verify(&key, &msg, &s));
        assert_eq!(blood::ed_verify(&key, &msg, &s), YES);
    }
    println!("RFC 9591 Ed25519 vector: nonces, commitments, binding factors, shares and signature agree on both sides");
}

#[test]
fn rfc8032_vectors() {
    let v = [
        ("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",
         "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a", "",
         "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b"),
        ("4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb",
         "3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c", "72",
         "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"),
        ("c5aa8df43f9f837bedb7442f31dcb7b166d38535076f094b85ce3a2e0b4458f7",
         "fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025", "af82",
         "6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a"),
    ];
    for (seed, key, msg, sig) in v {
        let m = unhex(msg);
        let (k, s) = rust::ed_sign(&a32(seed), &m);
        assert_eq!(hex(&k), key);
        assert_eq!(hex(&s), sig);
        assert!(rust::ed_verify(&k, &m, &s));
        assert_eq!(blood::ed_verify(&k, &m, &s), YES);
        // The key is seed-derived scalar times B on the Blood side too: s*B
        // for the signature's s, against dalek's.
        let s32: [u8; 32] = s[32..].try_into().unwrap();
        let mut out = [0u8; 32];
        assert_eq!(blood::pt(5, &[0; 32], &[0; 32], &s32, &mut out), YES);
        assert_eq!(out, rust::pt(5, &[0; 32], &[0; 32], &s32).1);
    }
}

/// The seam's own refusals: wrong lengths give BAD_ARG, never a trap.
#[test]
fn wrong_lengths_are_refused() {
    let mut o = [0u8; 32];
    assert_eq!(blood::fe(0, &[0; 31], &[0; 32], &mut o), BAD_ARG);
    assert_eq!(blood::fe(99, &[0; 32], &[0; 32], &mut o), BAD_ARG);
    assert_eq!(blood::sc(6, &[0; 32], &[0; 32], &mut o), BAD_ARG);
    assert_eq!(blood::pt(1, &[0; 32], &[0; 33], &[0; 32], &mut o), BAD_ARG);
    assert_eq!(blood::ed_verify(&[0; 31], &[], &[0; 64]), BAD_ARG);
    assert_eq!(blood::identifier(0), Err(BAD_IDENTIFIER));
    assert_eq!(rust::identifier(0), Err(BAD_IDENTIFIER));
    assert_eq!(blood::identifier(70000), Err(BAD_ARG));
    for id in [1u16, 2, 255, 256, 65535] {
        assert_eq!(blood::identifier(id as u32), rust::identifier(id));
    }
}
