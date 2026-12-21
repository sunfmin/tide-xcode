# 0121 · A script of one face is told apart by size

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.187 (Azetta, iPhone and iPad, `en` and `zgh`). The design system sets its hierarchy by size and weight, and the system draws Tifinagh's bold as its regular: a bold title and its rows had strokes of one thickness, and the evidence said `bold`. It amends [ADR 0039](0039-text-as-drawn.md), whose `weight` was the view's, and [ADR 0113](0113-help-design-is-the-workflow-its-fine-points-are-topics.md), whose `rules` held the scripts.

## Decision

An element's `weight` is `regular` where every letter it draws is in the face the system draws that letter in at regular, whatever weight its view asks. A text of which some letters have the bold keeps its view's, as does one in a font the app names that has it.

`help scripts` is the topic on scripts the system's text styles do not suit: the one that reads small, out of `help rules`, and those drawn in one weight, with the command that reads them and `HeadingSized`, which draws a heading one text style larger in a locale of one.

## Measured

macOS, iOS and iPadOS 27.3, each script a locale of the system is written in, the face Core Text takes for a letter of it at regular and bold: 18 of 47 have one face on all three, and Tibetan on the Mac alone (Kokonor), iOS drawing it in Kailasa and Kailasa-Bold.

## Rejected

A rule on headings of one weight and size: `weight` as drawn lets the reviewer read the fact, and one trial shows no threshold. The starter drawing its headings larger: a project of no such locale would carry the table. A field beside `weight` for the weight asked: no rule or reviewer needs it, and `contrast` would go on asking 3:1, a bold's, of words drawn in none.
