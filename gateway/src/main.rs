//! OpTermix Hub (formerly the Herdr REA web gateway of M07 and Hub of M08): authenticated browser
//! access to herdr-core, plus the Hub identity, pairing and devices (`/api/v2`, S4), and the sync
//! bus, the Hub-core watcher, the machine registry, leases and `rea-terminal.v2` (S5), and the
//! `rea-connector.v1` endpoint for desktop connectors with its terminal relay (S7).
//!
//! Browser → (HTTPS proxy) → this gateway → `hc connect` (private pipe) → herdr-core.
//! The core's socket is never exposed; every operation is an explicit, validated API call.

mod agents;
mod api;
mod api_v2;
mod attach_v2;
mod auth;
mod authz;
mod bus;
mod config;
mod core;
mod corewatch;
mod db;
mod devices;
mod endpoint;
mod factor;
mod files_v2;
mod grants;
mod groups;
mod hostkey;
mod hubkey;
mod import;
mod leases;
mod link;
mod machines;
mod mobile;
mod pairing;
mod pg_schema;
mod prefs;
mod proxy;
mod registry;
mod relay;
mod store;
mod sync_ws;
mod to_postgres;
mod to_sqlite;
#[cfg(unix)]
mod vault;
#[cfg(not(unix))]
#[path = "vault/none.rs"]
mod vault;
mod vault_api;
mod workspace;
mod workspace_ops;
mod ws;

use anyhow::{Context, Result};
use axum::Router;
use axum::extract::{DefaultBodyLimit, Request};
use axum::http::{HeaderName, HeaderValue, StatusCode, header};
use axum::middleware::{self, Next};
use axum::response::{IntoResponse, Response};
use std::sync::Arc;
use tower_http::limit::RequestBodyLimitLayer;
use tower_http::services::{ServeDir, ServeFile};
use tower_http::set_header::SetResponseHeaderLayer;

pub struct State {
    pub cfg: config::Config,
    pub auth: auth::Auth,
    pub core: Arc<core::CoreHandle>,
    pub terminals: ws::Terminals,
    // M08 (S4)
    pub db: Arc<db::Db>,
    pub hub: hubkey::Hub,
    pub devices: devices::Devices,
    pub pairing: pairing::Pairing,
    /// Pairing, device and Hub changes for the sync bus and the connector links (later slices).
    pub notices: tokio::sync::broadcast::Sender<devices::Notice>,
    // M08 (S5)
    /// The rea-sync.v1 event ring.
    pub bus: Arc<bus::Bus>,
    /// What the Hub knows of its own cores (core watcher).
    pub watch: Arc<corewatch::Watch>,
    /// rea.control arbitration for Hub-owned cores (v1 and v2 terminal streams).
    pub leases: Arc<leases::LeaseBook>,
    /// Set when the Hub stops: open sockets say so (`lost` hub_restart, close 1001).
    pub shutdown: tokio::sync::watch::Sender<bool>,
    // M08 (S7)
    /// The authenticated rea-connector.v1 links, by device.
    pub links: link::Links,
    // M10 (ADR-21)
    /// Phones and tablets: their devices and signed requests.
    pub mobile: mobile::Mobile,
}

impl State {
    /// The S5 parts of the state around a core handle and the database.
    fn s5(core: &Arc<core::CoreHandle>, db: &Arc<db::Db>) -> (Arc<bus::Bus>, Arc<corewatch::Watch>, Arc<leases::LeaseBook>, tokio::sync::watch::Sender<bool>) {
        let bus = Arc::new(bus::Bus::new());
        let watch = Arc::new(corewatch::Watch::default());
        let leases = Arc::new(leases::LeaseBook::new(core.clone(), bus.clone(), watch.clone(), db.clone()));
        (bus, watch, leases, tokio::sync::watch::channel(false).0)
    }
}
pub type AppState = Arc<State>;

#[cfg(test)]
impl State {
    /// A Hub state over a fresh data folder, for router tests (no core is contacted). Origin
    /// `http://127.0.0.1:8787`, plain cookies (`rea_session`); `connectors` sets both the
    /// environment flag and the owner toggle. Slices that add `State` fields extend this.
    pub fn for_tests(data_dir: &std::path::Path, connectors: bool) -> AppState {
        State::for_tests_with(data_dir, connectors, |_| {})
    }

