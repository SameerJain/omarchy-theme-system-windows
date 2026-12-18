fn main() {
    winresource::WindowsResource::new()
        .set_icon("../app/app.ico")
        .compile()
        .unwrap();
}
