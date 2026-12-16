//! HERDR REA M12-S2 (#97): the one herdr-core this OpTermix build installs.
//!
//! "Install it for me" (Linux, Windows, and inside WSL) and "Update herdr-core"
//! fetch exactly the archive pinned below, check its SHA-256 and the binary's
//! SHA-256 (and, on Windows, the binary's Authenticode signer), and only then
//! put it in place. No installer script is piped to a shell, no `latest` is
//! asked for, and `HERDR_RELEASES_URL` is never read here.
//!
//! Every value below is a pin of `upstream/upstream-lock.toml`: `scripts/upstream-pins check`
//! (CI job "upstream-pins") fails when one differs, and `scripts/upstream-pins write`
//! rewrites them from the lock. Change the lock, never these lines alone.

use std::path::{Path, PathBuf};
use std::process::Stdio;

/// The herdr-core version this build installs (the lock's `herdr-core` version).
pub const VERSION: &str = "0.1.23";
/// When OpTermix last checked upstream for this pin (the lock's `last_checked`; M12-S7 shows it).
pub const LAST_CHECKED: &str = "2026-12-16";
const LINUX_X86_64_URL: &str = "https://releases.herdr.dev/core/0.1.23/herdr-core-linux-x86_64.tar.gz";
const LINUX_X86_64_SHA256: &str = "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d";
const LINUX_X86_64_BINARY_SHA256: &str = "10efdba04b80f46be9c13a68fc28f9293084456f778f60c49f1ed0e4e6eedbee";
#[cfg_attr(not(windows), allow(dead_code))]
const WINDOWS_X86_64_URL: &str = "https://releases.herdr.dev/core/0.1.23/herdr-core-windows-x86_64.zip";
#[cfg_attr(not(windows), allow(dead_code))]
const WINDOWS_X86_64_SHA256: &str = "453e31fdb4827b087ae0e8e596e73882fe66be0d6c9e9d27afe4a90f8b31d723";
#[cfg_attr(not(windows), allow(dead_code))]
const WINDOWS_X86_64_BINARY_SHA256: &str = "8694237ae5e205e4c625aa1dbb8d3eb232f4d14e8b718ef7015f276c53d0a50a";

/// The Authenticode signer every Windows herdr-core must carry (design/architecture/EXECUTION-PLANE.md
/// section 13; design/upstream/UPSTREAM-INTEGRATION-PLAN.md). PowerShell writes the state as `S=`.
const WINDOWS_SIGNER: [(&str, &str); 5] = [("CN", "herdr"), ("O", "herdr"), ("L", "Wilmington"), ("ST", "Delaware"), ("C", "US")];
const WINDOWS_ROOT: &str = "CN=Microsoft Identity Verification Root Certificate Authority 2020";

/// One pinned archive: where it is, what it and its binary hash to.
#[derive(Clone, Debug)]
pub struct Pin {
    pub version: String,
    pub url: String,
    pub sha256: String,
    pub binary_sha256: String,
    /// The core's file name inside the archive.
    pub binary: &'static str,
    /// Check the binary's Authenticode signature (Windows archives).
    pub signed: bool,
}

/// The Linux x86-64 archive: Linux hosts and WSL distributions.
pub fn linux() -> Pin {
    Pin {
        version: VERSION.into(),
        url: LINUX_X86_64_URL.into(),
        sha256: LINUX_X86_64_SHA256.into(),
        binary_sha256: LINUX_X86_64_BINARY_SHA256.into(),
        binary: "herdr-core",
        signed: false,
    }
}

/// The archive for this machine, or why there is none.
pub fn host() -> Result<Pin, String> {
    match (std::env::consts::OS, std::env::consts::ARCH) {
        ("linux", "x86_64") => Ok(linux()),
        #[cfg(windows)]
        ("windows", "x86_64") => Ok(Pin {
            version: VERSION.into(),
            url: WINDOWS_X86_64_URL.into(),
            sha256: WINDOWS_X86_64_SHA256.into(),
            binary_sha256: WINDOWS_X86_64_BINARY_SHA256.into(),
            binary: "herdr-core.exe",
            signed: true,
        }),
        (os, arch) => Err(format!("OpTermix has no pinned herdr-core for {os}-{arch}; choose one you installed yourself")),
    }
}

