//! Gateway configuration, from environment variables only (no config file to leak or misparse).
//! Every value is validated at start; a bad value stops the gateway instead of running loosely.

use anyhow::{Context, Result, bail};
use std::net::SocketAddr;
use std::path::PathBuf;

/// A folder the browser may browse and change, on this machine (`machine: None`) or on a machine
/// the core has added. Everything outside the configured roots is refused, on the machine that
/// owns the files (the check runs there, not only in the gateway).
#[derive(Clone, Debug, PartialEq)]
pub struct Root {
    pub machine: Option<String>,
    pub path: String,
}

#[derive(Clone, Debug)]
pub struct Config {
    /// Where the gateway listens. Default loopback: a reverse proxy or tunnel adds HTTPS.
    pub bind: SocketAddr,
    /// SQLite database and the first-run setup token.
    pub data_dir: PathBuf,
    /// The built web app (served from the same origin), if any.
    pub web_dir: Option<PathBuf>,
    /// herdr-core's `hc` executable.
    pub hc: PathBuf,
    /// The core session the gateway uses (`HC_SESSION`): routing and isolation, not authentication.
    pub core_session: String,
    /// Origins allowed to call mutating APIs and open WebSockets (exact match).
    pub origins: Vec<String>,
    pub roots: Vec<Root>,
    /// S14 narrowing (2026-11-28) `REA_GW_GIT_WRITE`: the Hub-owned machines whose git writes
    /// (stage, unstage, commit) the Hub runs: `@hub` for the Hub core's own machine, an alias for a
    /// Hub-SSH machine (`None` is the Hub core's own). Default empty: Git is read-only on every
    /// Hub-owned machine.
    pub git_write: Vec<Option<String>>,
    /// `Secure` cookies with the `__Host-` prefix. Only turn off for plain-HTTP localhost tests.
    pub cookie_secure: bool,
    /// Absolute session lifetime and idle timeout, seconds.
    pub session_max: u64,
    pub session_idle: u64,
    /// Concurrent terminal WebSockets, all sessions together.
    pub max_terminals: usize,
    /// M08 `REA_HUB_CONNECTORS=1`: the connector and public pairing routes may exist (the owner
    /// toggle must also be on). Default off: those routes answer 404.
    pub hub_connectors: bool,
    /// M10 `REA_HUB_MOBILE=1`: phones and tablets may pair and sign requests (the owner toggle
    /// must also be on). Default off: the mobile routes answer 404.
    pub hub_mobile: bool,
    /// M08 `REA_HUB_NAME`: the Hub's display name; when set it is the name (settings cannot
    /// change it). Unset: the name stored in the database (first run: the host name).
    pub hub_name: Option<String>,
    /// M08 `REA_GW_TRUSTED_PROXIES`: TCP peers allowed to set `CF-Connecting-IP` /
    /// `X-Forwarded-For`. Empty trusts no one (the peer address is the client).
    pub trusted_proxies: Vec<crate::proxy::Cidr>,
    /// M08 `REA_GW_CLIENT_IP_HEADER`: the header a trusted proxy controls, `x-forwarded-for`
    /// (default) or `cf-connecting-ip` (Cloudflare Tunnel in front). See proxy.rs.
    pub client_ip_header: crate::proxy::ClientIpHeader,
    /// M13 (AR-7) `OPTERMIX_HUB_PROXY_SOCKET`, `OPTERMIX_HUB_PROXY_UID` (default 0): a Unix socket for the reverse proxy, and the
    /// only user let in there. Excludes `trusted_proxies`.
    pub proxy_socket: Option<(PathBuf, u32)>,
    /// M13 `OPTERMIX_HUB_DATABASE_URL_FILE`: a file with the PostgreSQL address (role `optermix_app`). Unset: SQLite in the data
    /// folder. A file, not the address itself: terminals on the Hub inherit its environment.
    pub database_url_file: Option<PathBuf>,
    /// M15 `OPTERMIX_HUB_VAULT_SOCKET`: where the vault process answers. Unset: this Hub has no SSH vault.
    pub vault_socket: Option<PathBuf>,
}

