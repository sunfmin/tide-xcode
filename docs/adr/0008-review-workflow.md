# 0008 · The tool records the independent review

Accepted 2026-12-13. Decided by the implementing agent for Felix, under ADR 0003 and his brief of that day: “Make independent fresh AI review part of the change workflow … Prevent the author simply asserting independent review. Handle unavailable reviewers explicitly.”

## Catalog and design system

Build the catalog into the binary from `design/apple.jsonl` at each build, so `guidance` and `help design` answer offline from that one file. Refuse a line with a malformed or repeated ID, a link outside Apple's developer site, or an unknown kind, method or platform. Declare a project's tokens in one design system file, check it with `tokens check` and generate SwiftUI from it. A design system with an error blocks screen review and Swift generation.

## Severity

Deterministic rules on host captures decide Errors and Warnings. A reviewer's verdict contains only Warnings and Review items. An explanation can resolve a Warning, but never an Error. A Warning missing from the next revision's evidence counts as corrected. Review items carry the reviewer's evidence for the owner; the tool does not judge them. What makes a reviewer's finding one or the other, and keeps it so from run to run: [ADR 0049](0049-a-fault-stands-on-its-picture.md).

## Reviewer

`review run` starts the program named by `TIDE_XCODE_REVIEWER` with only the request on stdin. Unset, it starts the tool's own ([ADR 0100](0100-the-tool-ships-its-reviewer.md)). It waits for that program, validates its verdict and writes the review record. No command accepts a verdict directly from the author. `review check` blocks a record that answers another request, was edited, leaves part of the scope unexamined or cites an unknown entry or capture. A missing, failed or unresponsive reviewer leaves the change blocked.

The reviewer reads the request sized for an agent's context: each capture's elements and the findings on it in a file it reads, the findings counted by rule. Inline, the 176 captures of a trial app on 2026-12-14 made a request of 2.6 MB, which `claude -p` refused as about 1.14M tokens, past its limit of 1M.

The scope contains each capture added since the base evidence or whose digest changed, unless its picture is the base's version ([ADR 0037](0037-one-level-is-one-version.md)). Request and record digests are FNV-1a values. They detect changed content but do not authenticate it. A record forged with a recomputed digest is indistinguishable without a signing key, which the project does not hold.
