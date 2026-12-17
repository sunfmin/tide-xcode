# 0046 · Words that do not fit their width are one mark, `truncated`

Accepted 2026-12-16, Claude for Felix, after a trial where only the independent reviewer saw a Form's label cut ("Κατασκευασ…"). It takes over what [ADR 0035](0035-form-rows-as-drawn.md) said of cut words.

## Decision

On iOS and iPadOS an element whose words do not fit its width is `truncated`. One mark and one rule serve every case, as each is corrected by width:

- a menu `Picker` whose value's label needs more width than it has ("Ev…hs");
- a text broken inside a word ("La/st/do/ne"), or any of the texts a button's, a link's or a toggle's label joins (a grid cell's name and its cadence, whose Kannada names, broken mid-word, the reviewer alone saw in a 2026-12-17 QA trial), each judged in the control's width: two lines or more, with a piece no line may break inside wider than its frame;
- a text of one line whose label's words, in the fonts it names, are wider than its frame, where the frame's pixels show an ellipsis;
- a field of a vertical axis held to one line its value is wider than. iOS draws no mark there, and the words and the width are UIKit's own;
- a bar's title, large or inline, and an empty field's one-line prompt, whose words are wider than the label UIKit draws them in, where the pixels show an ellipsis in it.

Rejected for a text of one line: the width alone. It also marks a text drawn whole whose `accessibilityLabel` is longer than what it draws, or one tracked, scaled, of a narrower width, or holding a symbol. Nothing SwiftUI answers tells these from a cut. Nor for a title or a prompt, though UIKit's label says its words and width: iOS tightens a large title by up to 7 pt in 391, and shrinks the prompt of a field of one line, to about a third at `accessibility3`, before it cuts either.

A field of one line is not marked: whatever its width, a value may be longer, and it scrolls as it is edited.

On macOS, where a `List` row sets each text to one line but one given `.lineLimit(nil)` (a wear line cut in a 2026-12-17 trial, which only the reviewer saw), a text of one line is judged as on iOS; and a row's one element, its texts combined, is cut where a line it draws ends in an ellipsis its label does not hold: macOS names one font for such a label, so nothing is measured. On a selected row's accent smoothing joins the dots, so they are read at half their ink's contrast too, and their ink-weighted middles compared.

## Limits

Fonts are read from the accessibility label's own names: a text whose font is unnamed is not judged. Nor is any other cut (the last of several lines, a control's label cut short on one line), nor on macOS one outside a list row's own element or a text of one line. A `Stepper`'s label is not read: iOS draws its texts in no view and gives them no element, only its halves' label holds their words, so neither their font nor their width is known. A text alone in its Form row has the row's frame, so its cut is not seen.

Measured on iOS 27.2 and macOS 27.2.
