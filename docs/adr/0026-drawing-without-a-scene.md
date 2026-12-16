# 0026 · The iOS host's app on the Mac does not draw without a scene

Accepted 2026-12-14. Felix asked for iPhone and iPad captures while the Studio's session is locked, where the iOS host's app on the Mac was then thought to get no scene ([ADR 0022](0022-ios-host-lifecycle.md)). Claude, for him, measured whether the app can draw without one. It records, for [ADR 0017](0017-ios-host.md), what was tried.

## Decision

No way to draw without a scene is adopted. None is needed on a locked session: the host's own app gets its scene there ([ADR 0022](0022-ios-host-lifecycle.md), amended 2026-12-16). iPhone and iPad captures draw in the kept simulators ([ADR 0025](0025-simulator-captures.md)).

## Measured

A probe app, signed as the host's is, drew six SwiftUI roots in 390×600 pt windows: text with a button, List, Form with TextField and Toggle, TextField, NavigationSplitView, NavigationStack. Each was compared with the same root drawn in a window of the app's scene by `drawHierarchy`, the way captures draw. The table gives the share of pixels more than 16 of 255 apart. Studio, unlocked, 2026-12-14, iOS app on the Mac:

| Way | Result |
|---|---|
| `drawHierarchy`, window with no scene | blank, all six |
| `drawHierarchy` or `layer.render`, hidden window in the scene | blank, all six |
| `ImageRenderer` | a placeholder for each UIKit-backed view (all but text) |
| `layer.render`, window with no scene | text 2.1 %, TextField 1.0 %, NavigationStack 4.1 %, Form 7.7 %, List 8.8 %, NavigationSplitView 84.7 % |

Without a scene, content sits about 13 pt higher, controls take the accent tint where the scene's window had the inactive grey, and NavigationSplitView shows its detail column, not its sidebar. In an iOS 27.2 simulator `layer.render` with no scene differed by 0.4–2.2 %, and the other ways failed the same way.

## Measured locked

Studio, macOS 27.2.1, 2026-12-16, the same signed probe run three times, 23:00:27–23:01:06 JST, `IOConsoleLocked` and `CGSSessionScreenIsLocked` true before and after each, the display kept awake by `caffeinate -u -d`:

- `layer.render` with no scene drew all six, at the unlocked shares above (TextField 0.9 %); the other ways failed as they did unlocked.
- The app got a scene in all three runs, and its window drew by `drawHierarchy`. Every picture, of every way, is identical to its unlocked twin (144 pairs).

So a lock alone does not withhold the scene, and drawing without one gains nothing here.

## Not measured

Whether a locked session whose display sleeps gives a scene.

## Limits

`layer.render` with no scene is the only way that drew every view. Its differences would have to be named in `inspect`'s limitations before its captures could count.