    /// [`State::for_tests`] with the configuration changed by `f` first (roots, `REA_GW_GIT_WRITE`).
    pub fn for_tests_with(data_dir: &std::path::Path, connectors: bool, f: impl FnOnce(&mut config::Config)) -> AppState {
        let mut cfg = config::Config {
            bind: "127.0.0.1:8787".parse().unwrap(),
            data_dir: data_dir.to_owned(),
            web_dir: None,
            // No unit test reaches a core: a route that tried would get 503 core_unavailable
            // instead of starting the `hc` on PATH (S13 review: the rebind tests rely on it).
            hc: "/nonexistent/optermix-unit-tests/hc".into(),
            core_session: "rea-m08-unit-hub".into(),
            origins: vec!["http://127.0.0.1:8787".into()],
            roots: vec![],
            git_write: vec![],
            cookie_secure: false,
            session_max: 3600,
            session_idle: 600,
            max_terminals: 4,
            hub_connectors: connectors,
            hub_mobile: false,
            hub_name: None,
            trusted_proxies: vec![],
            client_ip_header: proxy::ClientIpHeader::default(),
            proxy_socket: None,
            database_url_file: None,
            vault_socket: None,
        };
        f(&mut cfg);
        let opened = db::open(data_dir, None).unwrap();
        let auth = auth::Auth::new(opened.db.clone(), data_dir, cfg.session_max, cfg.session_idle).unwrap();
        let core = Arc::new(core::CoreHandle::new(cfg.hc.clone(), cfg.core_session.clone(), core::OPTIONS).unwrap());
        let (notices, _) = tokio::sync::broadcast::channel(64);
        let hub = hubkey::Hub::new(opened.hub.hub_id.clone(), opened.hub.name.clone(), connectors, opened.key);
        let devices = devices::Devices::new(opened.db.clone(), notices.clone());
        let pairing = pairing::Pairing::new(opened.db.clone(), notices.clone());
        let (bus, watch, leases, shutdown) = State::s5(&core, &opened.db);
        let mobile = mobile::Mobile::new(opened.db.clone(), notices.clone());
        // Tests turn phones and tablets on with `f` (`hub_mobile`) and the owner toggle.
        hub.set_mobile_enabled(cfg.hub_mobile);
        Arc::new(State { cfg, auth, core, terminals: ws::Terminals::new(4), db: opened.db, hub, devices, pairing, notices, bus, watch, leases, shutdown, links: link::Links::default(), mobile })
    }
}

/// Restrictive by default: scripts, connections and workers from this origin only. Inline styles
/// are allowed because Angular and xterm.js set element styles; no inline or remote script.
const CSP: &str = "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; \
font-src 'self'; connect-src 'self'; worker-src 'self'; manifest-src 'self'; object-src 'none'; base-uri 'self'; \
frame-ancestors 'none'; form-action 'self'";

async fn request_id(req: Request, next: Next) -> Response {
    let id = auth::random_token(9);
    let api = req.uri().path().starts_with("/api/");
    let mut res = next.run(req).await;
    let h = res.headers_mut();
    if let Ok(v) = HeaderValue::from_str(&id) {
        h.insert(HeaderName::from_static("x-request-id"), v);
    }
    if api {
        h.insert(header::CACHE_CONTROL, HeaderValue::from_static("no-store"));
    }
    res
}

async fn no_route() -> Response {
    (StatusCode::NOT_FOUND, axum::Json(serde_json::json!({"error": {"code": "not_found", "message": "No such route"}}))).into_response()
}

