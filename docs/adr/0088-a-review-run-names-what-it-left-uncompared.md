# 0088 · `review run` names the comparisons it left unanswered, and `--last` asks only them

Accepted 2026-12-18, Claude for Felix, from the QA trial of 0.1.107 (app Vedi, iPhone and iPad): the reviewer printed nothing on 15 of 80 comparisons, asked and asked again 4 s apart, and `review run` exited 0 with a record that lacked them. Only `review check` said so, after a clean review, and the fix it named, `review run` again, asked the verdict and all 80 once more, about 75 s of reviewer time.

## Decision

A comparison answered no preference twice is asked twice more after the rest are answered, when a reviewer that answered nothing for a while may answer again. One still unanswered is left out of the record and named in its `uncompared`, `{"comparison", "capture", "order"}`, sealed with the rest; `review run` names each on stderr and exits 20, the record on stdout as ever.

`review run --last <record>` on the request that record answers, its verdict examined every capture of scope and it lacks comparisons, asks only those: the verdict, findings, notes and every answer stand, and the record is sealed again with the new answers. On any other `--last`, a complete record of the same request among them, the review is done anew, as before.

Amended 2026-12-21 by [ADR 0103](0103-a-first-review-of-hundreds-of-captures-finishes.md): a record whose verdict left captures unexamined is completed the same way, not reviewed anew.

## Rejected

A whole run again, as `review check` said before: it pays for the verdict and every comparison to complete a few.

Refusing in place of the record: the answers given would be lost, and a rerun could not ask only what is missing.
