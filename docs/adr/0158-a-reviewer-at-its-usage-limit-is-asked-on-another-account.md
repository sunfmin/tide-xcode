# 0158 · A reviewer at its usage limit is asked on another account

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.229. A drawing call ran for minutes, its account met its usage limit, and the refusal said to put an engine on `PATH`. The same command, run again, was answered on another account.

It extends [ADR 0102](0102-the-tool-ships-its-reviewer.md).

## Decision

A built-in reviewer whose account met its usage limit is asked once more, fresh, on the account stablehand picks next, and stderr says so. `review run`'s calls go the same way.

`stablehand run` books no limit, so the tool does (`stablehand limit`), unless the books hold one for that account, which may say when it lifts. Without it, the next pick may be the same account.

With no account left, or the second at its limit too, `reviewer_unavailable` says it is a usage limit, quotes the engine on when it lifts, and gives stablehand's time where it has one. The engine's own default login is not tried then.

The limit is read off the engine's words, as no exit code tells it: a line of claude's or codex's "You've hit your … limit" or agy's "quota reached", alone on stdout or among the last on stderr, and no JSON object.

A comparison left at a limit is unanswered, as one answered no preference is, so the verdict and the rest are kept. A record names each reviewer that answered.

## Rejected

Asking until an account answers: each try may take minutes before its limit.

Reading the reset time out of the engine's words, to book it: they give a wall-clock time in a named zone, and a wrong one would bar an account that has room. Unbooked, the limit holds until stablehand's next reading.
