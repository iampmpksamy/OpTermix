//! The root key (KEK) and the organization keys it wraps (SSH-VAULT.md section 4).
//!
//! A root key is one file `vault-<id>.key`, 0600, in the vault's own folder. Its id is a hash, safe to show and to store. The database
//! says which id is in use, so a crash between a new key file and the database never leaves the two apart: both files are there until
//! the Hub says which one to keep.

use anyhow::{Context, Result, anyhow, bail, ensure};
use ring::aead::{AES_256_GCM, Aad, LessSafeKey, NONCE_LEN, Nonce, UnboundKey};
use sha2::{Digest, Sha256};
use std::path::{Path, PathBuf};
use zeroize::Zeroizing;

/// Made but never activated keys do not pile up.
const MAX_FILES: usize = 8;

/// `nonce || ciphertext || tag`; `aad` binds the result to its place.
pub fn seal(key: &[u8; 32], secret: &[u8], aad: &[u8]) -> Result<Vec<u8>> {
    let nonce: [u8; NONCE_LEN] = rand::random();
    let cipher = LessSafeKey::new(UnboundKey::new(&AES_256_GCM, key).map_err(|_| anyhow!("key"))?);
    // Encrypted in place in a buffer that already has room for the tag, so no copy of the secret is left behind.
    let mut data = Vec::with_capacity(secret.len() + 16);
    data.extend_from_slice(secret);
    cipher.seal_in_place_append_tag(Nonce::assume_unique_for_key(nonce), Aad::from(aad), &mut data).map_err(|_| anyhow!("cannot encrypt"))?;
    Ok([&nonce[..], &data].concat())
}

pub fn open(key: &[u8; 32], sealed: &[u8], aad: &[u8]) -> Result<Zeroizing<Vec<u8>>> {
    ensure!(sealed.len() > NONCE_LEN + 16, "too short");
    let (nonce, data) = sealed.split_at(NONCE_LEN);
    let cipher = LessSafeKey::new(UnboundKey::new(&AES_256_GCM, key).map_err(|_| anyhow!("key"))?);
    let mut data = Zeroizing::new(data.to_vec());
    let n = cipher.open_in_place(Nonce::try_assume_unique_for_key(nonce).map_err(|_| anyhow!("nonce"))?, Aad::from(aad), &mut data).map_err(|_| anyhow!("does not open"))?.len();
    data.truncate(n);
    Ok(data)
}

/// No `Debug`, `Display` or `Serialize`; wiped when dropped.
pub struct RootKey(Zeroizing<[u8; 32]>);

impl RootKey {
    pub fn generate() -> RootKey {
        RootKey(Zeroizing::new(rand::random()))
    }

    pub fn from_secret(b: &[u8]) -> Result<RootKey> {
        let mut k = Zeroizing::new([0u8; 32]);
        ensure!(b.len() == k.len(), "a vault key has 32 bytes");
        k.copy_from_slice(b);
        Ok(RootKey(k))
    }

    pub(super) fn secret(&self) -> &[u8; 32] {
        &self.0
    }

    pub fn id_bytes(&self) -> [u8; 8] {
        let mut h = Sha256::new();
        h.update(b"optermix/vault/root-key-id/v1");
        h.update(&self.0[..]);
        h.finalize()[..8].try_into().expect("8 of 32 bytes")
    }

    pub fn id(&self) -> String {
        hex::encode(self.id_bytes())
    }

    /// What a person reads on the kit: `7F2C`.
    pub fn short(&self) -> String {
        self.id()[..4].to_uppercase()
    }

    fn org_aad(&self, org: &str) -> Vec<u8> {
        [b"optermix/vault/org-key/v1\0", self.id().as_bytes(), b"\0", org.as_bytes()].concat()
    }

    /// A new organization key, wrapped. Only the wrapped form ever leaves this process.
    pub fn new_org_key(&self, org: &str) -> Result<Vec<u8>> {
        let key: Zeroizing<[u8; 32]> = Zeroizing::new(rand::random());
        seal(&self.0, &key[..], &self.org_aad(org))
    }

