//! `optermix`: starts `optermix-desktop` beside this file with the same arguments, waits for it
//! and exits with its code. Windows only in the packages (Linux has a link; the tar.gz a script).
//!
//! A Windows window program has no console. When this one was started from a terminal and its
//! output is not piped, it attaches to that terminal first, so the desktop (which attaches to its
//! parent's console in the same case) prints its answers there.
#![cfg_attr(windows, windows_subsystem = "windows")]

use std::path::PathBuf;
use std::process::{Command, ExitCode};

const PROGRAM: &str = "optermix-desktop";

fn program() -> Option<PathBuf> {
    let exe = std::env::current_exe().ok()?;
    Some(exe.parent()?.join(format!("{PROGRAM}{}", std::env::consts::EXE_SUFFIX)))
}

#[cfg(windows)]
fn attach_console() {
    const ATTACH_PARENT_PROCESS: u32 = u32::MAX;
    const STD_OUTPUT_HANDLE: u32 = -11i32 as u32;
    #[link(name = "kernel32")]
    unsafe extern "system" {
        fn AttachConsole(process: u32) -> i32;
        fn GetStdHandle(which: u32) -> *mut core::ffi::c_void;
    }
    let out = unsafe { GetStdHandle(STD_OUTPUT_HANDLE) };
    if out.is_null() || out as isize == -1 {
        unsafe { AttachConsole(ATTACH_PARENT_PROCESS) };
    }
}

fn main() -> ExitCode {
    #[cfg(windows)]
    attach_console();
    let Some(program) = program() else { return ExitCode::from(1) };
    match Command::new(&program).args(std::env::args_os().skip(1)).status() {
        Ok(status) => ExitCode::from(status.code().map_or(1, |c| u8::try_from(c).unwrap_or(1))),
        Err(e) => {
            eprintln!("optermix: cannot start {}: {e}", program.display());
            ExitCode::from(1)
        }
    }
}
