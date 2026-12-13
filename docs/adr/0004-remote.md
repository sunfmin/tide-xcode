# 0004 · One remote review surface

Accepted 2026-12-13. Felix, control design session, “我想让它能支持远程访问。比如我在我的 Mac Studio 上面开发。” and “把这份功能直接做到 moonlight 里，你觉得如何？”

## Division of work

Run the Swift host and the MoonBit provider on the development Mac. Implement the [Moonlight Protocol](https://github.com/sunfmin/moonlight-protocol) directly. Advertise capabilities and the profile version. Keep Appium optional for physical devices. Scope all input and observation to the selected session.

[Moonlight](https://github.com/sunfmin/moonlight) is the browser UI. Use loopback services and authenticated Rex forwarding for remote use. Do not expose the development Mac to the public network. Keep the owner session separate from agent sessions. Support click, type, scroll, scenario and variant changes, reset and inspection. Reload automatically, restoring compatible state and reporting any reset.

[trot-cli](https://github.com/sunfmin/trot-cli) records and replays in its existing ledger. Supply semantic IDs, stable row identities, actions and observable outcomes. Derive protocol values from the shared definitions. A transient frame becomes durable only on deliberate capture. Preserve the exact revision and scenario behind the selected frame.
