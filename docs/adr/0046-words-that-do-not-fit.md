# 0046 · Words that do not fit their width are one mark, `truncated`

Accepted 2026-12-16, Claude for Felix, after a trial where only the independent reviewer saw a Form's label cut ("Κατασκευασ…"). It takes over what [ADR 0035](0035-form-rows-as-drawn.md) said of cut words.

## Decision

On iOS and iPadOS an element whose words do not fit its width is `truncated`. One mark and one rule serve every case, as each is corrected by width:

- a menu `Picker` whose value's label needs more width than it has ("Ev…hs");
- a text broken inside a word ("La/st/do/ne"), or any of the texts the label of a button, a link, a toggle or a Mac's text joins (a grid cell's name and cadence), each judged in its width: two lines or more, with a piece no line may break inside wider than its frame or than its words are drawn ("Editar" drawn "Edita/r");
- a text of one line whose label's words, in the fonts it names, are wider than its frame, where its pixels show an ellipsis;
- a line a button's, a link's or a toggle's label draws, narrower than its widest text needs, that ends in an ellipsis the label lacks;
- a field of a vertical axis held to one line its value is wider than. iOS draws no mark there, and the words and the width are UIKit's own;
- a bar's title, large or inline, and an empty field's one-line prompt, whose words are wider than the label UIKit draws them in, where the pixels show an ellipsis.

A label a control says and does not draw (an icon-only button's sentence, a `Label`'s `.iconOnly` title) is never judged, as it is never drawn: iOS names its font as a drawn label's, so a control's texts are judged only where, each wrapped in its width, they fit its height, and where the canvas tells words are drawn, only one that draws some (not a swatch named "Amber").

Rejected for a text of one line: the width alone. It also marks a text drawn whole whose `accessibilityLabel` is longer than what it draws, or one tracked, scaled, of a narrower width, or holding a symbol. Nothing SwiftUI answers tells these from a cut. Nor for a title or a prompt, though UIKit's label says its words and width: iOS tightens a large title by up to 7 pt in 391, and shrinks the prompt of a field of one line, to about a third at `accessibility3`, before it cuts either.

A field of one line is not marked: its value may be longer, and scrolls as it is edited.

On macOS, where a `List` row sets each text not given `.lineLimit(nil)` to one line, such a text is judged as on iOS, and a row's one element, its texts combined, is cut where a line ends in an ellipsis its label lacks.

## Limits

Fonts are read from the accessibility label's names: a text whose font is unnamed is not judged. Nor is any other cut (the last of several lines), nor any other on macOS. A `Stepper`'s label is not read: iOS draws its texts in no view and gives them no element, only its halves' label holds their words, so neither their font nor their width is known. A text alone in its Form row has the row's frame, so its cut is not seen.

Measured on iOS and macOS 27.2.
