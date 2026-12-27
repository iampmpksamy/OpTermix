//! M15-S1 (#124): the SSH vault as a process of its own (`optermix-hub vault <folder> <socket> <uid of the Hub>`).
//!
//! It is the only one that reads the root key. It has no network and no database: the Hub sends what it stores (wrapped keys, key ids)
//! over a Unix socket and gets wrapped keys back, never a key in the clear. The one thing that leaves it with the root key inside is a
//! recovery kit, encrypted with a passphrase the vault does not keep. Requests and answers are one line of JSON each.
//!
//! The socket answers only the user the Hub runs as. That user also runs the terminals of the Hub's own machine, so somebody with such
//! a terminal can ask the vault what the Hub can ask: no answer may therefore carry a key.

pub mod keys;
pub mod kit;

use anyhow::{Context, Result, anyhow, ensure};
use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use keys::{Folder, RootKey};
use serde::{Deserialize, Serialize};
use std::path::Path;
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, AsyncReadExt, AsyncWriteExt, BufReader};
use tokio::net::{UnixListener, UnixStream};
use zeroize::Zeroizing;

/// One request or answer; also the most organization keys of one re-wrap, about 2000.
const MAX_LINE: u64 = 256 * 1024;
const MAX_CONNECTIONS: usize = 16;
const IDLE: Duration = Duration::from_secs(30);

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case", deny_unknown_fields)]
enum Request {
    Status {},
    /// A new root key with its kit. It is used for nothing until the kit was opened once.
    Create { passphrase: Zeroizing<String>, now_ms: u64 },
    /// Opens a kit whose key is here: the person's copy works.
    Check { kit: Zeroizing<String>, passphrase: Zeroizing<String> },
    /// Puts back the key the database names (`id`) from its kit.
    Restore { id: String, kit: Zeroizing<String>, passphrase: Zeroizing<String> },
    NewOrgKey { id: String, org: String },
    Rewrap { from: String, to: String, keys: Vec<Wrapped> },
    /// A key whose kit was never opened goes: nothing can have used it.
    Discard { id: String },
    /// The database uses `id` now: the others go.
    KeepOnly { id: String },
}

#[derive(Serialize, Deserialize, Debug, PartialEq)]
pub struct Wrapped {
    pub org: String,
    pub wrapped: String,
}

#[derive(Serialize)]
struct KeyState {
    id: String,
    checked: bool,
}

#[derive(Serialize)]
#[serde(untagged)]
enum Answer {
    Status { keys: Vec<KeyState> },
    Created { id: String, kit: String },
    Id { id: String },
    Key { wrapped: String },
    Keys { keys: Vec<Wrapped> },
    Removed { removed: usize },
    Error { error: String },
}

struct Vault {
    folder: Folder,
    /// One request at a time: the files, and the 64 MiB of a passphrase.
    turn: Mutex<()>,
}

fn org_ok(org: &str) -> Result<()> {
    ensure!((1..=64).contains(&org.len()) && org.bytes().all(|c| c.is_ascii_alphanumeric() || c == b'_' || c == b'-'), "not an organization id");
    Ok(())
}

impl Vault {
    /// A key that may be used: here, and its kit was opened once.
    fn usable(&self, id: &str) -> Result<RootKey> {
        let k = self.folder.load(id)?;
        ensure!(self.folder.checked(id), "The recovery kit was not checked yet");
        Ok(k)
    }

