# 0097 · A row's line limit is no cut, and a broken word is keyed apart

Accepted 2026-12-20, Claude for Felix, from the QA trial of 0.1.147 (Xalca, iPad and Mac). `help screens` draws a thread's row as its name over the last turn in one or two grey lines; Xalca's, `Text(last.text).lineLimit(2)`, raised `truncated` on every row of every scenario showing the sidebar: 48 keys, each explained by hand.

One of those keys, `truncated:list/list-loaded#item-6`, also carried the name "İsm-/ayılova" broken inside its word at accessibility3, which the preview's explanation cleared unseen. It extends [ADR 0046](0046-words-that-do-not-fit.md) and [ADR 0077](0077-an-ellipsis-is-read-in-whole-lines.md).

## Decision

A text an element draws on several lines under another of its texts (a row's secondary line, the last turn under the name) is held there by its line limit: the ellipsis on its last line is not read, on iOS, iPadOS or macOS, as the last of several lines of a text alone already was not. One on its one line, or on a line above its last, still is; so is one in a text alone in its element, a bubble's turn cut short.

The evidence marks a word broken inside apart from a cut: `broken`, beside `truncated`. The rule stays one, `truncated`, and keys a broken word by the element and `:broken` (`truncated:list/list-loaded#item-6:broken`), so an explanation of an element's cut never clears a word broken in it, nor the reverse.

## Rejected

Any text's last line, alone in its element too: a bubble's turn cut by a line limit is a fault `truncated` caught (Ata v1). A rule of its own for a broken word: ADR 0046 keeps every misfit of width one rule, corrected one way. A line limit of one on a row's secondary line: a wear line cut short loses its numbers, so `help screens` gives the last turn two lines.

## Limits

Explanations an app wrote for a broken word under the element's key now name no finding, and the word raises under its `:broken` key. Lines are read from the text's pixels: a run half as tall as the tallest or less is no line.
