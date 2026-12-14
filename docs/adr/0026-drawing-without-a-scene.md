# 0026 · The iOS host's app on the Mac does not draw without a scene

Accepted 2026-12-14. Felix asked for iPhone and iPad captures while the Studio's session is locked, where the iOS host's app on the Mac gets no scene ([ADR 0022](0022-ios-host-lifecycle.md)). Claude, for him, measured whether the app can draw without one. It records, for [ADR 0017](0017-ios-host.md), what was tried.

## Decision

No way to draw without a scene is adopted. On a locked session the app is still refused at once, and iPhone and iPad captures draw in the kept simulators ([ADR 0025](0025-simulator-captures.md)).

## Measured

A probe app, signed as the host's is, drew six SwiftUI roots in 390×600 pt windows: text with a button, List, Form with TextField and Toggle, TextField, NavigationSplitView, NavigationStack. Each was compared with the same root drawn in a window of the app's scene by `drawHierarchy`, the way captures draw. The table gives the share of pixels more than 16 of 255 apart. Studio, unlocked, 2026-12-14, iOS app on the Mac:

| Way | Result |
|---|---|
| `drawHierarchy`, window with no scene | blank, all six |
| `drawHierarchy` or `layer.render`, hidden window in the scene | blank, all six |
| `ImageRenderer` | a placeholder for each UIKit-backed view (all but text) |
| `layer.render`, window with no scene | text 2.1 %, TextField 1.0 %, NavigationStack 4.1 %, Form 7.7 %, List 8.8 %, NavigationSplitView 84.7 % |

Without a scene, content sits about 13 pt higher, controls take the accent tint where the scene's window had the inactive grey, and NavigationSplitView shows its detail column, not its sidebar. In an iOS 27.2 simulator `layer.render` with no scene differed by 0.4–2.2 %, and the other ways failed the same way.

## Not measured

Whether the app draws this way while the session is locked, and whether any launch option, Info.plist key or RunningBoard state lets it get a scene then. Both need a locked session, and Claude does not lock it: only a person can unlock it (watch decision D3492). They wait for the next lock, beside the simulators' locked run.

## Limits

`layer.render` with no scene is the only way that drew every view. Its differences would have to be named in `inspect`'s limitations before its captures could count.
