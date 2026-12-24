# 0161 · A capture is drawn by an app started in its language

Accepted 2026-12-24, Claude for Felix, from kept trials in Hindi, Khmer and six more languages: their captures had lines 9 to 31 % lower than the app a person opens. It extends [ADR 0151](0151-a-mac-title-has-its-languages-line.md) to every text, and amends [ADR 0030](0030-mac-captures-in-their-own-process.md) and [ADR 0074](0074-simulators-from-simhangar.md).

## Decision

`captures` and `screenshots`, on either host, draw a variant whose language gives a text style another line than the host's process in an app started in that language, by `-AppleLanguages`. The languages the process has already come after it, and choose the face of what several languages share.

A language whose line is the process's is drawn in that process, as before, so none of its pixels change: Hebrew, Russian, Chinese and Japanese beside English.

A run starts the app once for each such language of a device class, and draws all its captures before the next. The manifest lists them in the order it did.

`serve`, which holds sessions of several languages side by side in one app, and a device's app are not started again: their captures say in `approximations` that a text has the host's line.

## Measured

macOS and iOS 27.3, the body style's line in points:

| Language | Mac: English process, own | iPhone: English process, own |
|---|---|---|
| Arabic, Vietnamese | 16, 17.5 | 20.3, 22.3 |
| Hindi | 16, 18.5 | 20.3, 24.3 |
| Khmer | 16, 21 | 20.3, 27.3 |
| Hebrew | 16, 16 | 20.3, 20.3 |

A `.system(size:)` font has one line in every language, and so has a Mac text given no font.

## Rejected

SwiftUI's `typesettingLanguage` said around the variant, and on iOS the window's trait: they give the line to a `Text(verbatim:)` alone. A text of the string catalog, a date and a number carry a language of their own and keep the process's line, in both. It also spaces Chinese punctuation otherwise than the launched app does.

The process's language changed as it runs, with the notice macOS gives: AppKit's fonts follow, and SwiftUI keeps each font it has resolved.

## Limits

Which languages differ is asked of macOS's fonts, for the iOS host too.