/// HERDR REA M12-S5 (#100, BRAND-MIGRATION-PLAN G4 step 1): every Hub setting also has an
/// OpTermix name, `OPTERMIX_HUB_<X>` for `REA_GW_<X>` and `REA_HUB_<X>`. The new name is read first;
/// the old one keeps working (every existing `.env` and the CasaOS tile use it). Both set to
/// different values: the Hub refuses to start and names both (`check_names`).
pub const SETTINGS: [&str; 20] = [
    "REA_GW_BIND", "REA_GW_ORIGINS", "REA_GW_CORE_SESSION", "REA_GW_DATA", "REA_GW_WEB", "REA_GW_HC",
    "REA_GW_ROOTS", "REA_GW_GIT_WRITE", "REA_GW_COOKIE_SECURE", "REA_GW_SESSION_HOURS", "REA_GW_IDLE_MINUTES",
    "REA_GW_MAX_TERMINALS", "REA_GW_TRUSTED_PROXIES", "REA_GW_CLIENT_IP_HEADER", "REA_GW_LOG", "REA_GW_ALLOW_ROOT",
    "REA_GW_LOG_SETUP_TOKEN", "REA_HUB_CONNECTORS", "REA_HUB_MOBILE", "REA_HUB_NAME",
];

/// `OPTERMIX_HUB_<X>` for `REA_GW_<X>` / `REA_HUB_<X>`.
pub fn optermix_name(old: &str) -> String {
    let x = old.strip_prefix("REA_GW_").or_else(|| old.strip_prefix("REA_HUB_")).unwrap_or(old);
    format!("OPTERMIX_HUB_{x}")
}

/// A setting's name for messages: the new name, then the old one.
pub fn label(old: &str) -> String {
    format!("{} (or the old {old})", optermix_name(old))
}

fn raw(key: &str) -> Option<String> {
    std::env::var(key).ok().map(|v| v.trim().to_owned()).filter(|v| !v.is_empty())
}

/// Which name a setting was read from, if it is set: the new name wins.
pub fn source(old: &str) -> Option<String> {
    source_with(&raw, old)
}

fn source_with(get: &dyn Fn(&str) -> Option<String>, old: &str) -> Option<String> {
    let new = optermix_name(old);
    if get(&new).is_some() {
        Some(new)
    } else {
        get(old).map(|_| old.to_owned())
    }
}

/// A Hub setting's value: `OPTERMIX_HUB_<X>` first, then the old `REA_*` name.
pub fn setting(old: &str) -> Option<String> {
    setting_with(&raw, old)
}

fn setting_with(get: &dyn Fn(&str) -> Option<String>, old: &str) -> Option<String> {
    get(&optermix_name(old)).or_else(|| get(old))
}

/// Refuses a start where both names of a setting are set to different values; Ok lists the names
/// in use, for one log line.
pub fn check_names() -> Result<Vec<String>> {
    check_names_with(&raw)
}

fn check_names_with(get: &dyn Fn(&str) -> Option<String>) -> Result<Vec<String>> {
    let mut used = Vec::new();
    for old in SETTINGS {
        let new = optermix_name(old);
        match (get(&new), get(old)) {
            (Some(a), Some(b)) if a != b => bail!("{new} and {old} are both set, to different values: keep one (OPTERMIX_HUB_* is the new name)"),
            (Some(_), _) => used.push(new),
            (None, Some(_)) => used.push(old.to_owned()),
            (None, None) => {}
        }
    }
    Ok(used)
}

fn env(key: &str) -> Option<String> {
    setting(key)
}

pub fn parse_roots(spec: &str) -> Result<Vec<Root>> {
    let mut roots = Vec::new();
    for item in spec.split(',').map(str::trim).filter(|s| !s.is_empty()) {
        // `machine:/path` for another machine, `/path` for this one.
        let (machine, path) = match item.split_once(":/") {
            Some((m, rest)) if !m.is_empty() => (Some(m.to_owned()), format!("/{rest}")),
            _ => (None, item.to_owned()),
        };
        if !path.starts_with('/') || path.split('/').any(|s| s == ".." || s == ".") {
            bail!("workspace root must be an absolute path without . or ..: {item}");
        }
        if let Some(m) = &machine
            && !valid_name(m)
        {
            bail!("bad machine name in workspace root: {item}");
        }
        let path = if path.len() > 1 { path.trim_end_matches('/').to_owned() } else { path };
        roots.push(Root { machine, path });
    }
    Ok(roots)
}

/// The name `REA_GW_GIT_WRITE` uses for the Hub core's own machine (an alias never starts with '@').
pub const HUB_MACHINE: &str = "@hub";

