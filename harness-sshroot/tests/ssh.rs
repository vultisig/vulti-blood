//! blood/sshroot's ssh.blood against vulti-core's ssh.rs. Every case comes
//! from (VR_SEED, its number) alone, so a failure replays:
//!     VR_SEED=<seed> VR_FIRST=<case> VR_CASES=1 cargo test --offline --release --test ssh <test name>
//! VR_PERCENT scales every count (100 by default: the counts of the report).
use vr_sshroot::cases::*;
use vr_sshroot::run::*;
use vr_sshroot::*;

/// What parses, as what, and what does not: whole requests, requests with
/// one field spoilt, damaged ones, random bytes.
#[test]
fn signable_parses() {
    let mut run = Run::new("signable_parses", 1, 300_000);
    run.each(|run, i| {
        let mut rng = run.rng(i);
        let (kind, blob) = any_key(&mut rng);
        let mut key = blob.clone();
        let what = rng.upto(19);
        let data = match what {
            0..=2 => signable_data(&mut rng, kind, &blob),
            3 => {
                let mut d = signable_data(&mut rng, kind, &blob);
                damage(&mut rng, &mut d);
                d
            }
            4 => {
                let mut d = signable_data(&mut rng, kind, &blob);
                for _ in 0..3 {
                    damage(&mut rng, &mut d);
                }
                d
            }
            5 => {
                damage(&mut rng, &mut key);
                signable_data(&mut rng, kind, &blob)
            }
            6 => {
                key = any_key(&mut rng).1;
                signable_data(&mut rng, kind, &blob)
            }
            7 => rng.some(200),
            8 | 9 => {
                let name = text(&mut rng, 6, true);
                if what == 8 { Login::new(name.as_bytes(), kind, &blob).bytes() } else { sshsig(name.as_bytes(), b"", b"sha256", &[1; 32]) }
            }
            10 => {
                // Names at the longest, counted in letters, not bytes.
                let c = *rng.pick(&['a', 'ü', '由', '𝔸']);
                let n = 250 + rng.upto(10) as usize;
                Login::new(c.to_string().repeat(n).as_bytes(), kind, &blob).bytes()
            }
            11 => {
                let c = *rng.pick(&['a', 'ü', '由', '𝔸']);
                let n = 60 + rng.upto(8) as usize;
                sshsig(c.to_string().repeat(n).as_bytes(), b"", b"sha512", &[1; 64])
            }
            12 => {
                let mut l = Login::new(b"git", kind, &blob);
                let n = rng.upto(80) as usize;
                l.session = rng.bytes(n);
                l.bytes()
            }
            13 => {
                let mut l = Login::new(b"git", kind, &blob);
                l.service = rng.pick(&[&b"ssh-userauth"[..], b"", b"ssh-connectio", b"ssh-connection\0"]).to_vec();
                l.bytes()
            }
            14 => {
                let mut l = Login::new(b"git", kind, &blob);
                l.method = rng.pick(&[&b"password"[..], b"", b"none", HOST_BOUND, b"publicke", b"hostbased"]).to_vec();
                if rng.one_in(2) {
                    l.host = Some(rng.some(40));
                }
                l.bytes()
            }
            15 => {
                let mut l = Login::new(b"git", kind, &blob);
                l.flag = rng.upto(3) as u8;
                l.message = 48 + rng.upto(4) as u8;
                l.bytes()
            }
            16 => {
                let mut l = Login::new(b"git", kind, &blob);
                l.kind = rng.pick(&[&b"ssh-ed25519"[..], b"ecdsa-sha2-nistp256", b"ssh-rsa", b""]).to_vec();
                l.bytes()
            }
            17 => {
                let hash = rng.pick(&[&b"sha256"[..], b"sha512", b"sha1", b"md5", b"", b"SHA256"]).to_vec();
                let n = *rng.pick(&[0usize, 16, 20, 31, 32, 33, 63, 64, 65]);
                let digest = rng.bytes(n);
                let reserved = if rng.one_in(3) { rng.some(3) } else { vec![] };
                sshsig(b"git", &reserved, &hash, &digest)
            }
            18 => {
                // A name that is no UTF-8, or almost.
                let mut name = text(&mut rng, 6, true).into_bytes();
                damage(&mut rng, &mut name);
                Login::new(&name, kind, &blob).bytes()
            }
            _ => {
                let mut d = signable_data(&mut rng, kind, &blob);
                let n = rng.upto(d.len() as u64) as usize;
                d.truncate(n);
                d
            }
        };
        let (b, r) = (blood::signable(&data, &key), rust::signable(&data, &key));
        run.count(format!("{what:02}:{}", label(&b)));
        run.same(i, "parse", &b, &r);
        // `check_ed25519` is private to the core: what it must say follows
        // from what parsed (a sign-in is for the key it names).
        let mine: [u8; 32] = if key.len() == 51 && rng.one_in(2) { key[19..].try_into().unwrap() } else { rng.array() };
        let want = match &r {
            Err(c) => Err(*c),
            Ok(v) if v[0] == 1 && key != rust::ed25519_blob(&mine).unwrap() => Err(NOT_SIGNABLE),
            Ok(_) => Ok(()),
        };
        run.same_as(i, "check_ed25519", blood::check_ed25519(&data, &key, &mine), want);
    });
    run.done();
}

