//! M13-S8 (#113): the second factor. Six digits from an authenticator app (RFC 6238: SHA-1, 30 s, what every app supports), or a
//! single-use recovery code. The app's secret is encrypted under a key made from `hub.key`, so a stolen database gives no codes and
//! the encrypted copy of `hub.key` is all a restore needs. Only a Hub on PostgreSQL has a second factor.

use anyhow::{Result, anyhow, ensure};
use ring::aead::{AES_256_GCM, Aad, LessSafeKey, NONCE_LEN, Nonce, UnboundKey};
use ring::hkdf::{HKDF_SHA256, Salt};
use ring::hmac;
use sha2::{Digest, Sha256};

pub const STEP_S: u64 = 30;
/// A code of the step before or after is taken too: clocks differ.
const DRIFT: u64 = 1;
const SECRET_LEN: usize = 20;
pub const RECOVERY_CODES: usize = 10;
/// Crockford's alphabet: no I, L, O, U.
const LETTERS: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";

/// Seals the secrets of the authenticator apps.
pub struct Sealer(LessSafeKey);

impl std::fmt::Debug for Sealer {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Sealer")
    }
}

impl Sealer {
    pub fn new(hub_seed: &[u8; 32]) -> Sealer {
        let info: [&[u8]; 1] = [b"optermix/second-factor/v1"];
        let prk = Salt::new(HKDF_SHA256, b"").extract(hub_seed);
        let key = prk.expand(&info, &AES_256_GCM).expect("32 bytes of HKDF-SHA256");
        Sealer(LessSafeKey::new(UnboundKey::from(key)))
    }

    /// `owner` binds the result to its row: moved to another one it does not open.
    pub fn seal(&self, secret: &[u8], owner: &str) -> Result<Vec<u8>> {
        let nonce: [u8; NONCE_LEN] = rand::random();
        let mut data = secret.to_vec();
        self.0.seal_in_place_append_tag(Nonce::assume_unique_for_key(nonce), Aad::from(owner.as_bytes()), &mut data).map_err(|_| anyhow!("cannot encrypt"))?;
        Ok([&nonce[..], &data].concat())
    }

    pub fn open(&self, sealed: &[u8], owner: &str) -> Result<Vec<u8>> {
        ensure!(sealed.len() > NONCE_LEN, "a second factor that is too short");
        let (nonce, data) = sealed.split_at(NONCE_LEN);
        let mut data = data.to_vec();
        let n = self.0.open_in_place(Nonce::try_assume_unique_for_key(nonce).map_err(|_| anyhow!("nonce"))?, Aad::from(owner.as_bytes()), &mut data).map_err(|_| anyhow!("the second factor does not open: hub.key is not the one it was made with"))?.len();
        data.truncate(n);
        Ok(data)
    }
}

pub fn new_secret() -> [u8; SECRET_LEN] {
    rand::random()
}

fn digits(secret: &[u8], step: u64) -> String {
    let mac = hmac::sign(&hmac::Key::new(hmac::HMAC_SHA1_FOR_LEGACY_USE_ONLY, secret), &step.to_be_bytes());
    let m = mac.as_ref();
    let at = (m[m.len() - 1] & 0xf) as usize;
    let n = u32::from_be_bytes([m[at] & 0x7f, m[at + 1], m[at + 2], m[at + 3]]);
    format!("{:06}", n % 1_000_000)
}

/// The step `code` belongs to, when it is right now and newer than `last` (a code works once).
pub fn step_of(secret: &[u8], code: &str, now_s: u64, last: u64) -> Option<u64> {
    let now = now_s / STEP_S;
    // Every step is compared, whichever matches.
    (now.saturating_sub(DRIFT)..=now + DRIFT).fold(None, |hit, s| if same(&digits(secret, s), code) && s > last { Some(s) } else { hit })
}

fn same(a: &str, b: &str) -> bool {
    a.len() == b.len() && a.bytes().zip(b.bytes()).fold(0, |d, (x, y)| d | (x ^ y)) == 0
}

/// RFC 4648, without padding: what authenticator apps take.
pub fn base32(bytes: &[u8]) -> String {
    const A: &[u8; 32] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    let (mut out, mut buf, mut bits) = (String::new(), 0u32, 0);
    for b in bytes {
        buf = (buf << 8) | u32::from(*b);
        bits += 8;
        while bits >= 5 {
            bits -= 5;
            out.push(A[(buf >> bits & 31) as usize] as char);
        }
    }
    if bits > 0 {
        out.push(A[(buf << (5 - bits) & 31) as usize] as char);
    }
    out
}

