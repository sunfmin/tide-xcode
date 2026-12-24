# 0149 · What a person wrote is drawn in the face of the app's language

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.223 (an app in `en` and `nan-Hant`). Chinese, Japanese and Korean share characters each draws its own way. A `Text` of the string catalog carries its language, `Text(verbatim:)` none, so a sample's "，。" stood low at the left of their squares beside the catalog's, centred: the reviewer read two fonts (AD-028).

## Decision

The starter's root ends `.typesetInItsLocale()`, a modifier of `TideScene`: in a locale whose language draws a script it shares its own way, SwiftUI's `typesettingLanguage` is the view's locale's language. A sheet inherits it. In any other locale nothing is said, and the person's own languages choose the face.

The language is said whole in its code: `pa-PK` as the code, not `pa` with a region beside it. SwiftUI hands the language to UIKit as a trait, which keeps the code alone, and a `List`'s row and a bar's title are drawn from that trait. The host gives its window's trait the same way.

Those languages are the ones the system's fonts draw apart, not a choice: Chinese, Japanese and Korean; those written in Nastaliq (Urdu, Kashmiri, Punjabi in Pakistan); Bashkir, Bulgarian, Serbian and Yakut in Cyrillic; Marathi. A test compares them with every locale the system has, and is red when an update adds or drops one.

`help scripts` says why, and the line an app that already exists adds. The modifier is in `TideScene`, not in the starter's screens, so that an `upgrade` brings it to an app that edited them.

## Measured

macOS 27.3, "骨直，。" at 40 pt by `ImageRenderer`, in 14 locales. With the locale's language said, the verbatim text's pixels are the catalog's in every one; without it, in `zh-Hans`, `zh-Hant`, `zh-HK`, `ko` and `nan-Hant` they are not. An iPad's simulator answers the same for those five, and for `ja`.

In a hosted screen (iOS 27.3 simulator), the locale's language said as it is comes back from the trait as `pa-Guru-IN` for `pa-Aran` and `zh-Hans-CN` for `zh-Hant` and `zh-HK`: the row and the title are drawn in that face, and only a view outside them in its own. `ur` and `ks` come back whole, their code having one script. Said whole in the code, each comes back whole, and the bare view's pixels do not change.

Every available locale's own letters, 339 languages and scripts, on macOS and in the iOS 27.3 simulator: without the language said, those above differ and no other does. Persian, Arabic, Sorani and Punjabi in `pa-Arab` do not.

## Rejected

`zh-Hant-TW` said for `nan-Hant`, which the system has no face of its own for: on the Mac the catalog's words keep their language's face, and the two differ again.

The language said in every locale: in `en` it changes the face of Chinese characters from the one the person's languages choose, and a Japanese reader of an English app would lose theirs.

The host saying it for each variant: the capture would be mended and the app not, where its process's language is one the system has no face for.
