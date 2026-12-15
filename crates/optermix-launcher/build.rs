//! The same icon and names as the desktop program, so a taskbar pin keeps its icon.
fn main() {
    println!("cargo:rerun-if-changed=../../assets/icons/optermix.ico");
    #[cfg(windows)]
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        winresource::WindowsResource::new()
            .set_icon("../../assets/icons/optermix.ico")
            .set("ProductName", "OpTermix")
            .set("FileDescription", "OpTermix - terminals and coding agents")
            .set("CompanyName", "OpTermix project")
            .set("LegalCopyright", "Apache-2.0. Based on herdr-app (c) Herdr contributors. Not an official Herdr release.")
            .set("OriginalFilename", "optermix.exe")
            .set("InternalName", "optermix")
            .compile()
            .expect("cannot embed the icon");
    }
}
