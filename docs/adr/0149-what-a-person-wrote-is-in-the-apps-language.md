# 0149 · What a person wrote is drawn in the face of the app's language

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.223 (an app in `en` and `nan-Hant`). Chinese, Japanese and Korean share characters each draws its own way. A `Text` of the string catalog carries its language, `Text(verbatim:)` none, so a sample's "，。" stood low at the left of their squares beside the catalog's, centred: the reviewer read two fonts (AD-028).

## Decision

The starter's root ends `.typesetInItsLocale()`, a modifier of `TideScene`: in a locale written in Chinese characters, Japanese or Korean, SwiftUI's `typesettingLanguage` is the view's locale's language. A sheet inherits it. In a locale of any other script nothing is said, and the person's own languages choose the face.

`help scripts` says why, and the line an app that already exists adds. The modifier is in `TideScene`, not in the starter's screens, so that an `upgrade` brings it to an app that edited them.

## Measured

macOS 27.3, "骨直，。" at 40 pt by `ImageRenderer`, in 14 locales. With the locale's language said, the verbatim text's pixels are the catalog's in every one; without it, in `zh-Hans`, `zh-Hant`, `zh-HK`, `ko` and `nan-Hant` they are not. An iPad's simulator answers the same for those five, and for `ja`.

## Rejected

`zh-Hant-TW` said for `nan-Hant`, which the system has no face of its own for: on the Mac the catalog's words keep their language's face, and the two differ again.

The language said in every locale: in `en` it changes the face of Chinese characters from the one the person's languages choose, and a Japanese reader of an English app would lose theirs.

The host saying it for each variant: the capture would be mended and the app not, where its process's language is one the system has no face for.