/// Where OpTermix keeps the cores it installs: `%LOCALAPPDATA%\OpTermix\core` on Windows,
/// `$XDG_DATA_HOME/optermix/core` (or `~/.local/share/optermix/core`) elsewhere. One folder
/// per version, holding the archive's files as published.
pub fn root() -> PathBuf {
    if cfg!(windows) {
        let local = std::env::var_os("LOCALAPPDATA").map(PathBuf::from).unwrap_or_else(|| crate::mods::home().join("AppData/Local"));
        return local.join("OpTermix").join("core");
    }
    let data = std::env::var_os("XDG_DATA_HOME").map(PathBuf::from).filter(|p| p.is_absolute()).unwrap_or_else(|| crate::mods::home().join(".local/share"));
    data.join("optermix").join("core")
}

/// A work folder that removes itself, whatever happens.
pub struct Work(PathBuf);

impl Work {
    pub fn new(parent: &Path) -> Result<Self, String> {
        let nanos = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
        let dir = parent.join(format!(".download-{}-{nanos}", std::process::id()));
        std::fs::create_dir_all(&dir).map_err(|e| format!("{}: {e}", dir.display()))?;
        Ok(Self(dir))
    }

    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for Work {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

/// Downloads `pin` into `work`, checks the archive, unpacks it and checks the binary.
/// Ok: the folder holding the archive's files. Nothing outside `work` is written.
pub fn fetch(pin: &Pin, work: &Path) -> Result<PathBuf, String> {
    let archive = work.join(if pin.url.ends_with(".zip") { "core.zip" } else { "core.tar.gz" });
    // Only https in a build; tests also read a local file. --proto keeps redirects on https too.
    let proto = if cfg!(test) { "=https,file" } else { "=https" };
    let out = crate::spawn::command(crate::update::system("curl"))
        .args(["--proto", proto, "--proto-redir", "=https", "--tlsv1.2", "-fsSL", "--max-time", "600", "-o"])
        .arg(&archive)
        .arg(&pin.url)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("cannot run curl: {e}"))?;
    if !out.status.success() {
        return Err(format!("cannot download herdr-core {}: {}", pin.version, String::from_utf8_lossy(&out.stderr).trim()));
    }
    let bytes = std::fs::read(&archive).map_err(|e| format!("{}: {e}", archive.display()))?;
    if crate::update::sha256(&bytes) != pin.sha256 {
        return Err(format!("the herdr-core {} download is not the pinned file (archive checksum mismatch); nothing was installed", pin.version));
    }
    drop(bytes);
    let unpacked = work.join("unpacked");
    std::fs::create_dir_all(&unpacked).map_err(|e| format!("{}: {e}", unpacked.display()))?;
    // tar reads .tar.gz (GNU and bsdtar) and .zip (Windows' own bsdtar) from the checked file.
    let out = crate::spawn::command(crate::update::system("tar"))
        .arg("-xf")
        .arg(&archive)
        .arg("-C")
        .arg(&unpacked)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("cannot run tar: {e}"))?;
    if !out.status.success() {
        return Err(format!("cannot unpack herdr-core {}: {}", pin.version, String::from_utf8_lossy(&out.stderr).trim()));
    }
    let _ = std::fs::remove_file(&archive);
    let bin = unpacked.join(pin.binary);
    let meta = std::fs::symlink_metadata(&bin).map_err(|_| format!("the herdr-core {} archive has no {}", pin.version, pin.binary))?;
    if !meta.is_file() {
        return Err(format!("{} in the herdr-core {} archive is not a plain file", pin.binary, pin.version));
    }
    let bytes = std::fs::read(&bin).map_err(|e| format!("{}: {e}", bin.display()))?;
    if crate::update::sha256(&bytes) != pin.binary_sha256 {
        return Err(format!("{} in the herdr-core {} archive is not the pinned binary (checksum mismatch); nothing was installed", pin.binary, pin.version));
    }
    if pin.signed {
        check_signature(&bin)?;
    }
    Ok(unpacked)
}