/// `REA_GW_GIT_WRITE`: a comma-separated list of `@hub` and Hub-SSH aliases (S14 narrowing).
pub fn parse_git_write(spec: &str) -> Result<Vec<Option<String>>> {
    let key = label("REA_GW_GIT_WRITE");
    let mut out = Vec::new();
    for item in spec.split(',').map(str::trim).filter(|s| !s.is_empty()) {
        let m = if item == HUB_MACHINE {
            None
        } else if valid_name(item) {
            Some(item.to_owned())
        } else {
            bail!("{key} lists @hub and Hub-SSH aliases, not {item:?}");
        };
        if !out.contains(&m) {
            out.push(m);
        }
    }
    Ok(out)
}

impl Config {
    /// Whether the Hub runs git writes on the Hub-owned machine `machine` (None: the Hub core's
    /// own), S14 narrowing: only when `REA_GW_GIT_WRITE` names it.
    pub fn git_write_allowed(&self, machine: Option<&str>) -> bool {
        self.git_write.iter().any(|m| m.as_deref() == machine)
    }

    /// How to turn git writes on for `machine`, for a refusal's message.
    pub fn git_write_off_message(machine: Option<&str>) -> String {
        let name = machine.unwrap_or(HUB_MACHINE);
        format!("Commits are off on this machine: Git is read-only on machines the Hub reaches itself until the Hub's {} names it (add {name} and restart the Hub)", label("REA_GW_GIT_WRITE"))
    }
}

/// `REA_HUB_CONNECTORS`: `1`/`true` on, `0`/`false`/unset off; anything else stops the Hub.
pub fn parse_flag(key: &str, v: Option<&str>) -> Result<bool> {
    match v {
        None | Some("0") | Some("false") => Ok(false),
        Some("1") | Some("true") => Ok(true),
        Some(other) => bail!("{} must be 0 or 1, not {other:?}", label(key)),
    }
}

/// `REA_HUB_NAME`: 1-64 characters, no control or bidi characters.
pub fn parse_hub_name(v: &str) -> Result<String> {
    let n = v.trim();
    if n.is_empty() || n.chars().count() > optermix_protocol::limits::DEVICE_NAME_MAX_CHARS || optermix_protocol::sanitize::has_controls(n) {
        bail!("{} must be 1-64 printable characters", label("REA_HUB_NAME"));
    }
    Ok(n.to_owned())
}

/// Machine names as herdr-core prints them; never options or paths.
pub fn valid_name(s: &str) -> bool {
    !s.is_empty() && s.len() <= 64 && !s.starts_with('-') && s.chars().all(|c| c.is_ascii_alphanumeric() || "-_.".contains(c))
}

/// The proxy socket and its user from the two settings; `proxies`: `OPTERMIX_HUB_TRUSTED_PROXIES` is set too.
fn parse_proxy_socket(path: Option<&str>, uid: Option<&str>, proxies: bool) -> Result<Option<(PathBuf, u32)>> {
    let Some(path) = path else {
        if uid.is_some() {
            bail!("OPTERMIX_HUB_PROXY_UID needs OPTERMIX_HUB_PROXY_SOCKET");
        }
        return Ok(None);
    };
    if proxies {
        bail!("OPTERMIX_HUB_PROXY_SOCKET replaces {}: leave that one empty", label("REA_GW_TRUSTED_PROXIES"));
    }
    if !path.starts_with('/') {
        bail!("OPTERMIX_HUB_PROXY_SOCKET is a full path, not {path:?}");
    }
    let uid = uid.unwrap_or("0").parse().ok().context("OPTERMIX_HUB_PROXY_UID is the number of the proxy's user")?;
    if uid == 65534 {
        bail!("OPTERMIX_HUB_PROXY_UID cannot be 65534: the kernel gives that number to every user it cannot name");
    }
    Ok(Some((PathBuf::from(path), uid)))
}

