# 0113 · `help design` is the workflow; its fine points are topics

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.174. `help design` had grown to 139 KB: Claude Code's Read cut it at line 396 of 470, and a newcomer building one iPhone and iPad collection read past four fifths of it (the Mac's Table cells, a conversation's docked field, iPhone Duo's bars) to find the workflow. The trial of 0.1.173 named the same friction, and its skipped section cost a revision.

## Decision

`help design`, the topic `--help` sends a newcomer to before the first screen, holds the whole workflow, under 40 KB, read in one go: the catalog, the design plan, the design system, evidence, the severities and the review's steps. What a step needs only now and then is a topic of its own, which the workflow names where it needs it:

- `taste`: the catalog's taste entries by platform, their basis and sources.
- `layout`: a chart and its list, an opened item, the wide layout (`wide`, the Mac's Close, `Fit`) and iPhone Duo.
- `captures`: the evidence element by element, a long screen, a map, what a Mac screen presents.
- `rules`: every rule's conditions.
- `scripts`: the scripts the system's text styles do not suit ([ADR 0121](0121-a-script-of-one-face-is-told-apart-by-size.md)).
- `verdicts`: a finding across reviews, the owner's critiques, a reviewer program.

Every finding a rule makes ends its `fix` with the topic and the rule, `(the rule: `tide-xcode help rules`, `<code>`)`, written once in `Rule::finding`, so a finding leads to its fine points.

## Rejected

One topic per workflow step with `help design` an index: the workflow would no longer be read whole in one page. Trimming the rules' text: every condition stays true, and a finding names it.