/// Installs `pin` as `root/<version>` and returns its binary. A failed download or check leaves
/// `root/<version>` as it was; an installed folder that is not this pin is replaced.
pub fn install_into(pin: &Pin, root: &Path) -> Result<PathBuf, String> {
    std::fs::create_dir_all(root).map_err(|e| format!("{}: {e}", root.display()))?;
    let dest = root.join(&pin.version);
    let installed = dest.join(pin.binary);
    if std::fs::read(&installed).is_ok_and(|b| crate::update::sha256(&b) == pin.binary_sha256) {
        return Ok(installed);
    }
    let work = Work::new(root)?;
    let unpacked = fetch(pin, work.path())?;
    let old = work.path().join("replaced");
    if dest.exists() {
        std::fs::rename(&dest, &old).map_err(|e| format!("cannot replace {}: {e}", dest.display()))?;
    }
    if let Err(e) = std::fs::rename(&unpacked, &dest) {
        if old.exists() {
            let _ = std::fs::rename(&old, &dest);
        }
        return Err(format!("cannot install herdr-core into {}: {e}", dest.display()));
    }
    Ok(installed)
}

/// Installs this machine's pinned core into OpTermix's own folder, then checks it runs as that version.
pub fn install() -> Result<PathBuf, String> {
    let pin = host()?;
    let bin = install_into(&pin, &root())?;
    match crate::core_bin::version(&bin) {
        Some(v) if v == format!("hc {}", pin.version) => Ok(bin),
        Some(v) => Err(format!("installed, but {} says {v}, not hc {}", bin.display(), pin.version)),
        None => Err("installed, but herdr-core doesn't run".into()),
    }
}

/// What Windows says about a file's Authenticode signature, as `signature_ok` reads it.
#[cfg(windows)]
fn check_signature(bin: &Path) -> Result<(), String> {
    // The path goes in by the environment, so no quoting reaches the script.
    const SCRIPT: &str = r#"$s = Get-AuthenticodeSignature -LiteralPath $env:OPTERMIX_SIGNED_FILE
$root = ''
if ($s.SignerCertificate) {
  $c = New-Object System.Security.Cryptography.X509Certificates.X509Chain
  [void]$c.Build($s.SignerCertificate)
  if ($c.ChainElements.Count -gt 0) { $root = $c.ChainElements[$c.ChainElements.Count - 1].Certificate.Subject }
}
[pscustomobject]@{ status = [string]$s.Status; subject = [string]$s.SignerCertificate.Subject; root = [string]$root; timestamped = [bool]$s.TimeStamperCertificate } | ConvertTo-Json -Compress"#;
    // Windows PowerShell 5.1 with PowerShell 7's PSModulePath (an app or test started from pwsh)
    // loads the wrong Security module and has no Get-AuthenticodeSignature: use its own default.
    let out = crate::spawn::command("powershell")
        .args(["-NoProfile", "-NonInteractive", "-Command", SCRIPT])
        .env("OPTERMIX_SIGNED_FILE", bin)
        .env_remove("PSModulePath")
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("cannot check the herdr-core signature: {e}"))?;
    let text = String::from_utf8_lossy(&out.stdout);
    let errors = String::from_utf8_lossy(&out.stderr).trim().to_owned();
    let found: serde_json::Value = serde_json::from_str(text.trim()).map_err(|_| format!("cannot read the herdr-core signature: {errors}"))?;
    signature_ok(&found).map_err(|e| if errors.is_empty() { e } else { format!("{e} ({errors})") })
}

#[cfg(not(windows))]
fn check_signature(_bin: &Path) -> Result<(), String> {
    Err("an Authenticode signature can only be checked on Windows".into())
}

/// A valid, timestamped signature by the pinned signer, chaining to the pinned root.
#[cfg_attr(not(any(windows, test)), allow(dead_code))]
fn signature_ok(found: &serde_json::Value) -> Result<(), String> {
    let text = |key: &str| found.get(key).and_then(|v| v.as_str()).unwrap_or_default();
    if text("status") != "Valid" {
        return Err(format!("herdr-core is not validly signed (Authenticode status {}); nothing was installed", if text("status").is_empty() { "unknown" } else { text("status") }));
    }
    let mut subject = distinguished_name(text("subject"));
    subject.sort();
    let mut want: Vec<(String, String)> = WINDOWS_SIGNER.iter().map(|(k, v)| ((*k).to_owned(), (*v).to_owned())).collect();
    want.sort();
    if subject != want {
        return Err(format!("herdr-core is signed by {:?}, not the pinned signer; nothing was installed", text("subject")));
    }
    if !distinguished_name(text("root")).contains(&("CN".to_owned(), WINDOWS_ROOT.trim_start_matches("CN=").to_owned())) {
        return Err(format!("the herdr-core signature does not chain to {WINDOWS_ROOT}; nothing was installed"));
    }
    if found.get("timestamped").and_then(|v| v.as_bool()) != Some(true) {
        return Err("the herdr-core signature has no timestamp; nothing was installed".into());
    }
    Ok(())
}

