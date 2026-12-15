//! The same icon and names as the desktop program, so a taskbar pin keeps its icon.
fn main() {
    println!("cargo:rerun-if-changed=../../assets/icons/optermix.ico");
    #[cfg(windows)]
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        // Each program its own names (M12-S6: opx.exe beside optermix.exe in this package).
        for (binary, description) in [("optermix", "OpTermix - terminals and coding agents"), ("opx", "OpTermix command line")] {
            winresource::WindowsResource::new()
                .set_icon("../../assets/icons/optermix.ico")
                .set("ProductName", "OpTermix")
                .set("FileDescription", description)
                .set("CompanyName", "OpTermix project")
                .set("LegalCopyright", "Apache-2.0. Based on herdr-app (c) Herdr contributors. Not an official Herdr release.")
                .set("OriginalFilename", &format!("{binary}.exe"))
                .set("InternalName", binary)
                .compile_for(binary)
                .expect("cannot embed the icon");
        }
    }
}