fn app(state: AppState) -> Router {
    let hsts = state.cfg.origins.iter().all(|o| o.starts_with("https://"));
    // Request bodies: 256 KiB on every API route (extractors honour DefaultBodyLimit), except the
    // workspace ops route (1.25 MiB) and the device routes (4 KiB), which set their own. The S5
    // POST routes read their bodies themselves after the session check (workspace_ops.rs
    // `read_body`); the outer limit sits 64 KiB above the largest route limit so those routes
    // answer an over-limit body with their own `413 too_large` (anything larger is cut here).
    let v1 = api::routes().route_layer(middleware::from_fn_with_state(state.clone(), authz::gate)).layer(DefaultBodyLimit::max(api::MAX_BODY));
    // M10 (ADR-21): signed requests of phones and tablets are verified here, for `/api/v2` only
    // and only for the routes on mobile.rs's list; every other request passes through untouched.
    // M14-S1: `gate` refuses every route that has no line in authz.rs; it runs inside the check of a phone's signature.
    let v2 = api_v2::routes().route_layer(middleware::from_fn_with_state(state.clone(), authz::gate)).layer(middleware::from_fn_with_state(state.clone(), mobile::guard));
    // An API path that does not exist (a removed route of `/api/v1` too) is a 404, never the page of the web app with a 200.
    let mut router = Router::new().nest("/api/v1", v1).nest("/api/v2", v2).route("/api/{*rest}", axum::routing::any(no_route)).with_state(state.clone());
    if let Some(web) = &state.cfg.web_dir {
        // The single-page app: unknown paths fall back to index.html (client-side routes).
        router = router.fallback_service(ServeDir::new(web).fallback(ServeFile::new(web.join("index.html"))));
    }
    let set = |name: HeaderName, value: &'static str| SetResponseHeaderLayer::overriding(name, HeaderValue::from_static(value));
    let mut router = router
        .layer(RequestBodyLimitLayer::new(optermix_protocol::limits::WORKSPACE_OPS_BODY_MAX + 64 * 1024))
        .layer(set(header::CONTENT_SECURITY_POLICY, CSP))
        .layer(set(header::X_CONTENT_TYPE_OPTIONS, "nosniff"))
        .layer(set(header::X_FRAME_OPTIONS, "DENY"))
        .layer(set(header::REFERRER_POLICY, "no-referrer"))
        .layer(set(HeaderName::from_static("permissions-policy"), "camera=(), microphone=(), geolocation=(), usb=(), payment=()"))
        .layer(set(HeaderName::from_static("cross-origin-opener-policy"), "same-origin"))
        .layer(set(HeaderName::from_static("cross-origin-resource-policy"), "same-origin"))
        .layer(middleware::from_fn(request_id));
    if hsts {
        router = router.layer(set(header::STRICT_TRANSPORT_SECURITY, "max-age=31536000"));
    }
    router
}

