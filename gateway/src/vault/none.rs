//! The vault needs users, Unix sockets and file modes. A Hub on another system, which only the tests build, has none.
#![allow(dead_code)]

pub enum Said {
    Yes(serde_json::Value),
    No(String),
}

pub async fn say(_socket: &std::path::Path, _request: &serde_json::Value) -> anyhow::Result<Said> {
    anyhow::bail!("there is no SSH vault on this system")
}
