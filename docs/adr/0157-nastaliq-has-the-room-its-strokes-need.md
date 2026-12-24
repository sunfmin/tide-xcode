# 0157 · Nastaliq has the room its strokes need

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.227 (an app in `en` and `pa-Aran`): 10 of its first review's 13 warnings were strokes cut flat at a text's box, or drawn over a button's edge or the next line. It extends [ADR 0149](0149-what-a-person-wrote-is-in-the-apps-language.md).

## Decision

In a locale read in Nastaliq `.typesetInItsLocale()` gives each line 1.2 times the system's height, all of it above the words, and room under them, so that their strokes are in the text's own box. Under them it is 5 pt at the iPhone's body size and 3 pt on the Mac, scaled with Dynamic Type.

The titles UIKit draws have the same line, by the appearance of the bars whose typesetting language is that one. One longer than its line ends in an ellipsis, as in any script. No app names a factor, and no other script's layout changes.

## Measured

macOS and iOS 27.3, in em. A text style's line in Urdu reaches 1.23 above the baseline and 0.40 under it. The 2414 Urdu words of macOS's own strings, laid out in the system font:

| | 99% | 99.9% | most |
|---|---|---|---|
| above, regular | 1.29 | 1.49 | 1.54 |
| above, bold | 1.38 | 1.59 | 1.70 |
| under, regular | 0.52 | 0.63 | 0.63 |
| under, bold | 0.56 | 0.69 | 0.69 |

With the room a line reaches 1.56 above, and at body size 0.63 under on the Mac and 0.69 on the iPhone.

## Rejected

`.lineHeight(.multiple(factor:))`, the public way: it puts the line's top 1.0 em over the baseline, lower than the system's, so a tall stroke is cut more, and it replaces the room above.

A `TextRenderer` with padding, as the trial's app had: it draws the strokes past the text's box and gives the box no room, so a button's edge and the next text still meet them, and a control's label so drawn is judged by no rule of color ([ADR 0156](0156-a-text-a-renderer-draws-is-a-text.md)).

`.baselineOffset` for the room above: it is in points, not in proportion, and a symbol beside the words then stands higher than they do by all of it.

## Limits

`_lineHeightMultiple`, SwiftUI's environment value for the line, is public with an underscore since iOS 14: an SDK that drops it stops the build here.

The room under the words is `.baselineOffset`'s, so a symbol beside them stands 3 to 5 pt lower than they do. In a bold title a tail as in کم ends a few points under its box, and a `.system(size:)` font's line, 1.18 em, holds less above.

A Mac window's title keeps the system's line ([ADR 0151](0151-a-mac-title-has-its-languages-line.md)).
