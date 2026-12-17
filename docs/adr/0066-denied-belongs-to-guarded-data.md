# 0066 · A denied state belongs to a screen that reads guarded data

Accepted 2026-12-17, Claude for Felix, after the QA trials of 0.1.88 to 0.1.90: each trial app (Darak, Mazha, Somn, Thota, Eger) shipped the starter's `list-denied`, "Access Is Off … Turn it on in Settings", over the app's own records. iOS and macOS ask no permission for an app's own data, so Settings has no switch to turn on and Open Settings led nowhere. Their three logs raised that it did not say which access was off: there was none to say. Six issues had polished its words, ground and button.

## Decision

The starter's to-do list has no denied state: no `ListPhase.denied`, `LoadOutcome.denied` or `openSettings` action, no `list-denied` scenario, no words for it in the string catalog, and no shell code opening Settings. Its plan says why, as a habit dropped.

ADR 0002's "denied" path is a screen's that reads what the system guards: photos, the camera, the microphone, location, contacts, calendars, reminders, Bluetooth, motion, health data. Such a screen gets the state with the reading, and names the switch as the app's page in Settings does (Photos, Location, Calendars …); `tide-xcode help design` says how. Notifications are the push module's, which has had its own denied state, naming Settings, from the start.

A project made earlier keeps its own `Model.swift`, `Screens.swift` and `Scenarios.swift` when it edited them (an upgrade leaves an edited file as it is): its denied state stays and builds. Its shell, `App/<Name>App.swift`, if unedited, is upgraded to the one that opens no Settings, so the state's button does nothing there, as the state stood for no permission.

## Rejected

- Keeping the state, the plan to name the permission it stands for: every app would carry a screen to delete, and each trial showed it kept.
- A reviewer rule against an Access Is Off screen with no permission: the app's code, not its captures, says what it reads.

## Cost

One scenario fewer, drawn in each variant. Eger's last evidence (0.1.90, iPhone and Mac, two locales, two appearances, two text sizes on the iPhone) held 168 captures, 12 of them `list-denied` (8 iPhone, 4 Mac): 7 %. Its three evidence runs took 63, 51 and 46 s, so the state cost it about 4.5, 3.6 and 3.3 s, 11 s in the trial, besides what the reviewer read of it each round and one screen more for the owner to approve. An app on the iPad as well draws 8 more.
