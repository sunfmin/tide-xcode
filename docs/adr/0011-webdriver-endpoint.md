# 0011 · The WebDriver endpoint serves isolated sessions on loopback

Accepted 2026-12-13. Claude for Felix, recorded on the first Moonlight endpoint: “Serve isolated SwiftUI sessions through the direct Moonlight WebDriver endpoint”, following “TIDE's serve/session boundaries: bind to loopback, with an explicit session capability and lifetime”, so that “the owner can iterate locally on the native host before remote transport ships”.

## Placement

`tide-xcode webdriver` serves the [Moonlight profile](https://github.com/sunfmin/moonlight-protocol) from MoonBit. It starts `tide-host serve` as its child and drives it over stdio, so the host keeps listening on no socket. The wire is the profile's, not `handle`'s: WebDriver fixes its paths, so the endpoint does not use tide-cli's `serve` capability. It follows that capability's rules where they apply. It prints `{"serving": url}` once it listens, logs one JSON line per request on stderr, and refuses a port it cannot take.

## Boundary

Webdriver decides, service serves: `webdriver` is pure; `service`, the one package importing `moonbitlang/core/async`, holds the server and the host child.

## Sessions

It listens on 127.0.0.1 alone; a forward the owner sets up, such as Rex, is the only way in from another machine. A session's id is 128 random bits, and holding it is the only way to drive that session, read its frames or open its socket. A session unused for its lifetime ends, as Delete Session ends it. The owner's session and an agent's are two sessions, and one's input, focus and events never reach the other. Amended 2026-12-13 by [ADR 0016](0016-target-host.md): an endpoint serves the variants of one platform's host, which `--platform` names.

## Input and identity

Input reaches a session only through its own views: a press is the control's accessibility action, and typing goes through the session window's field editor. No global event is posted. An element handle names its control by semantic ID and by which of that ID's controls it is, never by position, so a handle survives a reorder within its generation and an action record survives a translation. Secure text never leaves the provider: an action typed into a secure field is recorded redacted.

## Frames

A frame is drawn in memory and answered in the reply; the endpoint and the host write none to disk. A pin answers one frame's PNG with the state it was drawn at, under the session's lock, so no other frame comes between them. A frame becomes durable only when a client captures it. A session shows a scenario after its steps, nothing focused, whether it opens on it, selects it or resets it, as the host's captures draw it (ADR 0021): a frame the owner approves in Moonlight is the frame `inspect` judges by its digest. A scenario that starts where a flow acts its steps out is one without steps. Amended 2026-12-14, Claude for Felix: a select had drawn a scenario before its steps, so no version the owner could approve in Moonlight was the frame `inspect` judged.

## The profile

The profile's MoonBit binding is copied into `protocol/` from the commit `acceptance/package.json` pins, because factorium's worktrees check out no submodule. A test holds that copy to the profile the pin installs. The shared WebdriverIO conformance suite at the same pin runs against the endpoint, together with the Moonlight conformance scene linked into the host.

Amended 2026-12-13 by [ADR 0018](0018-target-and-runtime.md): the endpoint serves profile 1.2, binding each session to a target and a runtime.
