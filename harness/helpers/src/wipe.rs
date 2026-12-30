//! What a running helper still holds of a secret it relayed (wipe/scan.c).
use std::path::{Path, PathBuf};
use std::process::Command;

pub struct Scan(PathBuf);

impl Scan {
    /// Has `c` load the scanner. `dir`: a folder for it.
    pub fn into(c: &mut Command, dir: &Path) -> Scan {
        std::fs::create_dir_all(dir).unwrap();
        c.env(vb_kit::PRELOAD, crate::bin(if cfg!(target_os = "macos") { "scan.dylib" } else { "scan.so" })).env("VB_SCAN_DIR", dir);
        Scan(dir.into())
    }
    /// Places that hold eight bytes in a row of `secret`.
    pub fn count(&self, secret: &[u8]) -> usize {
        let found = self.0.join("found");
        let _ = std::fs::remove_file(&found);
        std::fs::write(self.0.join("needles"), secret.iter().map(|b| b ^ 0x55).collect::<Vec<u8>>()).unwrap();
        std::fs::write(self.0.join("go"), "").unwrap();
        for _ in 0..4000 {
            if let Ok(s) = std::fs::read_to_string(&found) {
                let mut n = s.split_whitespace().map(|w| w.parse::<usize>().unwrap());
                let places = n.next().unwrap();
                assert_eq!(n.next(), Some(secret.len() - 7), "the scanner had the whole secret");
                return places;
            }
            std::thread::sleep(std::time::Duration::from_millis(2));
        }
        panic!("no answer from the scanner");
    }
}

/// Letters made at run time.
pub fn secret(r: &mut vb_kit::Rng, n: usize) -> Vec<u8> {
    (0..n).map(|_| *r.pick(b"ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789")).collect()
}