/// The address an authenticator app reads from a QR code.
pub fn otpauth_uri(secret: &[u8], hub: &str, person: &str) -> String {
    let e = |s: &str| s.bytes().map(|b| if b.is_ascii_alphanumeric() || b"-._~".contains(&b) { (b as char).to_string() } else { format!("%{b:02X}") }).collect::<String>();
    format!("otpauth://totp/{0}:{1}?secret={2}&issuer={0}&algorithm=SHA1&digits=6&period={STEP_S}", e(&format!("OpTermix {hub}")), e(person), base32(secret))
}

/// `ABCD-EFGH-JKMN-PQRS`: 80 random bits.
pub fn new_recovery_code() -> String {
    let raw: [u8; 16] = rand::random();
    raw.chunks(4).map(|c| c.iter().map(|b| LETTERS[(b & 31) as usize] as char).collect::<String>()).collect::<Vec<_>>().join("-")
}

/// What is stored of a recovery code; `None` when `code` cannot be one. 80 random bits need no slow hash.
pub fn recovery_hash(code: &str) -> Option<[u8; 32]> {
    let c: String = code.chars().filter(|c| !matches!(c, '-' | ' ')).map(|c| match c.to_ascii_uppercase() { 'I' | 'L' => '1', 'O' => '0', c => c }).collect();
    (c.len() == 16 && c.bytes().all(|b| LETTERS.contains(&b))).then(|| Sha256::digest(c).into())
}

/// Six digits, written with or without a space in the middle.
pub fn app_code(code: &str) -> Option<String> {
    let c: String = code.chars().filter(|c| !c.is_whitespace()).collect();
    (c.len() == 6 && c.bytes().all(|b| b.is_ascii_digit())).then_some(c)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// RFC 6238 appendix B (SHA-1; the last six of its eight digits), and its base32 of RFC 4648.
    #[test]
    fn codes_are_those_of_the_standard() {
        let s = b"12345678901234567890";
        for (t, want) in [(59, "287082"), (1_111_111_109, "081804"), (1_111_111_111, "050471"), (1_234_567_890, "005924"), (2_000_000_000, "279037"), (20_000_000_000, "353130")] {
            assert_eq!((digits(s, t / 30).as_str(), step_of(s, want, t, 0)), (want, Some(t / 30)));
        }
        assert_eq!((base32(b"foobar"), base32(b"fooba"), base32(b"f")), ("MZXW6YTBOI".into(), "MZXW6YTB".into(), "MY".into()));
    }

    #[test]
    fn a_code_works_once_and_not_for_long() {
        let (s, t) = (new_secret(), 1_960_000_000);
        let c = digits(&s, t / 30);
        assert_eq!(step_of(&s, &c, t + 30, 0), Some(t / 30), "the step before");
        assert_eq!((step_of(&s, &c, t, t / 30), step_of(&s, &c, t + 61, 0), step_of(&s, "12345", t, 0)), (None, None, None));
    }

    #[test]
    fn secrets_open_only_with_their_key_in_their_place() {
        let (a, b, s) = (Sealer::new(&[1; 32]), Sealer::new(&[2; 32]), new_secret());
        let sealed = a.seal(&s, "one").unwrap();
        assert_eq!(a.open(&sealed, "one").unwrap(), s);
        assert!(b.open(&sealed, "one").is_err() && a.open(&sealed, "two").is_err() && a.open(&sealed[..20], "one").is_err());
        assert!(!sealed.windows(8).any(|w| s.windows(8).any(|x| x == w)) && a.seal(&s, "one").unwrap() != sealed);
    }

    #[test]
    fn recovery_codes_forgive_how_they_are_typed() {
        let c = new_recovery_code();
        assert_eq!((c.len(), recovery_hash(&c)), (19, recovery_hash(&format!(" {} ", c.to_lowercase().replace('-', " ")))));
        assert_eq!(recovery_hash("OOOO-IIII-LLLL-2222"), recovery_hash("0000-1111-1111-2222"));
        assert!(recovery_hash("0000").is_none() && recovery_hash("UUUU-UUUU-UUUU-UUUU").is_none() && app_code("123 456").as_deref() == Some("123456") && app_code("12345a").is_none());
        assert_eq!(otpauth_uri(b"12345678901234567890", "My Hub", "me"), "otpauth://totp/OpTermix%20My%20Hub:me?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=OpTermix%20My%20Hub&algorithm=SHA1&digits=6&period=30");
    }
}
