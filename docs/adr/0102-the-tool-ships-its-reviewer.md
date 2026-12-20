# 0102 · The tool ships its reviewer

Accepted 2026-12-20, Claude for Felix, from his issue on 0.1.161 and his addition of agy to it. With `TIDE_XCODE_REVIEWER` unset, `review run` refused: a first user had to write a program that starts an agent before any change could pass. Every QA trial set the variable to a script of this repository, so none met it.

It extends [ADR 0008](0008-review-workflow.md): the review stays independent, fresh and the tool's to record. Nothing there needs the reviewer to be absent by default.

## Decision

The binary carries a reviewer, `service/reviewer.sh`. With `TIDE_XCODE_REVIEWER` unset, it starts a fresh `claude -p`, `codex exec` or `agy -p` per request: of those on `PATH`, the one `stablehand pick` picks, through `stablehand run`; without stablehand, or when it picks none, the first in that order on its own login. `TIDE_XCODE_REVIEWER_ENGINE` names one to use. `TIDE_XCODE_REVIEWER` still replaces it whole. With no engine, `reviewer_unavailable` names those looked for. `doctor` and the review record name the reviewer.

`tide-xcode reviewer` puts one question to the same reviewer, so a plan's concepts are judged by it too ([ADR 0089](0089-concepts-are-equal-and-judged-by-another.md)). It records nothing.

The agent may read, and write only in a scratch directory that is its working directory, so the project's own agent instructions do not reach it. claude and codex are held to that by their sandboxes. agy is refused every command and write: on 2026-12-20 its `--sandbox` let a command write in `$HOME`, with `proceed-in-sandbox` too, and those rules did not.

Amended 2026-12-21 by [ADR 0103](0103-a-first-review-of-hundreds-of-captures-finishes.md): claude was refused writes in its scratch directory too; it now has them, there alone.

## Rejected

The script installed by the formula, beside the binary: the binary would have to find it, and a build from source would lack it.

`bypassPermissions`, as the trials' script had: every user would run an unattended agent with all permissions, on text the app's author wrote.

## Limits

An agent's own user-wide instructions (`~/.claude/CLAUDE.md`) still reach it. agy makes no montages of the captures: it reads each.
