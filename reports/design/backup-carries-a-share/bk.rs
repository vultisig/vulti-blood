use std::collections::HashMap;
use std::fs;
use vulti_ffi::*;
const PASS: &str = "correct horse battery";
fn login() -> Entry { Entry { id: "00112233445566778899aabbccddeeff".into(), host: "bank.example".into(), username: "bob".into(), password: "pw".into(), created_at: 10, updated_at: 10, ..Entry::default() } }
fn write(dir: &str) {
    let ids = [1u8, 4, 5];
    let ss: Vec<_> = ids.iter().map(|m| SetupSession::one_device(*m, b"x".to_vec()).unwrap()).collect();
    let d: Vec<_> = ss.iter().map(|x| x.dealing().unwrap()).collect();
    let k: Vec<_> = ids.iter().zip(&ss).map(|(to, s)| s.finalize(d.clone(), ids.iter().zip(&ss).map(|(m, x)| (*m, x.share_for(*to).unwrap())).collect::<HashMap<_, _>>()).unwrap()).collect();
    let v = create_vault_unlocked(&k[0]).unwrap();
    let log = VaultLog::new();
    log.add(v.unlocked.seal_entry(&v.vault, login()).unwrap());
    let pic = HiddenPicture::new();
    let spare = pic.seal(&k[2]).unwrap();
    let four = pic.seal(&k[1]).unwrap();
    let code = seal_emergency_code(&k[1], spare.clone(), PASS.into(), "home".into()).unwrap();
    let hx = |b: &[u8]| b.iter().map(|x| format!("{x:02x}")).collect::<String>();
    let field = format!("\"code\":\"{code}\",\"keys\":[\"{}\",\"{}\"]", hx(&four), hx(&spare));
    let files = [("plain", ""), ("public-field", field.as_str()), ("public-tail", "\nmore"), ("sealed-field", field.as_str()), ("after-the-files", ""), ("version-3", ""), ("public-too-long", "")];
    let long = format!("\"pad\":\"{}\"", "a".repeat(4096));
    fs::write(format!("{dir}/device"), k[0].to_bytes().unwrap()).unwrap();
    for (name, extra) in files {
        std::env::set_var("VARIANT", if name == "public-too-long" { "public-field" } else { name });
        std::env::set_var("EXTRA", if name == "public-too-long" { &long } else { extra });
        let mut f = match v.unlocked.backup_header(&v.vault, &k[0], &log, vec![], true, 99) { Ok(f) => f, Err(e) => { println!("{name}: the writer refuses: {e:?}"); continue } };
        if name == "after-the-files" { f.extend_from_slice(b"VULTIADD"); f.extend_from_slice(field.as_bytes()); }
        if name == "version-3" { f[11] = 3; }
        println!("{name}: {} bytes, public part {}", f.len(), u32::from_be_bytes(f[16..20].try_into().unwrap()));
        fs::write(format!("{dir}/{name}.vultibackup"), f).unwrap();
    }
    std::env::set_var("VARIANT", "public-field"); std::env::set_var("EXTRA", &field);
    let dv = v.unlocked.create_decoy(&k[0]).unwrap(); let du = v.unlocked.open_decoy(&dv).unwrap(); let dl = VaultLog::new();
    let mut e = login(); e.host = "decoy.example".into(); dl.add(du.seal_entry(&dv, e).unwrap());
    let f = du.backup_header(&dv, &k[0], &dl, vec![], true, 99).unwrap(); println!("decoy: {} bytes, public part {}", f.len(), u32::from_be_bytes(f[16..20].try_into().unwrap()));
    fs::write(format!("{dir}/decoy.vultibackup"), f).unwrap();
    // A new code and picture are made (the device and share 5 deal anew), then a later backup.
    let old = [&k[0], &k[2]];
    let ps: Vec<u8> = old.iter().map(|s| s.device_id()).collect();
    let deal: Vec<_> = old.iter().map(|s| ReshareSession::new(s, ps.clone()).unwrap()).collect();
    let dd: Vec<_> = deal.iter().map(|x| x.dealing().unwrap()).collect();
    let new: Vec<_> = ids.iter().map(|to| new_keys_finalize(*to, k[0].public_shares().unwrap(), ps.clone(), dd.clone(), ps.iter().zip(&deal).map(|(m, x)| (*m, x.share_for(*to).unwrap())).collect::<HashMap<_, _>>()).unwrap()).collect();
    std::env::set_var("VARIANT", ""); let mut e = login(); e.host = "later.example".into(); e.id = "ff112233445566778899aabbccddeeff".into(); let l2 = VaultLog::new(); l2.add(v.unlocked.seal_entry(&v.vault, e).unwrap());
    fs::write(format!("{dir}/later.vultibackup"), v.unlocked.backup_header(&v.vault, &new[0], &l2, vec![], true, 200).unwrap()).unwrap();
    println!("epoch {} then {}", k[0].epoch(), new[0].epoch());
    fs::write(format!("{dir}/code"), code).unwrap();
    fs::write(format!("{dir}/picture"), pic.bytes()).unwrap();
    fs::write(format!("{dir}/vault"), v.vault.to_bytes().unwrap()).unwrap();
}
fn read(dir: &str) {
    let code = fs::read_to_string(format!("{dir}/code")).unwrap();
    // The picture itself, made and read as the app does.
    let pic = HiddenPicture::from_bytes(fs::read(format!("{dir}/picture")).unwrap()).unwrap();
    let (w, h) = (1024u32, 768u32);
    let m = pic.hide(vulti_core::emergency::gallery_picture(2, w as usize, h as usize), w, h).unwrap();
    fs::write(format!("{dir}/rgba"), &m.rgba).unwrap(); fs::write(format!("{dir}/size"), format!("{} {}", m.width, m.height)).unwrap();
    let key = EmergencyKey::from_picture(m.rgba, m.width, m.height).unwrap();
    let opened = EmergencyKey::open(code, PASS.into()).unwrap();
    for name in ["later", "decoy", "plain", "public-field", "public-tail", "sealed-field", "after-the-files", "version-3"] {
        let Ok(f) = fs::read(format!("{dir}/{name}.vultibackup")) else { continue };
        // As Backup.swift and Backup.kt read it: the preamble, the head, then the listed files; nothing after.
        let n = match backup_header_length(f[..16].to_vec()) { Ok(n) => n as usize, Err(e) => { println!("  {name}: REFUSED at the start: {e:?}"); continue } };
        let head = f[..16 + n].to_vec();
        let r = match restore_unlock(head.clone(), &opened, &key) { Ok(r) => r, Err(e) => { println!("  {name}: REFUSED on a new device: {e:?}"); continue } };
        match r.unlocked.open_backup(&r.vault, head) {
            Ok(b) => { let c = r.unlocked.reconcile(&r.vault, &b.log, 100).unwrap(); println!("  {name}: opens on a new device; {}, password {}", c.entries[0].host, c.entries[0].password == "pw") }
            Err(e) => println!("  {name}: REFUSED at the sealed header: {e:?}"),
        }
    }
    // A, C and D with the released core's own functions, from the file alone and what the person has.
    use vulti_core::{backup, emergency as em, vault::VaultPublic};
    let f = fs::read(format!("{dir}/public-field.vultibackup")).unwrap();
    let p = backup::backup_public(&f[..16 + backup::header_len(&f[..16]).unwrap()]).unwrap();
    let n = u32::from_be_bytes(f[16..20].try_into().unwrap()) as usize;
    let j: serde_json::Value = serde_json::from_slice(&f[20..20 + n]).unwrap();
    let k = em::HiddenKey::from_bytes(&fs::read(format!("{dir}/picture")).unwrap()).unwrap();
    let mut rng = rand::Rng4;
    let un = |s: &str| (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect::<Vec<u8>>();
    let a = em::open_emergency_key(j["code"].as_str().unwrap(), PASS).unwrap();
    let five = k.spare_from(&a).unwrap();
    let (x, y) = em::restore_pair(&a, &five, &p.p3).unwrap();
    println!("  A, the file + passphrase + picture: {}", VaultPublic::restore(&x, &y, &p.wrapped_m, &mut rng).is_ok());
    let (b4, b5) = (k.open(&un(j["keys"][0].as_str().unwrap())).unwrap(), k.open(&un(j["keys"][1].as_str().unwrap())).unwrap());
    let (x, y) = em::restore_pair(&b4, &b5, &p.p3).unwrap();
    println!("  D, the file + picture: {}", VaultPublic::restore(&x, &y, &p.wrapped_m, &mut rng).is_ok());
    let f = fs::read(format!("{dir}/later.vultibackup")).unwrap();
    let head = &f[..16 + backup::header_len(&f[..16]).unwrap()];
    let p = backup::backup_public(head).unwrap();
    let (x, y) = em::restore_pair(&b4, &b5, &p.p3).unwrap();
    let (v, u) = VaultPublic::restore(&x, &y, &p.wrapped_m, &mut rng).unwrap();
    println!("  the OLD file's boxes and the OLD picture on a backup made after new keys: {}", u.open_backup(&v, head).is_ok());
}
mod rand {
    pub struct Rng4;
    use std::io::Read;
    impl rand_core::TryRng for Rng4 { type Error = std::convert::Infallible;
        fn try_next_u32(&mut self) -> Result<u32, Self::Error> { let mut b = [0; 4]; self.try_fill_bytes(&mut b)?; Ok(u32::from_le_bytes(b)) }
        fn try_next_u64(&mut self) -> Result<u64, Self::Error> { let mut b = [0; 8]; self.try_fill_bytes(&mut b)?; Ok(u64::from_le_bytes(b)) }
        fn try_fill_bytes(&mut self, d: &mut [u8]) -> Result<(), Self::Error> { std::fs::File::open("/dev/urandom").unwrap().read_exact(d).unwrap(); Ok(()) } }
    impl rand_core::TryCryptoRng for Rng4 {}
}
fn main() { let a: Vec<String> = std::env::args().collect(); if a[1] == "write" { write(&a[2]) } else { read(&a[2]) } }