    fn answer(&self, r: Request) -> Result<Answer> {
        let _turn = self.turn.lock().unwrap_or_else(|p| p.into_inner());
        let b64 = |w: Vec<u8>| URL_SAFE_NO_PAD.encode(w);
        Ok(match r {
            Request::Status {} => Answer::Status { keys: self.folder.ids()?.into_iter().map(|id| KeyState { checked: self.folder.checked(&id), id }).collect() },
            Request::Create { passphrase, now_ms } => {
                let root = RootKey::generate();
                let kit = kit::make(&root, &passphrase, now_ms)?;
                self.folder.store(&root)?;
                Answer::Created { id: root.id(), kit }
            }
            Request::Check { kit, passphrase } => {
                let id = kit::unlock(&kit, &passphrase)?.id();
                self.folder.load(&id).map_err(|_| anyhow!("This is the kit {} of another vault key", id[..4].to_uppercase()))?;
                self.folder.mark_checked(&id)?;
                Answer::Id { id }
            }
            Request::Restore { id, kit, passphrase } => {
                let root = kit::unlock(&kit, &passphrase)?;
                ensure!(root.id() == id, "This is the kit {}; the vault needs another one", root.short());
                self.folder.store(&root)?;
                self.folder.mark_checked(&id)?;
                Answer::Id { id }
            }
            Request::NewOrgKey { id, org } => {
                org_ok(&org)?;
                Answer::Key { wrapped: b64(self.usable(&id)?.new_org_key(&org)?) }
            }
            Request::Rewrap { from, to, keys } => {
                let (from, to) = (self.usable(&from)?, self.usable(&to)?);
                let keys = keys
                    .into_iter()
                    .map(|k| {
                        org_ok(&k.org)?;
                        let old = URL_SAFE_NO_PAD.decode(&k.wrapped).map_err(|_| anyhow!("not a wrapped key"))?;
                        Ok(Wrapped { wrapped: b64(from.rewrap(&to, &k.org, &old)?), org: k.org })
                    })
                    .collect::<Result<Vec<_>>>()?;
                Answer::Keys { keys }
            }
            Request::Discard { id } => {
                self.folder.discard(&id)?;
                Answer::Id { id }
            }
            Request::KeepOnly { id } => Answer::Removed { removed: self.folder.keep_only(&id)? },
        })
    }
}

pub(crate) fn euid() -> u32 {
    unsafe extern "C" {
        fn geteuid() -> u32;
    }
    unsafe { geteuid() }
}

/// No core dump and no other process of this user may read the memory with the keys.
#[cfg(target_os = "linux")]
fn hide_memory() -> Result<()> {
    unsafe extern "C" {
        fn prctl(option: i32, ...) -> i32;
    }
    const PR_SET_DUMPABLE: i32 = 4;
    ensure!(unsafe { prctl(PR_SET_DUMPABLE, 0u64, 0u64, 0u64, 0u64) } == 0, "prctl: {}", std::io::Error::last_os_error());
    Ok(())
}
#[cfg(not(target_os = "linux"))]
fn hide_memory() -> Result<()> {
    Ok(())
}

pub async fn run(args: &[String]) -> Result<()> {
    let [folder, socket, uid] = args else { anyhow::bail!("usage: optermix-hub vault <folder> <socket> <uid of the Hub>") };
    let hub: u32 = uid.parse().context("the uid of the Hub")?;
    ensure!(euid() != 0, "refusing to run as root: the vault needs a user of its own");
    ensure!(euid() != hub, "the vault runs as the Hub's user ({hub}): every terminal of the Hub could read its key; give it a user of its own");
    hide_memory()?;
    let vault = Folder::new(Path::new(folder))?;
    let listener = listen(Path::new(socket))?;
    tracing::info!("vault {}: {} key(s), answers uid {hub} on {socket}", env!("CARGO_PKG_VERSION"), vault.ids()?.len());
    let mut term = tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())?;
    tokio::select! {
        _ = serve(listener, vault, hub) => {}
        _ = term.recv() => {}
        _ = tokio::signal::ctrl_c() => {}
    }
    let _ = std::fs::remove_file(socket);
    Ok(())
}

/// Anyone may connect as far as the file goes; `serve` asks the kernel who it is.
fn listen(path: &Path) -> Result<UnixListener> {
    use std::os::unix::fs::{FileTypeExt, PermissionsExt};
    if let Ok(m) = std::fs::symlink_metadata(path) {
        ensure!(m.file_type().is_socket(), "{} is not a socket", path.display());
        std::fs::remove_file(path)?;
    }
    let l = UnixListener::bind(path).with_context(|| format!("listen on {}", path.display()))?;
    std::fs::set_permissions(path, std::fs::Permissions::from_mode(0o666))?;
    Ok(l)
}

async fn serve(listener: UnixListener, folder: Folder, hub: u32) {
    let vault = Arc::new(Vault { folder, turn: Mutex::new(()) });
    let slots = Arc::new(tokio::sync::Semaphore::new(MAX_CONNECTIONS));
    loop {
        let (io, _) = match listener.accept().await {
            Ok(x) => x,
            Err(e) => {
                tracing::warn!("accept: {e}");
                tokio::time::sleep(Duration::from_millis(200)).await;
                continue;
            }
        };
        match io.peer_cred() {
            Ok(c) if c.uid() == hub => {}
            other => {
                tracing::warn!("refused a connection of uid {:?}", other.ok().map(|c| c.uid()));
                continue;
            }
        }
        let Ok(slot) = slots.clone().try_acquire_owned() else { continue };
        let vault = vault.clone();
        tokio::spawn(async move {
            let _slot = slot;
            let _ = talk(io, vault).await;
        });
    }
}