    /// The same organization key under `to`.
    pub fn rewrap(&self, to: &RootKey, org: &str, wrapped: &[u8]) -> Result<Vec<u8>> {
        let key = open(&self.0, wrapped, &self.org_aad(org)).map_err(|_| anyhow!("an organization key does not open with this vault key"))?;
        seal(&to.0, &key, &to.org_aad(org))
    }
}

/// The folder of the vault: `vault-<id>.key`, and `vault-<id>.checked` once its kit was opened.
pub struct Folder(PathBuf);

pub fn is_id(id: &str) -> bool {
    id.len() == 16 && id.bytes().all(|c| c.is_ascii_digit() || (b'a'..=b'f').contains(&c))
}

impl Folder {
    pub fn new(dir: &Path) -> Result<Folder> {
        use std::os::unix::fs::{MetadataExt, PermissionsExt};
        let m = std::fs::symlink_metadata(dir).with_context(|| format!("the vault folder {}", dir.display()))?;
        ensure!(m.is_dir(), "{} is not a folder", dir.display());
        // Whoever may write here could swap a key; whoever may read has the key.
        ensure!(m.permissions().mode() & 0o077 == 0, "{} is open to other users: chmod 700", dir.display());
        ensure!(m.uid() == super::euid(), "{} belongs to another user", dir.display());
        Ok(Folder(dir.to_owned()))
    }

    fn file(&self, id: &str, ext: &str) -> Result<PathBuf> {
        ensure!(is_id(id), "not a vault key id");
        Ok(self.0.join(format!("vault-{id}.{ext}")))
    }

    pub fn ids(&self) -> Result<Vec<String>> {
        let mut v: Vec<String> = std::fs::read_dir(&self.0)?
            .filter_map(|e| Some(e.ok()?.file_name().to_str()?.strip_prefix("vault-")?.strip_suffix(".key")?.to_owned()))
            .filter(|s| is_id(s))
            .collect();
        v.sort();
        Ok(v)
    }

    pub fn checked(&self, id: &str) -> bool {
        self.file(id, "checked").is_ok_and(|f| f.is_file())
    }

    pub fn load(&self, id: &str) -> Result<RootKey> {
        let path = self.file(id, "key")?;
        let bytes = Zeroizing::new(std::fs::read(&path).map_err(|_| anyhow!("The vault key {} is not here", &id[..4].to_uppercase()))?);
        let key = RootKey::from_secret(&bytes)?;
        ensure!(key.id() == id, "{} is damaged", path.display());
        Ok(key)
    }

    pub fn store(&self, key: &RootKey) -> Result<()> {
        let id = key.id();
        if self.load(&id).is_ok() {
            return Ok(());
        }
        if self.ids()?.len() >= MAX_FILES {
            bail!("too many vault keys are waiting for their kit to be checked");
        }
        self.write(&self.file(&id, "key")?, key.secret())
    }

    pub fn mark_checked(&self, id: &str) -> Result<()> {
        self.load(id)?;
        if self.checked(id) { Ok(()) } else { self.write(&self.file(id, "checked")?, b"") }
    }

    /// Complete on disk before it has its name; an existing file is replaced only by the whole new one.
    fn write(&self, to: &Path, data: &[u8]) -> Result<()> {
        use std::io::Write;
        use std::os::unix::fs::OpenOptionsExt;
        let tmp = self.0.join(".new");
        let _ = std::fs::remove_file(&tmp);
        let mut f = std::fs::OpenOptions::new().write(true).create_new(true).mode(0o600).open(&tmp).context("write in the vault folder")?;
        f.write_all(data)?;
        f.sync_all()?;
        std::fs::rename(&tmp, to)?;
        std::fs::File::open(&self.0)?.sync_all()?;
        Ok(())
    }

