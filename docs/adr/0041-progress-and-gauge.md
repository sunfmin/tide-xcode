# 0041 · A `ProgressView` and a `Gauge` are elements, of the role `progress`

Accepted 2026-12-16, Claude for Felix, after a trial whose starter drew "Loading your items…" in no capture's elements: no rule judged it, untranslated included, and the reviewer told the app its loading state was lost to VoiceOver.

## Decision

Both are one element of a role of their own. Its message is its `text`, so the rules of text judge it, and a person acts on it nowhere, so it owes no target and no name. Rejected: the role `text`, which says nothing of a spinner with no message, nor of how far a bar is.

Its message is the app's words alone. iOS reads a spinner as "In progress, Loading your items…", the first words UIKit's, in the variant's language; they are taken out by what the indicator's own view answers, so no list of them is kept. A message and how far it is ("Copying, 4 of 10") stay joined, as both systems read them, and each piece is looked for in the catalog.

Its text's color is read outside the indicator's frame: a tinted bar is wide ink, and passes for words. A `Gauge` is drawn by SwiftUI with no view to say where, so its text's color is counted `unjudged`.

Neither system gives a `Gauge` a role or trait: an element with a value and no role is read as a `progress`, an app's own chart with a value among them, but a Swift Charts `Chart` (ADR 0059) and one the app has VoiceOver adjust (`.accessibilityAdjustableAction`), which is a `slider`.

## Limits

Measured on macOS 27.2 and iOS 27.2. `tide-xcode help design` names what is still drawn and not read.