/// Every character there is, in a name to be shown, in a comment, and
/// between the words of a line.
#[test]
fn every_character() {
    let mut run = Run::new("every_character", 2, 0x11_0000);
    let blob = rust::ed25519_blob(&[3; 32]).unwrap();
    let line = String::from_utf8(rust::authorized_key(&blob, "").unwrap()).unwrap();
    run.each(|run, i| {
        let Some(c) = char::from_u32(i as u32) else {
            run.count("no_character");
            return;
        };
        let data = sshsig(format!("a{c}").as_bytes(), b"", b"sha256", &[1; 32]);
        let (b, r) = (blood::signable(&data, &blob), rust::signable(&data, &blob));
        run.count(format!("shown_{}", label(&b)));
        run.same(i, "name", &b, &r);
        let comment = format!("{c}a{c}b{c}");
        let (b, r) = (blood::authorized_key(&blob, &comment), rust::authorized_key(&blob, &comment));
        run.same(i, "comment", &b, &r);
        let split = line.replace(' ', &c.to_string());
        let (b, r) = (blood::authorized_key_blob(&split), rust::authorized_key_blob(&split));
        run.count(format!("split_{}", label(&b)));
        run.same(i, "line", &b, &r);
    });
    run.done();
}

/// Key blobs, `authorized_keys` lines and fingerprints, there and back.
#[test]
fn keys_and_lines() {
    let mut run = Run::new("keys_and_lines", 3, 150_000);
    run.each(|run, i| {
        let mut rng = run.rng(i);
        let raw: [u8; 32] = rng.array();
        run.same(i, "ed25519_blob", &blood::ed25519_blob(&raw), &rust::ed25519_blob(&raw));
        let mut x963 = p256_point(&mut rng);
        if rng.one_in(3) {
            match rng.upto(3) {
                0 => damage(&mut rng, &mut x963),
                1 => x963[0] = rng.upto(7) as u8,
                2 => x963 = vec![4; 65],
                _ => x963.truncate(33),
            }
        }
        let (b, r) = (blood::ecdsa_blob(&x963), rust::ecdsa_blob(&x963));
        run.count(format!("ecdsa_{}", label(&b)));
        run.same(i, "ecdsa_blob", &b, &r);

        let (kind, mut blob) = any_key(&mut rng);
        let spoilt = rng.one_in(3);
        if spoilt {
            if rng.one_in(4) { blob = rng.some(120) } else { damage(&mut rng, &mut blob) }
        }
        run.same_as(i, "key_type", blood::key_type(&blob), rust::key_type(&blob));
        run.same(i, "fingerprint", &blood::fingerprint(&blob), &rust::fingerprint(&blob));
        let comment = text(&mut rng, 12, true);
        let (b, r) = (blood::authorized_key(&blob, &comment), rust::authorized_key(&blob, &comment));
        run.count(format!("line_{}", label(&b)));
        run.same(i, "authorized_key", &b, &r);

        // Each side reads the other's line.
        if let (Ok(b), Ok(r)) = (&b, &r) {
            let (b, r) = (String::from_utf8(b.clone()).unwrap(), String::from_utf8(r.clone()).unwrap());
            run.must(i, "blood reads rust's line", blood::authorized_key_blob(&r).as_ref() == Ok(&blob));
            run.must(i, "rust reads blood's line", rust::authorized_key_blob(&b).as_ref() == Ok(&blob));
            // And a line that is nearly one.
            let mut line = r.into_bytes();
            match rng.upto(5) {
                0 => damage(&mut rng, &mut line),
                1 => line = [kind.as_bytes(), b" ", &line[..]].concat(),
                2 => line = [&b"\t \n"[..], &line[..]].concat(),
                3 => {
                    // Letters or padding after the base64.
                    let at = line.iter().enumerate().filter(|(_, c)| **c == b' ').nth(1).map_or(line.len(), |(at, _)| at);
                    let more: &[u8] = *rng.pick(&[&b"A"[..], b"AA", b"=", b"==", b"====", b"A=", b"=A", b"/", b"AAAA"]);
                    line.splice(at..at, more.iter().copied());
                }
                4 => line = line.replacen_type(),
                _ => {
                    // The last letter's spare bits, or fewer letters.
                    let n = line.iter().filter(|c| **c == b' ').count();
                    if n == 1 {
                        line.pop();
                    } else {
                        line.truncate(rng.upto(line.len() as u64) as usize);
                    }
                }
            }
            if let Ok(line) = String::from_utf8(line) {
                let (b, r) = (blood::authorized_key_blob(&line), rust::authorized_key_blob(&line));
                run.count(format!("near_{}", label(&b)));
                run.same(i, "authorized_key_blob", &b, &r);
            }
        }
    });
    run.done();
}

