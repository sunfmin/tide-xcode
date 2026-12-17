# 0075 · A verdict signed in a group counts as one signed alone

Accepted 2026-12-18. Felix, offered on 2026-12-17 that he “look at each, decide each, then one press signs the group”, answered 「开」, and Moonlight 0.1.35 signs so. It amends [ADR 0014](0014-integration-boundary.md), whose check took one assertion over one statement: a verdict signed in a group counted for nothing, and every core flow stayed closed.

## The rule

A verdict's assertion is over its statement, or over the group one press signed: Moonlight's `verdict-group/1`, which names each member statement by its SHA-256. `moonlight verdicts --help` describes the form; tide-xcode keeps no second description. A member counts only when the signed group names its statement, and when all that ADR 0014 asks holds for it alone: the chain to the statement before it on its subject, `http://localhost`, the owner present and verified, the pinned key. What was signed must be a verdict group; the owner's sign-in, or any other text the passkey signed, is none.

A member edited or added is not named by the group, and one replayed breaks its chain: each counts for nothing, with the reason. The group's other members still count, since each is judged alone. A verdict signed alone counts as before.

## Evidence

`fixtures/verdict-group/verdicts.json` is what the installed `moonlight verdicts` answered after Moonlight's page took TodoTide's three screens and two flows, decided one by one, and signed them with one press of Chromium's virtual authenticator (`fixtures/verdict-group/make.mjs` makes it again). The service's tests judge it as it is and with each kind of forged member.