async fn talk(io: UnixStream, vault: Arc<Vault>) -> Result<()> {
    let (r, mut w) = io.into_split();
    let mut r = BufReader::new(r);
    loop {
        // Room for the longest line from the start: growing would leave copies of a passphrase behind.
        let mut line = Zeroizing::new(Vec::with_capacity(16 * 1024));
        let n = tokio::time::timeout(IDLE, (&mut r).take(MAX_LINE).read_until(b'\n', &mut line)).await??;
        if n == 0 || line.last() != Some(&b'\n') {
            return Ok(());
        }
        let v = vault.clone();
        // What was wrong with the JSON is not said: serde would quote the value, which can be the passphrase.
        let answer = match serde_json::from_slice::<Request>(&line) {
            Ok(q) => tokio::task::spawn_blocking(move || v.answer(q)).await?.unwrap_or_else(|e| Answer::Error { error: e.to_string() }),
            Err(_) => Answer::Error { error: "not a request of this vault".into() },
        };
        let mut out = serde_json::to_vec(&answer)?;
        out.push(b'\n');
        w.write_all(&out).await?;
    }
}

/// The answer of the vault: what was asked for, or its reason in words for a person.
pub enum Said {
    Yes(serde_json::Value),
    No(String),
}

/// [`say`], with a refusal as an error.
pub async fn ask(socket: &Path, request: &serde_json::Value) -> Result<serde_json::Value> {
    match say(socket, request).await? {
        Said::Yes(v) => Ok(v),
        Said::No(why) => Err(anyhow!(why)),
    }
}

/// One request to the vault at `socket`. An error: it does not answer.
pub async fn say(socket: &Path, request: &serde_json::Value) -> Result<Said> {
    let talk = async {
        let mut io = UnixStream::connect(socket).await.context("the vault does not answer")?;
        let mut line = Zeroizing::new(serde_json::to_vec(request)?);
        line.push(b'\n');
        io.write_all(&line).await?;
        let mut out = Vec::new();
        BufReader::new(io).take(MAX_LINE * 2).read_until(b'\n', &mut out).await?;
        ensure!(!out.is_empty(), "the vault refused the connection");
        Ok::<serde_json::Value, anyhow::Error>(serde_json::from_slice(&out)?)
    };
    let v = tokio::time::timeout(Duration::from_secs(60), talk).await.context("the vault does not answer")??;
    Ok(match v.get("error").and_then(|e| e.as_str()) {
        Some(e) => Said::No(e.to_owned()),
        None => Said::Yes(v),
    })
}

#[cfg(test)]
mod tests {
    use super::keys::tests::Dir;
    use super::*;
    use serde_json::json;

    const PASS: &str = "copper lantern orbit velvet";

    fn start(d: &Dir, name: &str, hub: u32) -> std::path::PathBuf {
        let sock = d.0.join(name);
        tokio::spawn(serve(listen(&sock).unwrap(), Folder::new(&d.0).unwrap(), hub));
        sock
    }