#[tokio::main]
async fn main() -> Result<()> {
    #[cfg(unix)]
    restore_default_signals();
    // HERDR REA M12-S5 (G4): OPTERMIX_HUB_* first, REA_* still read; both set and different: refuse.
    let names = config::check_names()?;
    tracing_subscriber::fmt()
        .with_env_filter(config::setting("REA_GW_LOG").and_then(|f| tracing_subscriber::EnvFilter::try_new(f).ok()).unwrap_or_else(|| "info".into()))
        .with_target(false)
        .init();
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.first().map(String::as_str) == Some("--version") {
        println!("optermix-hub {}", env!("CARGO_PKG_VERSION"));
        return Ok(());
    }
    // M15-S1 (#124): the SSH vault, a process and a user of its own; it reads none of the Hub's settings.
    #[cfg(unix)]
    match args.first().map(String::as_str) {
        Some("vault") => return vault::run(&args[1..]).await,
        Some("vault-check") => {
            let socket = args.get(1).context("usage: optermix-hub vault-check <socket>")?;
            println!("{}", vault::ask(std::path::Path::new(socket), &serde_json::json!({"op": "status"})).await?);
            return Ok(());
        }
        _ => {}
    }
    let cfg = config::Config::from_env()?;
    if !names.is_empty() {
        tracing::info!("settings read from: {}", names.join(", "));
    }
    match args.first().map(String::as_str) {
        // Container health check without curl: GET /api/v1/health on the configured port.
        Some("healthcheck") => return healthcheck(cfg.bind.port()),
        // A consistent online copy of the database (SQLite backup API), for backup.sh.
        Some("backup") => {
            let to = args.get(1).context("usage: optermix-hub backup <file>")?;
            anyhow::ensure!(cfg.database_url_file.is_none(), "this Hub uses PostgreSQL: the service backup saves it (docs/POSTGRES-BACKUP.md)");
            match db::backup(&cfg.data_dir, std::path::Path::new(to))? {
                Some(key) => println!("backed up to {to}, and the Hub identity key to {} (sensitive; a restore needs both)", key.display()),
                None => println!("backed up to {to} (no hub.key yet: this database gets its key when the Hub migrates it)"),
            }
            return Ok(());
        }
        // M13-S4 (#109): the import into PostgreSQL.
        Some("to-postgres") => {
            let (mut files, mut dry_run, mut sign_out_all) = (Vec::new(), false, false);
            for a in &args[1..] {
                match a.as_str() {
                    "--dry-run" => dry_run = true,
                    "--sign-out-all" => sign_out_all = true,
                    a if a.starts_with('-') => anyhow::bail!("unknown option {a}"),
                    a => files.push(std::path::PathBuf::from(a)),
                }
            }
            let [source, hub_key] = <[_; 2]>::try_from(files).map_err(|_| anyhow::anyhow!("usage: optermix-hub to-postgres <copy of gateway.db> <copy of hub.key> [--dry-run] [--sign-out-all]"))?;
            let url = std::env::var("OPTERMIX_HUB_MIGRATE_URL").context("set OPTERMIX_HUB_MIGRATE_URL to the address of the empty database, as optermix_migrator")?;
            let report = to_postgres::run(&to_postgres::Options { source, hub_key, dry_run, sign_out_all }, &cfg.data_dir, &url).await?;
            println!("{}", serde_json::to_string_pretty(&report)?);
            return Ok(());
        }
        // M13-S5 (#110): the schema of the PostgreSQL database, before the first import and at every upgrade.
        Some("migrate-postgres") => {
            let url = std::env::var("OPTERMIX_HUB_MIGRATE_URL").context("set OPTERMIX_HUB_MIGRATE_URL to the address of the database, as optermix_migrator")?;
            let done = pg_schema::migrate(&url).await?;
            println!("{}", if done.is_empty() { format!("nothing to do: the schema is {}", pg_schema::newest()) } else { format!("applied {}", done.join(", ")) });
            return Ok(());
        }
        // M13-S4c (#109): closes gateway.db for good once all of it is in PostgreSQL.
        Some("close-sqlite") => {
            let url = std::env::var("OPTERMIX_HUB_MIGRATE_URL").context("set OPTERMIX_HUB_MIGRATE_URL to the address of the imported database, as optermix_migrator")?;
            println!("{}", serde_json::to_string_pretty(&to_postgres::close_sqlite(&cfg.data_dir, &url).await?)?);
            return Ok(());
        }
        // M13-S8 (#113): for whoever lost the phone and the recovery codes and can reach this folder.
        Some("recovery-file") => {
            let path = auth::make_recovery_file(&cfg.data_dir)?;
            println!("{}: within an hour, sign in with your name, your password and its content as the code. The second factor is then off.", path.display());
            return Ok(());
        }
        // M13-S5 (#110): a gateway.db for the previous Hub, with every security change since the move.
        Some("to-sqlite") => {
            let [copy, hub_key, to] = <[_; 3]>::try_from(args[1..].iter().map(std::path::PathBuf::from).collect::<Vec<_>>())
                .map_err(|_| anyhow::anyhow!("usage: optermix-hub to-sqlite <the imported copy of gateway.db> <its hub.key> <new file>"))?;
            let url = std::env::var("OPTERMIX_HUB_MIGRATE_URL").context("set OPTERMIX_HUB_MIGRATE_URL to the address of the Hub's database, as optermix_migrator")?;
            println!("{}", serde_json::to_string_pretty(&to_sqlite::run(copy, hub_key, &to, &cfg.data_dir, &url).await?)?);
            return Ok(());
        }
        Some(other) => anyhow::bail!("unknown command {other} (commands: --version, healthcheck, backup <file>, migrate-postgres, to-postgres <gateway.db> <hub.key>, close-sqlite, recovery-file, to-sqlite <copy> <hub.key> <new file>, vault <folder> <socket> <uid>, vault-check <socket>)"),
        None => {}
    }
    #[cfg(unix)]
    if unsafe { libc_geteuid() } == 0 && config::setting("REA_GW_ALLOW_ROOT").as_deref() != Some("1") {
        anyhow::bail!("refusing to run as root: run the gateway as an ordinary user (OPTERMIX_HUB_ALLOW_ROOT=1, or the old REA_GW_ALLOW_ROOT=1, overrides)");
    }
    #[cfg(unix)]
    if let Some((_, uid)) = &cfg.proxy_socket
        && *uid == unsafe { libc_geteuid() }
    {
        // Every terminal of the Hub runs as this user, and could name any client address.
        anyhow::bail!("OPTERMIX_HUB_PROXY_UID is the Hub's own user ({uid}): run the proxy as another one");
    }
    if cfg.database_url_file.is_some() && !cfg.trusted_proxies.is_empty() {
        tracing::warn!("{} trusts an address, which every program on this host may share; use OPTERMIX_HUB_PROXY_SOCKET instead", config::label("REA_GW_TRUSTED_PROXIES"));
    }
    let opened = match &cfg.database_url_file {
        Some(f) => db::open_postgres(&cfg.data_dir, f, cfg.hub_name.as_deref()).inspect(|_| tracing::info!("database: PostgreSQL")),
        None => db::open(&cfg.data_dir, cfg.hub_name.as_deref()),
    }
    .context("open the gateway database")?;
    if let Some(m) = &opened.migration {
        match (&m.backup, &m.backup_sha256) {
            (Some(b), Some(sha)) => tracing::warn!("gateway.db migrated from schema {} to {}; the previous database is backed up at {} (sha256 {sha})", m.from, m.to, b.display()),
            _ => tracing::info!("gateway.db created at schema {}", m.to),
        }
    }
    if opened.key_created {
        tracing::info!("created the Hub identity key {} (fingerprint {}); keep it with the data folder's backups", opened.key.path.display(), opened.key.fingerprint);
    }
    // No desktop link exists yet: desktops the last process left "online" are offline until
    // their link connects again (S19).
    match machines::connectors_offline_at_start(&opened.db.lock(), db::now_ms()) {
        Ok(0) => {}
        Ok(n) => tracing::info!("{n} desktop machine(s) offline until their link connects again"),
        Err(e) => tracing::warn!("could not reset desktop machine states: {e:#}"),
    }
    let auth = auth::Auth::new(opened.db.clone(), &cfg.data_dir, cfg.session_max, cfg.session_idle)?.sealing(opened.key.sealer.clone());
    if let Some(path) = auth.ensure_setup_token()? {
        // Appliance installs (CasaOS / 6DAiNAS-OS) show container logs to the admin but give no
        // shell: there the token is printed until the owner exists (it is deleted after setup).
        if config::setting("REA_GW_LOG_SETUP_TOKEN").as_deref() == Some("1") {
            let token = std::fs::read_to_string(&path).context("read the setup token")?;
            tracing::warn!("first run: open the web page and create the owner account with this one-time setup token: {}", token.trim());
        } else {
            tracing::warn!("first run: create the owner account with the setup token in {} (readable only by this user)", path.display());
        }
    }
    if !cfg.bind.ip().is_loopback() {
        tracing::warn!("listening on {} (not loopback): put HTTPS in front and keep the port private", cfg.bind);
    }
    let core = Arc::new(core::CoreHandle::new(cfg.hc.clone(), cfg.core_session.clone(), core::OPTIONS).with_context(|| config::label("REA_GW_CORE_SESSION"))?);
    match core.get().await {
        Ok(c) => tracing::info!("herdr-core {} (session {})", c.hello["version"].as_str().unwrap_or("?"), cfg.core_session),
        Err(e) => tracing::warn!("herdr-core not reachable yet: {e:#}"),
    }
    let terminals = ws::Terminals::new(cfg.max_terminals);
    let bind = cfg.bind;
    let (notices, _) = tokio::sync::broadcast::channel(256);
    let hub = hubkey::Hub::new(opened.hub.hub_id.clone(), opened.hub.name.clone(), opened.hub.connectors_enabled, opened.key);
    hub.set_mobile_enabled(opened.hub.mobile_enabled);
    tracing::info!(
        "Hub {} \"{}\" (fingerprint {}); desktop connections: environment {}, owner toggle {}; phones and tablets: environment {}, owner toggle {}",
        hub.id,
        hub.name(),
        hub.key.fingerprint,
        if cfg.hub_connectors { "on" } else { "off (OPTERMIX_HUB_CONNECTORS or REA_HUB_CONNECTORS not 1)" },
        if hub.connectors_enabled() { "on" } else { "off" },
        if cfg.hub_mobile { "on" } else { "off (OPTERMIX_HUB_MOBILE or REA_HUB_MOBILE not 1)" },
        if hub.mobile_enabled() { "on" } else { "off" }
    );
    let devices = devices::Devices::new(opened.db.clone(), notices.clone());
    let pairing = pairing::Pairing::new(opened.db.clone(), notices.clone());
    let (bus, watch, leases, shutdown) = State::s5(&core, &opened.db);
    let mobile = mobile::Mobile::new(opened.db.clone(), notices.clone());
    // M13: months ahead, expiry and the check of the audit chains, a minute after the start and then every day.
    let db = opened.db.clone();
    tokio::spawn(async move {
        tokio::time::sleep(std::time::Duration::from_secs(60)).await;
        loop {
            let work = db.lock().upkeep();
            let Some(work) = work else { return };
            let wait = match tokio::task::spawn_blocking(work).await {
                Ok(Ok(said)) => {
                    for s in said {
                        tracing::info!("database upkeep: {s}");
                    }
                    24 * 3600
                }
                Ok(Err(e)) => {
                    tracing::error!("database upkeep: {e:#}");
                    3600
                }
                Err(e) => {
                    tracing::error!("database upkeep: {e}");
                    3600
                }
            };
            tokio::time::sleep(std::time::Duration::from_secs(wait)).await;
        }
    });
    let state = Arc::new(State { cfg, auth, core, terminals, db: opened.db, hub, devices, pairing, notices, bus, watch, leases, shutdown, links: link::Links::default(), mobile });
    // S5: the Hub-core watcher, the notices → bus forwarder and the lease expiry ticker.
    corewatch::spawn(state.clone());
    sync_ws::spawn_notices(state.clone());
    state.leases.spawn_ticker();
    // S7: revocations cut their link, registry pushes, pairing expiry marks.
    link::spawn(state.clone());
    let stopping = state.shutdown.clone();
    let after = state.clone();
    let listener = tokio::net::TcpListener::bind(bind).await.with_context(|| format!("bind {bind}"))?;
    let app = app(state);
    #[cfg(unix)]
    let by_socket = match &after.cfg.proxy_socket {
        None => None,
        Some((path, uid)) => {
            let socket = proxy::ProxySocket::bind(path, *uid).context("OPTERMIX_HUB_PROXY_SOCKET")?;
            tracing::info!("proxy socket {} for uid {uid}; the port trusts no client-address header", path.display());
            let served = app.clone().layer(middleware::from_fn_with_state(after.cfg.client_ip_header, proxy::from_socket));
            let mut stop = after.shutdown.subscribe();
            Some(tokio::spawn(async move { axum::serve(socket, served).with_graceful_shutdown(async move { _ = stop.wait_for(|s| *s).await }).await }))
        }
    };
    tracing::info!("optermix-hub {} on http://{bind}", env!("CARGO_PKG_VERSION"));
    axum::serve(listener, app.into_make_service_with_connect_info::<std::net::SocketAddr>())
        .with_graceful_shutdown(async move {
            // Whichever comes first: Ctrl+C, or SIGTERM (what `docker stop` sends). Windows (the
            // test-only gateway.exe of ci-connector) has Ctrl+C only.
            #[cfg(unix)]
            {
                let mut term = tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate()).expect("SIGTERM handler");
                tokio::select! {
                    _ = tokio::signal::ctrl_c() => {}
                    _ = term.recv() => {}
                }
            }
            #[cfg(not(unix))]
            let _ = tokio::signal::ctrl_c().await;
            tracing::info!("shutting down: browsers detach, terminals keep running in herdr-core");
            // Open terminal and sync sockets say goodbye (lost hub_restart, close 1001).
            stopping.send_replace(true);
        })
        .await?;
    #[cfg(unix)]
    if let Some(s) = by_socket {
        s.await??;
        _ = after.cfg.proxy_socket.as_ref().map(|(p, _)| std::fs::remove_file(p));
    }
    // axum does not wait for upgraded sockets: give them up to 3 s to finish. A terminal's lease is released before the process ends
    // (TM-22), and a live connection hears 1001 instead of a broken connection.
    let deadline = std::time::Instant::now() + std::time::Duration::from_secs(3);
    while after.terminals.in_use() + after.bus.sockets.in_all() > 0 && std::time::Instant::now() < deadline {
        tokio::time::sleep(std::time::Duration::from_millis(25)).await;
    }
    if after.terminals.in_use() > 0 {
        tracing::warn!("{} terminal socket(s) still closing at exit; the next start clears what they held", after.terminals.in_use());
    }
    Ok(())
}

