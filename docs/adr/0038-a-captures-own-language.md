# 0038 · A capture is of an app in its variant's language

Accepted 2026-12-16. Claude, for Felix, from the upkeep trial of 0.1.47: an Urdu capture drew its titles and picker values in the Arabic system face and its back button as "Back", as the host's process is English. It amends [ADR 0021](0021-captures.md).

## Decision

The system's own words ("Back", "Search", a date picker's accessibility name) and the typeface of what UIKit and AppKit draw follow the variant's language, as the layout direction does. The host answers the system's string lookups in that language, gives iOS's window its typesetting language and its bars' titles that language on their words, and gives a Mac window's fields a font that falls back by it. The typeface is given only where the language has one other than the process's, so English and Arabic keep theirs.

## Why not a process per language

Launched with `-AppleLanguages`, a process would be exact. But `serve` holds sessions of several languages in one, and the frame it shows must be the capture's byte for byte ([ADR 0021](0021-captures.md)). Turning the process's language while it runs does not do: a system font keeps the face it first fell back to, so a frame would depend on what was drawn before it.

## Measured

macOS and iOS 27.2, 2026-12-16, a probe launched in Urdu: iOS draws a large title, a picker's and a date picker's value in Nastaliq, and names the back button "پیچھے". The Mac draws a window's title and a field's prompt in it.

iOS 27.3: by the typesetting language alone a bar's title was in Noto Nastaliq, گیا کام 68 pt wide at the large size and its first گ cut flat at the side, where an app run in Urdu has DecoType's, 80 pt wide and whole. With the language on the words the title is the app's.

## Limits

Each capture lists what stays. A formatted date SwiftUI draws is in the process's typeface, and so may be an iOS toolbar button's text; a symbol's own accessibility name is in the host's language.