    pub fn discard(&self, id: &str) -> Result<()> {
        ensure!(!self.checked(id), "This vault key may be in use");
        std::fs::remove_file(self.file(id, "key")?).map_err(|_| anyhow!("no such vault key"))
    }

    /// Deletes every key but `keep`, which has to be here and checked. Returns how many went.
    pub fn keep_only(&self, keep: &str) -> Result<usize> {
        self.load(keep)?;
        ensure!(self.checked(keep), "The kit of this vault key was not checked yet");
        let others: Vec<String> = self.ids()?.into_iter().filter(|i| i != keep).collect();
        for id in &others {
            let _ = std::fs::remove_file(self.file(id, "checked")?);
            std::fs::remove_file(self.file(id, "key")?)?;
        }
        std::fs::File::open(&self.0)?.sync_all()?;
        Ok(others.len())
    }
}

#[cfg(test)]
pub mod tests {
    use super::*;
    use std::os::unix::fs::PermissionsExt;

    pub struct Dir(pub PathBuf);
    impl Dir {
        pub fn new() -> Dir {
            let d = std::env::temp_dir().join(format!("optermix-vault-{}", hex::encode(rand::random::<[u8; 8]>())));
            std::fs::create_dir(&d).unwrap();
            std::fs::set_permissions(&d, std::fs::Permissions::from_mode(0o700)).unwrap();
            Dir(d)
        }
    }
    impl Drop for Dir {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn a_wrapped_key_opens_only_for_its_organization_and_vault_key() {
        let (a, b) = (RootKey::generate(), RootKey::generate());
        let w = a.new_org_key("org_1").unwrap();
        let moved = a.rewrap(&b, "org_1", &w).unwrap();
        let inner = |k: &RootKey, w: &[u8]| open(&k.0, w, &k.org_aad("org_1")).unwrap().to_vec();
        assert_eq!(inner(&a, &w), inner(&b, &moved), "the same organization key");
        assert!(a.rewrap(&b, "org_2", &w).is_err(), "a row copied to another organization");
        assert!(b.rewrap(&a, "org_1", &w).is_err(), "another vault key");
        assert!(a.rewrap(&b, "org_1", &w[..20]).is_err());
    }

    #[test]
    fn files_are_private_survive_and_go_only_when_the_kept_one_is_checked() {
        let d = Dir::new();
        let f = Folder::new(&d.0).unwrap();
        let (a, b) = (RootKey::generate(), RootKey::generate());
        f.store(&a).unwrap();
        f.store(&b).unwrap();
        let mode = std::fs::metadata(d.0.join(format!("vault-{}.key", a.id()))).unwrap().permissions().mode();
        assert_eq!(mode & 0o777, 0o600);
        assert_eq!(f.load(&a.id()).unwrap().secret(), a.secret());
        assert!(f.keep_only(&b.id()).is_err(), "not checked");
        assert_eq!(f.ids().unwrap().len(), 2);
        f.mark_checked(&b.id()).unwrap();
        assert!(f.discard(&b.id()).is_err(), "a checked key is not thrown away");
        assert_eq!(f.keep_only(&b.id()).unwrap(), 1);
        assert_eq!(f.ids().unwrap(), vec![b.id()]);
        assert!(f.load("../../etc/passwd").is_err() && f.mark_checked(&a.id()).is_err());
        // A damaged file is not taken for the key.
        std::fs::write(d.0.join(format!("vault-{}.key", b.id())), [7u8; 32]).unwrap();
        assert!(f.load(&b.id()).is_err());
        for _ in 0..MAX_FILES - 1 {
            f.store(&RootKey::generate()).unwrap();
        }
        assert!(f.store(&RootKey::generate()).is_err(), "no pile of unused keys");
        std::fs::set_permissions(&d.0, std::fs::Permissions::from_mode(0o750)).unwrap();
        assert!(Folder::new(&d.0).is_err(), "readable by a group");
    }
}
