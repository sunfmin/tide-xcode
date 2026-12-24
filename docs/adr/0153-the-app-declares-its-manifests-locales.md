# 0153 · The app declares its manifest's locales

Accepted 2026-12-24, Claude for Felix. A Mac app whose catalog had Urdu showed its English to a person in Urdu, while its captures showed the Urdu. The strings lie in the package's bundle, and the system chooses an app's language from the app's own bundle, which offered `en` alone.

## Decision

tide-xcode writes `App/Info.plist`, `CFBundleLocalizations` with each of the manifest's locales, and every app target names it as its `INFOPLIST_FILE`. Xcode merges into it what it generates from the settings. The file is tide-xcode's until edited, so `upgrade` brings it to an existing project, and rewrites it when the manifest's locales change.

The capture keeps running right to left in a right-to-left locale, and on a Mac its approximations say what turns the app's window: `AppleTextDirection`.

## Measured

macOS 27.3, an app in `en`, `ur` and `ar`, Debug and Release, launched `-AppleLanguages "(ur)"`, then `"(ar)"`:

| | language | window |
|---|---|---|
| no `CFBundleLocalizations` | `en` | left to right |
| with it | `ur`, `ar` | left to right |
| with it and `-AppleTextDirection YES` | `ur`, `ar` | right to left, as the capture |

- `AppleTextDirection` turns no app that runs in `en`. AppKit being translated in `ar` and not in `ur` makes no difference.
- `IntlPreferences`, the framework of Language & Region, names `AppleTextDirection` beside `AppleLanguages` where it sets the Mac's language (`setSystemLanguages:locale:isRightToLeft:…`) and one app's (`_setPreferredLanguage:forBundleID:`). This is read from its code: no Mac was set to either language.
- An iPhone's simulator runs the app right to left in both by the language alone.

## Rejected

- A build setting: Xcode has none for `CFBundleLocalizations`.
- XcodeGen's `info`, which writes the file itself: it adds a version of its own, `1.0`, over the manifest's, and overwrites an `App/Info.plist` the owner made.
- An `.lproj` of the app's per locale: the same answer from more files.
- The app setting `AppleTextDirection` itself: the system sets it for each person who needs it.
