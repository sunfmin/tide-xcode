# 0099 · A fix is confirmed on a draft, and no reviewer is asked past a rule's error

Accepted 2026-12-20, Claude for Felix, from the QA trials of 0.1.149 to 0.1.161. Each revision cost one full chain, about 250 s: every scenario in every variant (288 captures, 129 to 137 s), then a fresh reviewer (104 to 153 s). One app spent three chains, about 800 s, on one stamp whose word broke at the large sizes. In 11 trials about 950 s of reviewer time went to requests whose rules already held errors. It amends [ADR 0008](0008-review-workflow.md) and [ADR 0042](0042-partial-evidence.md).

## Decision

`evidence --scenario --variant` draws those scenarios in those variants alone, and answers what the rules find on them. A variant is named as a capture's id names it, so a finding's `captures` say what to pass. Only the hosts and simulators of the platforms named start.

What it draws is a **draft**: a file of a kind of its own, `tide-xcode.evidence-draft`, in `.build/tide/evidence.draft/`. `review` reads evidence, so it refuses a draft as it refuses any other kind, and a copy of one is as much a draft. The whole and the partial evidence stay as they were.

`review run` starts no reviewer while its request holds an error a rule found. It refuses with `rule_errors`, exit 20, a fault for each, its fix naming the draft that confirms it. `review check` reads that refusal, saved in the record's place, as no record.

## Rejected

- A `draft` field in the evidence, refused by `review`: each reader of evidence would have to remember to ask.
- Judging `coverage` on a draft: it would name every variant left out on purpose.
- Holding the reviewer back on open warnings too: a warning may be explained, and the explanation is often the reviewer's finding to weigh.

## Limits

`spacing` holds a gap against every variant of the screen, so on a draft it may name one the whole evidence does not.