    /// SSH-VAULT section 13 item 3, for the keys of this slice: stored data opens again with the kit and not without it.
    #[tokio::test]
    async fn from_the_first_kit_to_a_restore_on_an_empty_host() {
        let d = Dir::new();
        let s = start(&d, "s", euid());
        let made = ask(&s, &json!({"op": "create", "passphrase": PASS, "now_ms": 1})).await.unwrap();
        let (id, kit) = (made["id"].as_str().unwrap().to_owned(), made["kit"].as_str().unwrap().to_owned());
        let e = ask(&s, &json!({"op": "new_org_key", "id": id, "org": "org_1"})).await.unwrap_err();
        assert!(e.to_string().contains("not checked"), "{e}");
        assert!(ask(&s, &json!({"op": "check", "kit": kit, "passphrase": "another passphrase, long"})).await.is_err());
        ask(&s, &json!({"op": "check", "kit": kit, "passphrase": PASS})).await.unwrap();
        let stored = ask(&s, &json!({"op": "new_org_key", "id": id, "org": "org_1"})).await.unwrap()["wrapped"].clone();

        // Another host: the database came back, the vault folder did not.
        let empty = Dir::new();
        let s2 = start(&empty, "s", euid());
        let use_it = json!({"op": "rewrap", "from": id, "to": id, "keys": [{"org": "org_1", "wrapped": stored}]});
        assert!(ask(&s2, &use_it).await.unwrap_err().to_string().contains("not here"));
        let other = ask(&s2, &json!({"op": "create", "passphrase": PASS, "now_ms": 1})).await.unwrap();
        let e = ask(&s2, &json!({"op": "restore", "id": id, "kit": other["kit"], "passphrase": PASS})).await.unwrap_err();
        assert!(e.to_string().contains("needs another one"), "{e}");
        ask(&s2, &json!({"op": "restore", "id": id, "kit": kit, "passphrase": PASS})).await.unwrap();
        ask(&s2, &use_it).await.unwrap();
    }

    #[tokio::test]
    async fn a_new_vault_key_takes_over_and_the_old_one_goes_last() {
        let d = Dir::new();
        let s = start(&d, "s", euid());
        let mut ids = vec![];
        for _ in 0..2 {
            let m = ask(&s, &json!({"op": "create", "passphrase": PASS, "now_ms": 1})).await.unwrap();
            if ids.is_empty() {
                ask(&s, &json!({"op": "check", "kit": m["kit"], "passphrase": PASS})).await.unwrap();
            }
            ids.push((m["id"].as_str().unwrap().to_owned(), m["kit"].clone()));
        }
        let (old, new) = (&ids[0], &ids[1]);
        let w = ask(&s, &json!({"op": "new_org_key", "id": old.0, "org": "org_1"})).await.unwrap()["wrapped"].clone();
        let re = json!({"op": "rewrap", "from": old.0, "to": new.0, "keys": [{"org": "org_1", "wrapped": w}]});
        assert!(ask(&s, &re).await.is_err(), "the new kit was not checked");
        assert!(ask(&s, &json!({"op": "keep_only", "id": new.0})).await.is_err());
        ask(&s, &json!({"op": "check", "kit": new.1, "passphrase": PASS})).await.unwrap();
        let moved = ask(&s, &re).await.unwrap()["keys"][0]["wrapped"].clone();
        assert_eq!(ask(&s, &json!({"op": "keep_only", "id": new.0})).await.unwrap()["removed"], 1);
        ask(&s, &json!({"op": "rewrap", "from": new.0, "to": new.0, "keys": [{"org": "org_1", "wrapped": moved}]})).await.unwrap();
        // The old kit is not the kit of this vault any more.
        assert!(ask(&s, &json!({"op": "check", "kit": old.1, "passphrase": PASS})).await.unwrap_err().to_string().contains("another vault key"));
    }

    #[tokio::test]
    async fn only_the_hub_is_answered_and_nothing_secret_comes_back() {
        let d = Dir::new();
        let s = start(&d, "other", euid().wrapping_add(1));
        assert!(ask(&s, &json!({"op": "status"})).await.is_err(), "another uid");
        let s = start(&d, "hub", euid());
        let e = ask(&s, &json!({"op": "create", "passphrase": {"typo": PASS}, "now_ms": 1})).await.unwrap_err();
        assert!(!e.to_string().contains("copper"), "{e}");
        assert!(ask(&s, &json!({"op": "export"})).await.is_err());
        let made = ask(&s, &json!({"op": "create", "passphrase": PASS, "now_ms": 1})).await.unwrap();
        ask(&s, &json!({"op": "check", "kit": made["kit"], "passphrase": PASS})).await.unwrap();
        let secret = Folder::new(&d.0).unwrap().load(made["id"].as_str().unwrap()).unwrap();
        let answers = [made.to_string(), ask(&s, &json!({"op": "status"})).await.unwrap().to_string(), ask(&s, &json!({"op": "new_org_key", "id": made["id"], "org": "org_1"})).await.unwrap().to_string()].concat();
        for form in [hex::encode(secret.secret()), URL_SAFE_NO_PAD.encode(secret.secret()), PASS.to_owned()] {
            assert!(!answers.contains(&form));
        }
    }
}
