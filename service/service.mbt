///|
/// Answers every command: the one function the binary carries a `Request` to.
/// A stream command's lines before its answer go to `emit`; `provider` is
/// the name and version the binary answers clients with.
pub async fn handle(
  request : @core.Request,
  emit~ : async (Json) -> Unit = _ => (),
  provider~ : String = @core.binary,
) -> @core.Answer {
  match request {
    Doctor => Doctor(findings=[])
    Webdriver(port~, tide_host~, package_dir~, product~, idle~) =>
      webdriver(
        { port, tide_host, package_dir, product, idle, provider, },
        emit,
      )
  }
}
