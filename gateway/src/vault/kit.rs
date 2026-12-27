//! The recovery kit (SSH-VAULT.md section 4): the root key encrypted with a passphrase, as a small text file a person can print.
//!
//! `optermix-kit-v1.<base64url>.` holds key id (8), time made in ms (8), salt (16), nonce (12) and the sealed key (32 + 16). Everything
//! before the sealed key is bound to it. The cost of the passphrase is part of the version, never read from the file: a kit somebody
//! else made cannot ask this process for more memory or for less work.

use super::keys::{RootKey, open, seal};
use anyhow::{Result, anyhow, ensure};
use argon2::{Algorithm, Argon2, Params, Version};
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use zeroize::Zeroizing;

const MARK: &str = "optermix-kit-v1.";
const HEAD: usize = 8 + 8 + 16;
const LEN: usize = HEAD + 12 + 32 + 16;
/// 64 MiB, three passes: more than a sign-in, because a kit can be attacked without the Hub.
const MEMORY_KIB: u32 = 64 * 1024;
const PASSES: u32 = 3;
pub const MIN_PASSPHRASE: usize = 16;
pub const MAX_PASSPHRASE: usize = 512;
/// A kit file is under 1 KiB.
pub const MAX_KIT: usize = 8 * 1024;

pub fn passphrase_problem(p: &str) -> Option<&'static str> {
    let p = p.trim();
    if p.chars().count() < MIN_PASSPHRASE {
        Some("Use at least 16 characters")
    } else if p.len() > MAX_PASSPHRASE {
        Some("Use at most 512 bytes")
    } else {
        None
    }
}

/// White space around it is not part of the passphrase: it comes with copying.
fn locked_with(passphrase: &str, salt: &[u8]) -> Result<Zeroizing<[u8; 32]>> {
    let params = Params::new(MEMORY_KIB, PASSES, 1, Some(32)).map_err(|e| anyhow!("argon2: {e}"))?;
    let mut key = Zeroizing::new([0u8; 32]);
    Argon2::new(Algorithm::Argon2id, Version::V0x13, params).hash_password_into(passphrase.trim().as_bytes(), salt, &mut key[..]).map_err(|e| anyhow!("argon2: {e}"))?;
    Ok(key)
}

pub fn make(root: &RootKey, passphrase: &str, made_ms: u64) -> Result<String> {
    if let Some(p) = passphrase_problem(passphrase) {
        return Err(anyhow!(p));
    }
    let salt: [u8; 16] = rand::random();
    let head = [&root.id_bytes()[..], &made_ms.to_be_bytes(), &salt].concat();
    let sealed = seal(&*locked_with(passphrase, &salt)?, root.secret(), &aad(&head))?;
    let token = URL_SAFE_NO_PAD.encode([head, sealed].concat());
    let lines = token.as_bytes().chunks(64).map(|c| std::str::from_utf8(c).expect("base64 is ASCII")).collect::<Vec<_>>().join("\n");
    Ok(format!(
        "OpTermix recovery kit {}\n\nThis file and its passphrase open the SSH vault of your Hub when its vault key is lost.\nKeep it away from the Hub and its backups, and the passphrase in another place.\n\n{MARK}\n{lines}.\n",
        root.short()
    ))
}

fn aad(head: &[u8]) -> Vec<u8> {
    [MARK.as_bytes(), head].concat()
}

/// Line breaks and spaces inside the text do not matter: a printed kit can be typed in.
fn parse(text: &str) -> Result<Vec<u8>> {
    ensure!(text.len() <= MAX_KIT, "This is not a recovery kit");
    let rest = text.split_once(MARK).map(|(_, r)| r).ok_or_else(|| anyhow!("This is not a recovery kit"))?;
    let token: String = rest.split('.').next().unwrap_or_default().chars().filter(|c| !c.is_whitespace()).collect();
    let bytes = URL_SAFE_NO_PAD.decode(token).map_err(|_| anyhow!("This recovery kit is damaged"))?;
    ensure!(bytes.len() == LEN, "This recovery kit is damaged");
    Ok(bytes)
}

/// The root key in `text`. A wrong passphrase and a damaged file look the same.
pub fn unlock(text: &str, passphrase: &str) -> Result<RootKey> {
    let bytes = parse(text)?;
    ensure!(passphrase.len() <= MAX_PASSPHRASE + 64, "The passphrase does not open this kit, or the file is damaged");
    let (head, sealed) = bytes.split_at(HEAD);
    let secret = open(&*locked_with(passphrase, &head[16..])?, sealed, &aad(head)).map_err(|_| anyhow!("The passphrase does not open this kit, or the file is damaged"))?;
    let root = RootKey::from_secret(&secret)?;
    ensure!(root.id_bytes()[..] == head[..8], "This recovery kit is damaged");
    Ok(root)
}

#[cfg(test)]
mod tests {
    use super::*;

    const PASS: &str = "copper lantern orbit velvet";

    #[test]
    fn a_kit_opens_with_its_passphrase_only_and_not_when_changed() {
        let root = RootKey::generate();
        let kit = make(&root, PASS, 1_798_000_000_000).unwrap();
        assert_eq!(unlock(&kit, PASS).unwrap().id(), root.id());
        // Pasted passphrase with a line break; a printed kit typed in with other line breaks.
        let retyped = kit.replace('\n', "\r\n  ");
        assert_eq!(unlock(&retyped, &format!(" {PASS}\n")).unwrap().secret(), root.secret());
        assert!(unlock(&kit, "copper lantern orbit velvex").err().unwrap().to_string().contains("does not open"));
        // One changed character of the id, the time, the salt or the sealed key.
        let at = kit.find(MARK).unwrap() + MARK.len() + 1;
        for i in [0, 12, 30, 100] {
            let mut b = kit.clone().into_bytes();
            let k = at + i + i / 64;
            b[k] = if b[k] == b'A' { b'B' } else { b'A' };
            assert!(unlock(std::str::from_utf8(&b).unwrap(), PASS).is_err(), "changed at {i}");
        }
        assert!(!kit.contains(&hex::encode(root.secret())) && !kit.contains(&URL_SAFE_NO_PAD.encode(root.secret())));
    }

    #[test]
    fn short_passphrases_and_other_files_are_refused_before_any_work() {
        let root = RootKey::generate();
        assert!(make(&root, "   fifteen chars   ", 0).unwrap_err().to_string().contains("16"));
        assert!(make(&root, &"x".repeat(513), 0).is_err());
        for t in ["", "hello", "optermix-kit-v2.AAAA.", "optermix-kit-v1.AAAA.", "optermix-kit-v1.%%%."] {
            assert!(parse(t).is_err(), "{t}");
        }
        assert!(parse(&format!("{MARK}{}", "A".repeat(MAX_KIT))).is_err());
    }
}
