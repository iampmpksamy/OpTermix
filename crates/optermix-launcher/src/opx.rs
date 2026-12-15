//! `opx`: the OpTermix command line (M12-S6, #101; owner decision 2026-12-16). For now a thin
//! launcher: `opx connector <args>` runs `optermix-connector <args>`, `opx desktop <args>` and any
//! other `opx <command> <args>` run `optermix-desktop <command> <args>`; `opx`, `opx --help` and
//! `opx --version` answer here. Its own functions (signed requests to a Hub) come in M24-S4.
//!
//! The programs are looked up beside this file, then one folder up: the deb and the tar.gz put
//! `opx` beside them, the MSI in a `bin` folder of its own (the only folder it adds to PATH, so
//! only `opx` is on PATH). On Linux and macOS the program replaces this process (`exec`), so
//! signals, the terminal and the exit status are the program's own.

use std::ffi::OsString;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

const DESKTOP: &str = "optermix-desktop";
const CONNECTOR: &str = "optermix-connector";

const HELP: &str = "\
opx: the OpTermix command line.

Usage:
  opx <command> [args]            a desktop command: ls, status, do, commands, feedback, shot, check
  opx desktop [args]              optermix-desktop with these arguments (opx desktop --help: all of them)
  opx connector <command> [args]  the desktop connector: status, stop, autostart, access, version, ...
                                  (opx connector help: all of them)
  opx --version                   this program's version
  opx --help                      this text

opx runs the programs installed beside it; it reads and changes nothing itself.
";

#[derive(Debug, PartialEq, Eq)]
enum Route {
    Help,
    Version,
    Run(&'static str, Vec<OsString>),
}

fn route(args: Vec<OsString>) -> Route {
    let Some(first) = args.first().and_then(|a| a.to_str()) else {
        return if args.is_empty() { Route::Help } else { Route::Run(DESKTOP, args) };
    };
    match first {
        "-h" | "--help" | "help" => Route::Help,
        "-V" | "--version" | "version" => Route::Version,
        "connector" => Route::Run(CONNECTOR, args[1..].to_vec()),
        "desktop" => Route::Run(DESKTOP, args[1..].to_vec()),
        _ => Route::Run(DESKTOP, args),
    }
}

/// `name` beside `exe`'s folder, else in the folder above it.
fn find(exe: &Path, name: &str) -> Option<PathBuf> {
    let file = format!("{name}{}", std::env::consts::EXE_SUFFIX);
    let here = exe.parent()?;
    [Some(here), here.parent()].into_iter().flatten().map(|dir| dir.join(&file)).find(|p| p.is_file())
}

#[cfg(unix)]
fn run(program: &Path, args: Vec<OsString>) -> ExitCode {
    use std::os::unix::process::CommandExt;
    let e = Command::new(program).args(args).exec();
    eprintln!("opx: cannot start {}: {e}", program.display());
    ExitCode::from(1)
}

#[cfg(windows)]
fn run(program: &Path, args: Vec<OsString>) -> ExitCode {
    // Ctrl+C reaches every program of this console; the program decides, and opx waits for it.
    unsafe extern "system" fn ignore(_: u32) -> i32 {
        1
    }
    #[link(name = "kernel32")]
    unsafe extern "system" {
        fn SetConsoleCtrlHandler(handler: Option<unsafe extern "system" fn(u32) -> i32>, add: i32) -> i32;
    }
    unsafe { SetConsoleCtrlHandler(Some(ignore), 1) };
    match Command::new(program).args(args).status() {
        Ok(status) => ExitCode::from(status.code().map_or(1, |c| u8::try_from(c).unwrap_or(1))),
        Err(e) => {
            eprintln!("opx: cannot start {}: {e}", program.display());
            ExitCode::from(1)
        }
    }
}

fn main() -> ExitCode {
    match route(std::env::args_os().skip(1).collect()) {
        Route::Help => {
            print!("{HELP}");
            ExitCode::SUCCESS
        }
        Route::Version => {
            println!("opx {} (OpTermix)", env!("CARGO_PKG_VERSION"));
            ExitCode::SUCCESS
        }
        Route::Run(name, args) => {
            let exe = std::env::current_exe().ok().and_then(|p| p.canonicalize().ok());
            match exe.as_deref().and_then(|exe| find(exe, name)) {
                Some(program) => run(&program, args),
                None => {
                    eprintln!("opx: {name} is not installed beside opx");
                    ExitCode::from(1)
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(list: &[&str]) -> Vec<OsString> {
        list.iter().map(OsString::from).collect()
    }

    #[test]
    fn routes() {
        assert_eq!(route(args(&[])), Route::Help);
        for help in ["-h", "--help", "help"] {
            assert_eq!(route(args(&[help])), Route::Help);
        }
        for version in ["-V", "--version", "version"] {
            assert_eq!(route(args(&[version])), Route::Version);
        }
        assert_eq!(route(args(&["connector", "status", "--json"])), Route::Run(CONNECTOR, args(&["status", "--json"])));
        assert_eq!(route(args(&["connector"])), Route::Run(CONNECTOR, args(&[])));
        assert_eq!(route(args(&["desktop", "--help"])), Route::Run(DESKTOP, args(&["--help"])));
        assert_eq!(route(args(&["ls"])), Route::Run(DESKTOP, args(&["ls"])));
        assert_eq!(route(args(&["do", "--name", "api"])), Route::Run(DESKTOP, args(&["do", "--name", "api"])));
        // Only the first argument is opx's: later ones pass unchanged.
        assert_eq!(route(args(&["status", "--version"])), Route::Run(DESKTOP, args(&["status", "--version"])));
    }

    #[test]
    fn finds_programs_beside_then_one_folder_up() {
        let root = std::env::temp_dir().join(format!("opx-find-{}", std::process::id()));
        let bin = root.join("bin");
        std::fs::create_dir_all(&bin).unwrap();
        let file = |dir: &Path, name: &str| {
            let p = dir.join(format!("{name}{}", std::env::consts::EXE_SUFFIX));
            std::fs::write(&p, b"").unwrap();
            p
        };
        let opx = file(&bin, "opx");
        let desktop_up = file(&root, DESKTOP);
        assert_eq!(find(&opx, DESKTOP), Some(desktop_up));
        let desktop_here = file(&bin, DESKTOP);
        assert_eq!(find(&opx, DESKTOP), Some(desktop_here));
        assert_eq!(find(&opx, CONNECTOR), None);
        std::fs::remove_dir_all(&root).unwrap();
    }
}