trait Swap {
    fn replacen_type(self) -> Vec<u8>;
}
impl Swap for Vec<u8> {
    /// The other type's name in front.
    fn replacen_type(self) -> Vec<u8> {
        let at = self.iter().position(|c| *c == b' ').unwrap();
        let other: &[u8] = if &self[..at] == b"ssh-ed25519" { b"ecdsa-sha2-nistp256" } else { b"ssh-ed25519" };
        [other, &self[at..]].concat()
    }
}

/// A DER integer of `v`, minimal.
fn der_int(v: &[u8]) -> Vec<u8> {
    let v = &v[v.iter().position(|b| *b != 0).unwrap_or(v.len() - 1)..];
    let mut out = vec![2, v.len() as u8 + (v[0] >> 7)];
    if v[0] >> 7 == 1 {
        out.push(0);
    }
    out.extend_from_slice(v);
    out
}

/// Signature blobs: Ed25519's from any 64 bytes, ECDSA's from DER, good
/// (with short, long and edge numbers) and damaged.
#[test]
fn signature_blobs() {
    let mut run = Run::new("signature_blobs", 4, 150_000);
    run.each(|run, i| {
        let mut rng = run.rng(i);
        let raw: [u8; 64] = rng.array();
        run.same(i, "ed25519_signature", &blood::ed25519_signature(&raw), &rust::ed25519_signature(&raw));
        let number = |rng: &mut Rng| -> Vec<u8> {
            let mut v = rng.bytes(32);
            match rng.upto(7) {
                0 => {
                    let n = rng.upto(32) as usize;
                    v[..n].fill(0);
                }
                1 => v[0] = 0x80,
                2 => {
                    // About n.
                    v = unhex("ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551");
                    v[31] = v[31].wrapping_add(rng.upto(4) as u8).wrapping_sub(2);
                }
                3 => v[0] &= 0x7f,
                _ => {}
            }
            v
        };
        let mut der = [der_int(&number(&mut rng)), der_int(&number(&mut rng))].concat();
        der = [vec![0x30, der.len() as u8], der].concat();
        if rng.one_in(3) {
            damage(&mut rng, &mut der);
        }
        let (b, r) = (blood::ecdsa_signature(&der), rust::ecdsa_signature(&der));
        run.count(format!("der_{}", label(&b)));
        run.same(i, "ecdsa_p256_signature", &b, &r);
    });
    run.done();
}

fn unhex(s: &str) -> Vec<u8> {
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

/// The agent's frames.
#[test]
fn agent() {
    let mut run = Run::new("agent", 5, 200_000);
    run.same(0, "agent_failure", &blood::agent_failure(), &rust::agent_failure());
    run.each(|run, i| {
        let mut rng = run.rng(i);
        let mut body = match rng.upto(5) {
            0 => vec![11],
            1 => rng.some(40),
            _ => {
                let mut b = vec![13];
                put(&mut b, &rng.some(60));
                put(&mut b, &rng.some(200));
                b.extend(rng.bytes(4));
                b
            }
        };
        if rng.one_in(3) {
            damage(&mut rng, &mut body);
        }
        let (b, r) = (blood::agent_request(&body), rust::agent_request(&body));
        run.count(match b.as_ref().map(|v| v[0]) {
            Ok(1) => "identities",
            Ok(2) => "sign",
            Ok(3) => "other",
            _ => "none",
        });
        run.same(i, "agent_request", &b, &r);
        let header = match rng.upto(4) {
            0 => rng.some(6),
            1 => (rng.upto(262144 + 4) as u32).to_be_bytes().to_vec(),
            2 => (262142 + rng.upto(4) as u32).to_be_bytes().to_vec(),
            3 => (rng.upto(3) as u32).to_be_bytes().to_vec(),
            _ => rng.bytes(4),
        };
        let (b, r) = (blood::agent_body_length(&header), rust::agent_body_length(&header));
        run.count(if b.is_some() { "length_ok" } else { "length_refused" });
        run.same_as(i, "agent_body_length", b, r);
        let keys: Vec<(Vec<u8>, String)> = (0..rng.upto(4)).map(|_| (any_key(&mut rng).1, text(&mut rng, 10, true))).collect();
        run.same(i, "agent_identities", &blood::agent_identities(&keys), &rust::agent_identities(&keys));
        let s = rng.some(120);
        run.same(i, "agent_signature", &blood::agent_signature(&s), &rust::agent_signature(&s));
    });
    run.done();
}
