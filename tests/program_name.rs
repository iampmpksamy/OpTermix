//! HERDR REA M12-S5 R2 (#100, G2): the installed desktop program is `optermix-desktop`
//! (`optermix` stays a link to it until 1.0). Its own messages name it.

use std::process::Command;

fn run(arg: &str) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_herdr-app")).arg(arg).output().unwrap()
}

#[test]
fn version_names_the_program_and_the_product() {
    let out = String::from_utf8(run("--version").stdout).unwrap();
    assert_eq!(out, format!("optermix-desktop {} (OpTermix)\n", env!("CARGO_PKG_VERSION")));
}

#[test]
fn help_and_errors_name_the_program() {
    let help = String::from_utf8(run("--help").stdout).unwrap();
    assert!(help.starts_with("optermix-desktop: OpTermix,"), "{help}");
    assert!(help.contains("\n  optermix-desktop ls ") && !help.contains("\n  optermix ls "), "{help}");
    assert!(help.contains("`optermix` starts the same program"), "{help}");
    let out = run("--no-such-flag");
    assert_eq!(out.status.code(), Some(2));
    let err = String::from_utf8(out.stderr).unwrap();
    assert!(err.starts_with("optermix-desktop: unknown argument"), "{err}");
}
