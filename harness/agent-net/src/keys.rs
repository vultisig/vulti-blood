//! The agent's keys, in the files the original keeps them in
//! (desktop/platform/dev/DevPlatform.kt, common/SoftKeys.kt): software keys,
//! since a server has no hardware for them. Every operation is vulti-core's or
//! the p256 crate's.
use p256::ecdsa::signature::Signer;
use p256::elliptic_curve::{sec1::ToSec1Point, Generate};
use p256::pkcs8::DecodePrivateKey;
use std::io::Write;
use std::os::unix::fs::{DirBuilderExt, OpenOptionsExt, PermissionsExt};
use std::path::Path;
use std::sync::atomic::{AtomicU32, AtomicU64, Ordering::SeqCst};
use std::time::{SystemTime, UNIX_EPOCH};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_core::rng::OsRng;
use vulti_ffi::{DeviceKeyProvider, IdentityKeyProvider, VultiError};
use zeroize::Zeroizing;

/// PKCS#8 of a P-256 key as the JVM writes it, up to the 32 bytes of the key:
/// no public key inside.
const PKCS8_HEAD: [u8; 35] = [
    0x30, 0x41, 0x02, 0x01, 0x00, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce,
    0x3d, 0x03, 0x01, 0x07, 0x04, 0x27, 0x30, 0x25, 0x02, 0x01, 0x01, 0x04, 0x20,
];

pub fn now_ms() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_millis() as u64)
}

pub struct Identity {
    key: p256::ecdsa::SigningKey,
    public: Vec<u8>,
    seed: Zeroizing<Vec<u8>>,
}

impl Identity {
    pub fn generate() -> Identity {
        let key = p256::ecdsa::SigningKey::generate_from_rng(&mut OsRng);
        let public = p256::PublicKey::from(key.verifying_key()).to_sec1_point(false).as_bytes().to_vec();
        Identity { key, public, seed: Zeroizing::new(vulti_ffi::new_pq_identity_seed()) }
    }
}

impl IdentityKeyProvider for Identity {
    fn public_key(&self) -> Result<Vec<u8>, VultiError> {
        Ok(self.public.clone())
    }
    fn sign(&self, message: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        let sig: p256::ecdsa::Signature = self.key.sign(&message);
        Ok(sig.to_der().as_bytes().to_vec())
    }
    fn pq_seed(&self) -> Result<Vec<u8>, VultiError> {
        Ok(self.seed.to_vec())
    }
}

/// The device key: works only inside the window `authorize` opened.
pub struct Device {
    key: SoftwareDeviceKey,
    pub public: Vec<u8>,
    until: AtomicU64,
}

impl Device {
    pub fn generate() -> Device {
        let key = SoftwareDeviceKey::generate(&mut OsRng);
        let public = key.public_key().expect("a new key").to_sec1_point(false).as_bytes().to_vec();
        Device { key, public, until: AtomicU64::new(0) }
    }
    pub fn authorize(&self, ms: u64) {
        self.until.store(now_ms() + ms, SeqCst);
    }
}

impl DeviceKeyProvider for Device {
    fn ecdh(&self, peer: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        if now_ms() > self.until.load(SeqCst) {
            return Err(VultiError::DeviceKey { reason: "user not authenticated".into() });
        }
        let peer = p256::PublicKey::from_sec1_bytes(&peer).map_err(|_| VultiError::DeviceKey { reason: "bad peer key".into() })?;
        Ok(self.key.ecdh(&peer).map_err(VultiError::from)?.to_vec())
    }
}

/// The device key for a number of operations, or for a time; then it refuses.
pub struct Limited {
    pub key: std::sync::Arc<Device>,
    pub uses: AtomicU32,
    pub until: u64,
}

impl DeviceKeyProvider for Limited {
    fn ecdh(&self, peer: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        if self.uses.load(SeqCst) == 0 || now_ms() > self.until {
            return Err(VultiError::DeviceKey { reason: "window passed".into() });
        }
        self.uses.fetch_sub(1, SeqCst);
        self.key.ecdh(peer)
    }
}

fn io(e: std::io::Error) -> VultiError {
    VultiError::Other { reason: e.to_string() }
}

/// Whole or not at all, and only the user's to read.
fn write(dir: &Path, name: &str, bytes: &[u8]) -> Result<(), VultiError> {
    let tag: String = vulti_ffi::new_pq_identity_seed()[..16].iter().map(|b| format!("{b:02x}")).collect();
    let new = dir.join(format!(".{tag}.tmp"));
    let done = (|| {
        let mut f = std::fs::OpenOptions::new().write(true).create_new(true).mode(0o600).open(&new)?;
        f.write_all(bytes)?;
        f.sync_all()?;
        std::fs::rename(&new, dir.join(name))
    })();
    if done.is_err() {
        let _ = std::fs::remove_file(&new);
    }
    done.map_err(io)
}

/// The key pair in `name`, made on first use: the length of the PKCS#8 (u16,
/// big-endian), the PKCS#8, the public key.
fn pair(dir: &Path, name: &str) -> Result<(p256::SecretKey, Vec<u8>), VultiError> {
    let damaged = || VultiError::Malformed { reason: format!("{name} is damaged") };
    match std::fs::read(dir.join(name)).map(Zeroizing::new) {
        Ok(blob) => {
            let n = blob.get(..2).map(|b| usize::from(b[0]) << 8 | usize::from(b[1])).ok_or_else(damaged)?;
            let pk8 = blob.get(2..2 + n).ok_or_else(damaged)?;
            Ok((p256::SecretKey::from_pkcs8_der(pk8).map_err(|_| damaged())?, blob[2 + n..].to_vec()))
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            let key = p256::SecretKey::generate_from_rng(&mut OsRng);
            let public = key.public_key().to_sec1_point(false).as_bytes().to_vec();
            let mut blob = Zeroizing::new(vec![0, 67]);
            blob.extend(PKCS8_HEAD);
            blob.extend(Zeroizing::new(<[u8; 32]>::from(key.to_bytes())).iter());
            blob.extend(&public);
            write(dir, name, &blob)?;
            Ok((key, public))
        }
        Err(e) => Err(io(e)),
    }
}

/// The keys in `dir`, made on first use.
pub fn load(dir: &Path) -> Result<(Identity, Device), VultiError> {
    std::fs::DirBuilder::new().recursive(true).mode(0o700).create(dir).map_err(io)?;
    std::fs::set_permissions(dir, std::fs::Permissions::from_mode(0o700)).map_err(io)?;
    let (identity, public) = pair(dir, "identity.key")?;
    let seed = match std::fs::read(dir.join("identity-pq.key")) {
        Ok(s) if s.len() == 32 => Zeroizing::new(s),
        Ok(_) => return Err(VultiError::DeviceKey { reason: "stored post-quantum identity key is damaged".into() }),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            let s = Zeroizing::new(vulti_ffi::new_pq_identity_seed());
            write(dir, "identity-pq.key", &s)?;
            s
        }
        Err(e) => return Err(io(e)),
    };
    let (device, device_public) = pair(dir, "device.key")?;
    let scalar = Zeroizing::new(<[u8; 32]>::from(device.to_bytes()));
    Ok((
        Identity { key: identity.into(), public, seed },
        Device { key: SoftwareDeviceKey::from_bytes(*scalar)?, public: device_public, until: AtomicU64::new(0) },
    ))
}