impl Config {
    pub fn from_env() -> Result<Config> {
        let bind: SocketAddr = env("REA_GW_BIND").unwrap_or_else(|| "127.0.0.1:8787".into()).parse().with_context(|| label("REA_GW_BIND"))?;
        let port = bind.port();
        let origins = match env("REA_GW_ORIGINS") {
            Some(o) => o.split(',').map(|s| s.trim().trim_end_matches('/').to_owned()).filter(|s| !s.is_empty()).collect(),
            None => vec![format!("http://127.0.0.1:{port}"), format!("http://localhost:{port}")],
        };
        for o in &origins {
            if !(o.starts_with("https://") || o.starts_with("http://")) || o.contains('*') {
                bail!("{} entries are exact origins like https://rea.example.lan (no wildcards): {o}", label("REA_GW_ORIGINS"));
            }
        }
        let core_session = env("REA_GW_CORE_SESSION").unwrap_or_else(|| "herdr-rea-web".into());
        if !valid_name(&core_session) {
            bail!("{} must be a plain name", label("REA_GW_CORE_SESSION"));
        }
        let num = |k: &str, d: u64| -> Result<u64> { env(k).map(|v| v.parse().with_context(|| label(k))).transpose().map(|v| v.unwrap_or(d)) };
        Ok(Config {
            bind,
            data_dir: env("REA_GW_DATA").map(PathBuf::from).unwrap_or_else(|| PathBuf::from("data")),
            web_dir: env("REA_GW_WEB").map(PathBuf::from),
            hc: env("REA_GW_HC").map(PathBuf::from).unwrap_or_else(|| PathBuf::from("hc")),
            core_session,
            origins,
            roots: parse_roots(&env("REA_GW_ROOTS").unwrap_or_default())?,
            git_write: parse_git_write(&env("REA_GW_GIT_WRITE").unwrap_or_default())?,
            cookie_secure: env("REA_GW_COOKIE_SECURE").map(|v| v != "0" && v != "false").unwrap_or(true),
            session_max: num("REA_GW_SESSION_HOURS", 12)? * 3600,
            session_idle: num("REA_GW_IDLE_MINUTES", 120)? * 60,
            max_terminals: num("REA_GW_MAX_TERMINALS", 32)? as usize,
            hub_connectors: parse_flag("REA_HUB_CONNECTORS", env("REA_HUB_CONNECTORS").as_deref())?,
            hub_mobile: parse_flag("REA_HUB_MOBILE", env("REA_HUB_MOBILE").as_deref())?,
            hub_name: env("REA_HUB_NAME").map(|n| parse_hub_name(&n)).transpose()?,
            trusted_proxies: crate::proxy::parse_list(&env("REA_GW_TRUSTED_PROXIES").unwrap_or_default()).with_context(|| label("REA_GW_TRUSTED_PROXIES"))?,
            client_ip_header: crate::proxy::parse_header(env("REA_GW_CLIENT_IP_HEADER").as_deref())?,
            proxy_socket: parse_proxy_socket(raw("OPTERMIX_HUB_PROXY_SOCKET").as_deref(), raw("OPTERMIX_HUB_PROXY_UID").as_deref(), env("REA_GW_TRUSTED_PROXIES").is_some())?,
            database_url_file: raw("OPTERMIX_HUB_DATABASE_URL_FILE").map(PathBuf::from),
            vault_socket: raw("OPTERMIX_HUB_VAULT_SOCKET").map(PathBuf::from),
        })
    }

    pub fn cookie_name(&self) -> &'static str {
        if self.cookie_secure { "__Host-rea_session" } else { "rea_session" }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// M12-S5 (#100), BRAND-MIGRATION-PLAN G4 proofs: only old, only new, both equal, both different.
    #[test]
    fn optermix_names_come_first_old_names_still_work_and_a_conflict_refuses() {
        let env = |pairs: &'static [(&'static str, &'static str)]| move |k: &str| pairs.iter().find(|(n, _)| *n == k).map(|(_, v)| v.to_string());
        assert_eq!(optermix_name("REA_GW_BIND"), "OPTERMIX_HUB_BIND");
        assert_eq!(optermix_name("REA_HUB_NAME"), "OPTERMIX_HUB_NAME");
        let mut news: Vec<String> = SETTINGS.iter().map(|o| optermix_name(o)).collect();
        news.sort();
        news.dedup();
        assert_eq!(news.len(), SETTINGS.len(), "every setting has its own new name");

        let only_old = env(&[("REA_HUB_NAME", "Home")]);
        assert_eq!(setting_with(&only_old, "REA_HUB_NAME").as_deref(), Some("Home"));
        assert_eq!(source_with(&only_old, "REA_HUB_NAME").as_deref(), Some("REA_HUB_NAME"));
        assert_eq!(check_names_with(&only_old).unwrap(), ["REA_HUB_NAME"]);

        let only_new = env(&[("OPTERMIX_HUB_NAME", "Home")]);
        assert_eq!(setting_with(&only_new, "REA_HUB_NAME").as_deref(), Some("Home"));
        assert_eq!(source_with(&only_new, "REA_HUB_NAME").as_deref(), Some("OPTERMIX_HUB_NAME"));

        let both_equal = env(&[("OPTERMIX_HUB_BIND", "0.0.0.0:8787"), ("REA_GW_BIND", "0.0.0.0:8787")]);
        assert_eq!(check_names_with(&both_equal).unwrap(), ["OPTERMIX_HUB_BIND"]);
        assert_eq!(setting_with(&both_equal, "REA_GW_BIND").as_deref(), Some("0.0.0.0:8787"));

        let both_different = env(&[("OPTERMIX_HUB_BIND", "0.0.0.0:8787"), ("REA_GW_BIND", "127.0.0.1:8787")]);
        let err = check_names_with(&both_different).unwrap_err().to_string();
        assert!(err.contains("OPTERMIX_HUB_BIND") && err.contains("REA_GW_BIND"), "{err}");

        let none = env(&[]);
        assert!(check_names_with(&none).unwrap().is_empty());
        assert_eq!(setting_with(&none, "REA_GW_BIND"), None);
        assert!(label("REA_GW_GIT_WRITE").contains("REA_GW_GIT_WRITE"), "old names stay in messages");
    }