fn healthcheck(port: u16) -> Result<()> {
    use std::io::{Read, Write};
    let mut s = std::net::TcpStream::connect(("127.0.0.1", port))?;
    s.set_read_timeout(Some(std::time::Duration::from_secs(5)))?;
    s.write_all(b"GET /api/v1/health HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n")?;
    let mut out = String::new();
    s.read_to_string(&mut out)?;
    if out.starts_with("HTTP/1.1 200") { Ok(()) } else { anyhow::bail!("unhealthy: {}", out.lines().next().unwrap_or("")) }
}

/// A Hub started in the background by a non-interactive shell (`nohup hub &`, as the sandbox and
/// M07 launch scripts do) inherits SIGINT and SIGQUIT as ignored, and ignored signals survive
/// exec. The `hc connect` the Hub spawns at start, the core server that autostarts from it, and
/// every shell and program in every terminal would then ignore them too: Ctrl+C and Ctrl+\ typed
/// in the browser would stop working. Restore the defaults before anything is spawned (graceful
/// shutdown installs its own SIGINT handler later; a handler is reset to the default on exec).
/// SIGHUP is left as inherited (`nohup` means it).
#[cfg(unix)]
fn restore_default_signals() {
    const SIGINT: i32 = 2;
    const SIGQUIT: i32 = 3;
    const SIG_DFL: usize = 0;
    // SAFETY: signal(2) with SIG_DFL only changes this process's disposition; nothing else in
    // the process has installed a handler for these signals yet.
    unsafe {
        libc_signal(SIGINT, SIG_DFL);
        libc_signal(SIGQUIT, SIG_DFL);
    }
}