/// `CN=a, O=b, S=c` as (key, value) pairs; PowerShell's `S` is the state, `ST` elsewhere.
fn distinguished_name(dn: &str) -> Vec<(String, String)> {
    dn.split(',')
        .filter_map(|part| part.trim().split_once('='))
        .map(|(k, v)| {
            let k = k.trim().to_ascii_uppercase();
            (if k == "S" { "ST".to_owned() } else { k }, v.trim().trim_matches('"').to_owned())
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A fresh folder holding a `.tar.gz` with a fake `herdr-core` that says `hc <version>`.
    #[cfg(unix)]
    fn fixture(test: &str, version: &str) -> (PathBuf, Pin) {
        use std::os::unix::fs::PermissionsExt;
        let root = std::env::temp_dir().join(format!("optermix-core-pin-{test}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        let src = root.join("src");
        std::fs::create_dir_all(&src).unwrap();
        let bin = src.join("herdr-core");
        std::fs::write(&bin, format!("#!/bin/sh\n[ \"$1\" = --version ] && echo 'hc {version}'\n")).unwrap();
        std::fs::set_permissions(&bin, std::fs::Permissions::from_mode(0o755)).unwrap();
        std::fs::write(src.join("LICENSE"), "test\n").unwrap();
        let archive = root.join("core.tar.gz");
        let ok = std::process::Command::new("tar").arg("-czf").arg(&archive).arg("-C").arg(&src).args(["herdr-core", "LICENSE"]).status().unwrap();
        assert!(ok.success());
        let pin = Pin {
            version: version.into(),
            url: format!("file://{}", archive.display()),
            sha256: crate::update::sha256(&std::fs::read(&archive).unwrap()),
            binary_sha256: crate::update::sha256(&std::fs::read(&bin).unwrap()),
            binary: "herdr-core",
            signed: false,
        };
        (root, pin)
    }

    #[test]
    fn the_pins_are_https_and_sha256() {
        let mut pins = vec![linux()];
        pins.extend(host().ok());
        for pin in pins {
            assert!(pin.url.starts_with("https://releases.herdr.dev/core/"), "{}", pin.url);
            assert!(pin.url.contains(&format!("/{}/", pin.version)), "a versioned URL, never latest: {}", pin.url);
            for hash in [&pin.sha256, &pin.binary_sha256] {
                assert!(hash.len() == 64 && hash.bytes().all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase()), "{hash}");
            }
        }
        assert_eq!(VERSION, crate::hc::core_min(), "the desktop needs exactly the core it installs (lock desktop_min_supported)");
    }

    #[cfg(unix)]
    #[test]
    fn installs_the_pinned_archive_into_its_version_folder() {
        let (root, pin) = fixture("ok", "9.9.1");
        let cores = root.join("cores");
        let bin = install_into(&pin, &cores).unwrap();
        assert_eq!(bin, cores.join("9.9.1/herdr-core"));
        assert_eq!(crate::core_bin::version(&bin).as_deref(), Some("hc 9.9.1"));
        assert!(cores.join("9.9.1/LICENSE").is_file());
        // Installed already: nothing is downloaded again (the archive is gone).
        std::fs::remove_file(root.join("core.tar.gz")).unwrap();
        assert_eq!(install_into(&pin, &cores).unwrap(), bin);
        let left: Vec<_> = std::fs::read_dir(&cores).unwrap().map(|e| e.unwrap().file_name()).collect();
        assert_eq!(left, ["9.9.1"], "no work folder is left behind");
        std::fs::remove_dir_all(root).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn a_tampered_archive_or_binary_installs_nothing() {
        let (root, pin) = fixture("tampered", "9.9.2");
        let cores = root.join("cores");
        for (what, bad) in [
            ("archive", Pin { sha256: "0".repeat(64), ..pin.clone() }),
            ("binary", Pin { binary_sha256: "0".repeat(64), ..pin.clone() }),
            ("missing binary", Pin { binary: "hc", ..pin.clone() }),
        ] {
            let err = install_into(&bad, &cores).unwrap_err();
            assert!(err.contains("nothing was installed") || err.contains("has no hc"), "{what}: {err}");
            assert_eq!(std::fs::read_dir(&cores).unwrap().count(), 0, "{what}: the core folder stays empty");
        }
        std::fs::remove_dir_all(root).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn a_different_core_in_the_version_folder_is_replaced_only_by_a_checked_one() {
        let (root, pin) = fixture("replace", "9.9.3");
        let cores = root.join("cores");
        std::fs::create_dir_all(cores.join("9.9.3")).unwrap();
        std::fs::write(cores.join("9.9.3/herdr-core"), "someone else's").unwrap();
        let bad = Pin { sha256: "0".repeat(64), ..pin.clone() };
        assert!(install_into(&bad, &cores).is_err());
        assert_eq!(std::fs::read_to_string(cores.join("9.9.3/herdr-core")).unwrap(), "someone else's", "a failed check keeps what was there");
        let bin = install_into(&pin, &cores).unwrap();
        assert_eq!(crate::update::sha256(&std::fs::read(&bin).unwrap()), pin.binary_sha256);
        std::fs::remove_dir_all(root).unwrap();
    }

    /// Windows-native (CI desktop-windows, `--ignored`): the real pinned zip, downloaded by the job
    /// to OPTERMIX_TEST_CORE_ZIP, installs through the hash and Authenticode checks; an unsigned
    /// exe and an exe of another signer are refused by the same check.
    #[cfg(windows)]
    #[test]
    #[ignore]
    fn the_pinned_windows_core_installs_and_other_signatures_are_refused() {
        let zip = std::env::var("OPTERMIX_TEST_CORE_ZIP").expect("OPTERMIX_TEST_CORE_ZIP: the pinned zip");
        let mut pin = host().unwrap();
        pin.url = format!("file:///{}", zip.replace('\\', "/"));
        let root = std::env::temp_dir().join(format!("optermix-core-pin-win-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        let bin = install_into(&pin, &root).unwrap();
        assert!(root.join(VERSION).join("conpty").is_dir(), "the whole archive is installed beside the exe");
        assert_eq!(crate::core_bin::version(&bin).as_deref(), Some("hc 0.1.22"));
        check_signature(&bin).unwrap();
        let unsigned = std::env::current_exe().unwrap();
        assert!(check_signature(&unsigned).is_err(), "an unsigned exe is refused");
        let windir = std::env::var("SystemRoot").unwrap_or_else(|_| r"C:\Windows".into());
        let other = Path::new(&windir).join("System32").join("WindowsPowerShell").join("v1.0").join("powershell.exe");
        assert!(check_signature(&other).unwrap_err().contains("not the pinned signer"), "another signer is refused");
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn only_a_valid_timestamped_signature_by_the_pinned_signer_passes() {
        let good = serde_json::json!({
            "status": "Valid",
            "subject": "CN=herdr, O=herdr, L=Wilmington, S=Delaware, C=US",
            "root": "CN=Microsoft Identity Verification Root Certificate Authority 2020, O=Microsoft Corporation, L=Redmond, S=Washington, C=US",
            "timestamped": true,
        });
        assert_eq!(signature_ok(&good), Ok(()));
        let with = |key: &str, value: serde_json::Value| {
            let mut v = good.clone();
            v[key] = value;
            v
        };
        for (what, found) in [
            ("unsigned", with("status", "NotSigned".into())),
            ("broken", with("status", "HashMismatch".into())),
            ("no status", serde_json::json!({})),
            ("another signer", with("subject", "CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond, S=Washington, C=US".into())),
            ("a lookalike signer", with("subject", "CN=herdr, O=herdr, L=Wilmington, S=Delaware, C=US, OU=extra".into())),
            ("another root", with("root", "CN=Microsoft Root Certificate Authority 2010, O=Microsoft Corporation".into())),
            ("no timestamp", with("timestamped", false.into())),
        ] {
            assert!(signature_ok(&found).is_err(), "{what} must be refused");
        }
    }
}
