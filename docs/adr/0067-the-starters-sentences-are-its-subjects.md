# 0067 · The starter's sentences are its subject's, measured on the trials

Accepted 2026-12-18, Claude for Felix. The trials' logs name the tells of an AI-made app that recur ("Wrong, the app's", docs/qa/v0.1.39 to v0.1.90). A tell becomes a rule only where the kept evidence judges it with no list of exceptions and few false findings. Otherwise it is a sentence of `help design`, or a question the reviewer weighs (a taste entry's `question`).

## Decision

`starter_words` warns on a visible text that is, whole, a sentence of the starter's string catalog, in any locale the catalog has. That covers the failed state's server and the unselected pane's to-do. A sentence ends in a full stop, a question or exclamation mark, or an ellipsis. The starter's labels (`Undo`, `Try Again`) are not judged. `@project.starter_sentences` reads them from the template the binary carries, so the catalog stays their one home.

## Measured

`uv run scripts/spacing-marks.py <binary> --rule starter_words` runs over the 182 kept evidence files (79 app directories; iOS, iPadOS, macOS) and scores against `fixtures/starter_words/marks.json`. Result: 71 true, 0 false. 183 more are in the bare starters' own evidence, marked unsure: a to-do list's words are its own.

Rejected as rules, measured over the same set:

- Small print explaining a mark: a text below 85% of body size that ends a sentence. True in 5 apps, false in 1 (a Form footer explaining a field), about 15% false. A footer's container hugs its text in both cases.
- Overlapping text: the hosts give a bar's title and subtitle one frame.
- Tiny text: none below 11 pt (10 on the Mac) in any capture.
- A bare wide window: whether a short list should fill the room depends on its content.