    /// S14 narrowing: Git is read-only on Hub-owned machines unless `REA_GW_GIT_WRITE` names them.
    #[test]
    fn git_writes_on_hub_machines_are_off_unless_named() {
        assert!(parse_git_write("").unwrap().is_empty());
        let v = parse_git_write(" @hub , box-1,box-1").unwrap();
        assert_eq!(v, vec![None, Some("box-1".to_owned())]);
        for bad in ["-x", "a b", "@other", "/srv", "box:1"] {
            assert!(parse_git_write(bad).is_err(), "{bad}");
        }
        assert!(Config::git_write_off_message(Some("box-1")).contains("add box-1"));
        assert!(Config::git_write_off_message(None).contains("add @hub"));
    }

    #[test]
    fn roots_are_absolute_and_name_their_machine() {
        let r = parse_roots("/srv/work/, box-1:/home/rea/work").unwrap();
        assert_eq!(r, vec![Root { machine: None, path: "/srv/work".into() }, Root { machine: Some("box-1".into()), path: "/home/rea/work".into() }]);
        for bad in ["relative/path", "/srv/../etc", "-o:/x", "box:relative"] {
            assert!(parse_roots(bad).is_err(), "{bad}");
        }
    }

    #[test]
    fn hub_settings_from_the_environment_are_strict() {
        assert!(!parse_flag("K", None).unwrap(), "connectors are off by default");
        assert!(!parse_flag("K", Some("0")).unwrap() && parse_flag("K", Some("1")).unwrap() && parse_flag("K", Some("true")).unwrap());
        assert!(parse_flag("K", Some("yes")).is_err() && parse_flag("K", Some("2")).is_err());
        assert_eq!(parse_hub_name("  Home Hub ").unwrap(), "Home Hub");
        assert!(parse_hub_name("").is_err() && parse_hub_name(&"x".repeat(65)).is_err() && parse_hub_name("a\u{202e}b").is_err() && parse_hub_name("a\nb").is_err());
    }

    #[test]
    fn machine_names_are_never_options_or_paths() {
        assert!(valid_name("rea-m07-a"));
        for bad in ["", "-x", "a/b", "a b", "a;b", "../x"] {
            assert!(!valid_name(bad), "{bad}");
        }
    }

    #[test]
    fn the_proxy_socket_stands_alone() {
        let p = |path, uid, proxies| parse_proxy_socket(path, uid, proxies);
        assert_eq!(p(None, None, true).unwrap(), None);
        assert_eq!(p(Some("/run/proxy/hub.sock"), None, false).unwrap(), Some((PathBuf::from("/run/proxy/hub.sock"), 0)));
        assert_eq!(p(Some("/run/proxy/hub.sock"), Some("65532"), false).unwrap().unwrap().1, 65532);
        for bad in [p(Some("/run/proxy/hub.sock"), None, true), p(Some("hub.sock"), None, false), p(None, Some("0"), false)] {
            assert!(bad.is_err());
        }
        for uid in ["root", "-1", "65534", "0x0"] {
            assert!(p(Some("/run/proxy/hub.sock"), Some(uid), false).is_err(), "{uid}");
        }
    }
}
