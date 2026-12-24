# 0156 · A text a renderer draws is a text

Accepted 2026-12-24, Claude for Felix, after the QA trial of 0.1.227 (Bhattha, in Punjabi), whose 408 texts drawn by a `TextRenderer` read as images: their headings were lost, and `contrast`, `truncated` and `overlap` judged none of them. It narrows [ADR 0053](0053-a-picture-in-a-control.md).

## Decision

A `Text` drawn by a `TextRenderer` stays a `text`, its heading kept, and is judged as any other. SwiftUI draws it in a layer of the kind a `Canvas` has; it is told from a picture by its page, which sets words and paints nothing else.

Its color, its cut and its overlaps are read where those words are drawn, not in its frame, which takes in the renderer's `displayPadding` and the lines beside it.

A drawing no text element stands on stays a picture unread: reading one took 2 to 4 ms, and a quilt has a hundred.

## Rejected

A finding that the text lost its role, with a mend. It had not: SwiftUI tells VoiceOver a static text or a heading there (macOS 27.3), and the host made it an image. `.accessibilityRepresentation` and the traits changed nothing in the capture.

The label's words compared with those drawn: joined Arabic letters do not read back as they are said.

## Limits

A renderer that draws more than the words, as a highlight behind them, still makes its text an `image`. A control's label so drawn is a picture, its color counted `unjudged`.
