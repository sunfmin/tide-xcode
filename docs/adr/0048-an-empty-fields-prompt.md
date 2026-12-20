# 0048 · An empty field's prompt is judged as its text, on iOS and iPadOS

Accepted 2026-12-16, Claude for Felix, after a trial whose stock prompts, at 1.7:1 in light and 2.5:1 in dark, drew no finding. It extends [ADR 0039](0039-text-as-drawn.md).

## Decision

The iOS host reads an empty field's `prompt`, apart from its `text`, with the color and font it is drawn in, and `contrast` judges it: it is often the field's only visible name, and a `foregroundStyle` corrects it. One whose color the pixels do not tell is counted unjudged.

Its color is read inside the label UIKit draws it in, beside the caret: the field's border and the caret's tint would pass for it.

`localized` judges its words: one in the source language, where the locale lacks the string or has it in others, is an error. A prompt is always the app's own words, so it needs no telling from what a user typed.

A Mac's prompt is not read. macOS draws it at about 3.9:1, and one the app colors leaves the caret's side of the field, so an error there would have no good correction.

## Limits

Measured on iOS 27.2 on SwiftUI's two fields, of one line and of a vertical axis. A field that draws its prompt in no label directly inside it has none read, and is neither judged nor counted.
