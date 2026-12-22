# 0065 · A sample per locale

Accepted 2026-12-17, Claude for Felix, after six QA logs (0.1.76 to 0.1.86) saw a second locale's captures show the starter's English content under translated labels, a Czech sourdough diary in English, Malayalam labels round English text. Those captures tested none of the locale's real titles, wraps or scripts.

## Decision

The sample's words live in a second string catalog, `Sample.xcstrings`, keyed by their source words, which `Sample.swift` looks up by `SampleLocale.words`. It is merged as the string catalog is: a locale the manifest adds gets each text in its source words, `needs_review`, and `untranslated` counts them as `samples`. Each is to be written as a person of that locale writes it, never translated word for word.

A host builds each scenario in its variant's locale: `ModuleRequest.locale`, read by `Module` into the task-local `SampleLocale.current` while it reads `P.scenarios`, which the starter declares computed. The IDs, steps and expectations are the same in every locale; the typed text of `add-item` and `edit-item` is the locale's. A recorded flow types its own text and finds controls by ID, so it replays as before.

`check` answers `samples`: per locale, the keys still to write, or `one_language` when no source looks a sample up, as in a project upgraded from an older starter, whose own `Sample.swift` is kept.

Amended 2026-12-22, after a Rusyn capture drew the day a reducer looked up as "Sunday": the locale holds only while the scenarios are built, so a word the reducer needs is kept in the fixtures. `evidence` marks a sample text drawn in the source's words, though its entry in the capture's locale has others, `passed_over`, and `localized` names it.

## Rejected

- A `Sample` value per locale, chosen by a `scenarios(in:)` requirement: an upgrade that rewrites the starter's `Scenarios.swift` beside a project's own `Sample.swift` would not compile.
- Running a scenario's steps in its locale too: its captures would read right while the app, whose reducer runs outside any scenario, kept the source's words.
- Localizing the item's title as it is drawn: it is the user's text, and the semantics would keep the source's words.
- A Swift file per locale: no tool could tell which locale lacks what.

## Limits

A session's run keeps the words it was started in when its variant changes; reopen the scenario to see another locale's.
