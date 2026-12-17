# 0069 · The starter names its fields; no rule judges a field's name

Accepted 2026-12-18, Claude for Felix. Nine QA trials (docs/qa/v0.1.43 to v0.1.88) name one fault on iPhone and iPad: a text field shows only its prompt. Once a value is typed, nothing says what the field holds, and an empty field's prompt reads as a value given. Every app kept the starter's own detail form, whose title field did the same.

## Decision

On iOS and iPadOS the starter names each text field where its name stays once a value is typed. The detail's title field sits in a section whose header is `Title`, as the Mac's grouped form shows the name beside the field. A capability screen's field has its name over it in a caption and no prompt, which would say the name twice. The Mac keeps its forms as they were. The reviewer still weighs a field's name as a question (`help design`); no rule judges it.

## Measured

A rule was tried over the 182 kept evidence files (57 apps with a finding; iOS and iPadOS): a wholly visible `text_field`, outside a bar, warns when no visible `text` is in its row or ends within 32 pt above it, overlapping it, and no `button` is in its row. Its 222 distinct findings (app, screen, state, field):

| mark | findings | apps | cause |
|---|---|---|---|
| true | 116 | 52 | the starter's title field, a prompt alone |
| true | 14 | 5 | an app's field, a prompt alone |
| false | 77 | 5 | a name drawn over the field, hidden from accessibility |
| unsure | 9 | 1 | an inline add row at a list's foot |
| unsure | 6 | 1 | a sheet's fields beside the screen under it, ids shared |

77 false of 207 marked is 37%. Calico's three trials and Upkeep's two draw a caption over each field and hide it with `.accessibilityHidden(true)`, so VoiceOver does not read the name twice. The evidence holds what accessibility reads, so the name is not in it. On macOS there are 142 more, unmarked. They mix both kinds: Calico's names over its fields are missing from the evidence there too, while Prahar's name field truly has none.

## Rejected

Taking empty room above a field inside its row box (30 pt or more) as a drawn name. That leaves no false finding, but it is fitted to the one way the false findings were made, and it excuses any field in a padded box.
