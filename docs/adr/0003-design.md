# 0003 · Design guidance with explicit evidence

Accepted 2026-12-13. Felix, control design session, “你再调一下 Apple Design Guideline 之类的苹果文档，看能从里面收集到多少设计相关的原则和标准。” He accepted the review policy with “全部按推荐。”

## Guidance

[The design catalog](../../design/apple.jsonl) contains our paraphrases and proposed checks. Each line identifies the audience, topic, platform, source kind, method, guidance, verification, source URL and section. Distinguish design advice, App Review requirements and technical constraints. Recheck the applicable source for each platform and release.

Reproduce the initial counts with `jq -s '[length, (map(.url | split("#")[0]) | unique | length)]' design/apple.jsonl`. The initial survey contains 142 entries from 52 pages. Expose applicable entries through offline `help design` from this source. Keep IDs stable.

## Review

Define an app-specific native design system before building screens. Reuse semantic colors, typography, spacing, controls, accessibility behavior and motion from a single set of tokens. Amended 2026-12-14: system colors allowed; targets per platform. Exercise size, text scale, light and dark appearances, localization and state changes.

Run an independent fresh AI review for every UI change. Taste in pairs: [0020](0020-pairwise-taste.md). Include the relevant guidance, context and captures. Classify a deterministic violation of a mandatory rule as **Error** and block it. A **Warning** requires correction or an explanation. A **Review** item requires judgment and evidence. The catalog's method describes how to gather evidence. It conveys no severity on its own. Human approval of core flows remains separate under ADR 0005.

## Taste

Amended 2026-12-13. Felix: “默认用 TIDE Xcode 做出来的东西就是有品位的。” Built into the tool, not installed as skills.

Taste is part of the catalog: entries of kind `taste` (`品味`), each naming its platforms (an iOS rule is not a Mac rule) and its basis (captures, code or judgement).

Sources, licences checked 2026-12-13: Impeccable's native layer (Apache-2.0) for iOS; bama's mac-design (MIT) for the Mac; Emil Kowalski's apple-design (MIT) for motion; Vercel's Web Interface Guidelines, arjitj2's swiftui-design-principles, gambadio's macos-golden-gate-design (MIT), in part.

Anthropic's frontend-design (Apache-2.0) gives only its process, restraint, copy and generated-default list; its distinctive-identity brief conflicts with platform conformance. [NOTICE](../../NOTICE) names each source and what was taken. Apple is paraphrased, never quoted; no Apple Design Resources, Mobbin or Apple app screenshots are bundled.

## Taste rules

2026-12-14: Warnings. No approvals yet; set on [todo-tide.json](../../fixtures/review/todo-tide.json) (trips; `r1` passes): >2 prominent or disabled; Mac 44 pt; field >600 pt or 80%; >80 chars/line; 2 full-width fills; card inset ≥1 pt; gaps ±0.5 pt off scale; edges 1–4 pt; >4 styles. Approvals retune.

Amended 2026-12-14 (tide-xcode#106): `primary_action` asks for a prominent action only on a form, a capture holding a text field, where it is the confirmation. A list's create button stays a plain bar `+` (AD-173). A choice drawn `selected` (a picker's chip) counts as no action.
