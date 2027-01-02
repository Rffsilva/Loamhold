//! The icon and the name Windows shows for the program.
fn main() {
    println!("cargo:rerun-if-changed=assets/icon.ico");
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        let mut r = winresource::WindowsResource::new();
        r.set_icon("assets/icon.ico")
            .set("ProductName", "Loamhold Launcher")
            .set("FileDescription", "Loamhold Launcher");
        r.compile().expect("the Windows icon");
    }
}