#[cfg(unix)]
unsafe extern "C" {
    #[link_name = "geteuid"]
    fn libc_geteuid() -> u32;
    #[link_name = "signal"]
    fn libc_signal(signum: i32, handler: usize) -> usize;
}

#[cfg(all(test, target_os = "linux"))]
mod tests {
    /// Whether `sig` is ignored, from a `SigIgn:` line of /proc/<pid>/status.
    fn ignored_in(status: &str, sig: u32) -> bool {
        let line = status.lines().find(|l| l.starts_with("SigIgn:")).expect("SigIgn line");
        let mask = u64::from_str_radix(line["SigIgn:".len()..].trim(), 16).expect("hex mask");
        mask & (1 << (sig - 1)) != 0
    }

    #[test]
    fn inherited_ignored_sigint_and_sigquit_are_restored_for_children() {
        const SIG_IGN: usize = 1;
        let child = || String::from_utf8(std::process::Command::new("cat").arg("/proc/self/status").output().unwrap().stdout).unwrap();
        // As if started with `nohup gateway &` from a non-interactive shell.
        unsafe {
            super::libc_signal(2, SIG_IGN);
            super::libc_signal(3, SIG_IGN);
        }
        let before = child();
        assert!(ignored_in(&before, 2) && ignored_in(&before, 3), "a child inherits ignored signals");
        super::restore_default_signals();
        let own = std::fs::read_to_string("/proc/self/status").unwrap();
        let after = child();
        assert!(!ignored_in(&own, 2) && !ignored_in(&own, 3));
        assert!(!ignored_in(&after, 2) && !ignored_in(&after, 3), "the core and terminals the Hub starts get Ctrl+C and Ctrl+\\ back");
    }
}
