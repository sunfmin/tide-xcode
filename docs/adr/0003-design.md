# 0003 · Design guidance with explicit evidence

Accepted 2026-12-13. Felix, control design session, “你再调一下 Apple Design Guideline 之类的苹果文档，看能从里面收集到多少设计相关的原则和标准。” He accepted the review policy with “全部按推荐。”

## Guidance

[The design catalog](../../design/apple.jsonl) contains our paraphrases and proposed checks. Each line identifies the audience, topic, platform, source kind, method, guidance, verification, source URL and section. Trace changes back to the linked Apple source. Distinguish design advice, App Review requirements and technical constraints. Recheck the applicable source for each platform and release.

Reproduce the initial counts with `jq -s '[length, (map(.url | split("#")[0]) | unique | length)]' design/apple.jsonl`. The initial survey contains 142 entries from 52 pages. Expose applicable entries through offline `help design` from this source. Keep IDs stable as the catalog evolves.

## Review

Define an app-specific native design system before building screens. Reuse semantic colors, typography, spacing, controls, accessibility behavior and motion from a single set of tokens. Exercise size, text scale, light and dark appearances, localization and state changes.

Run an independent fresh AI review for every UI change. Include the relevant guidance, context and captures. Classify a deterministic violation of a mandatory rule as **Error** and block it. A **Warning** requires correction or an explanation. A **Review** item requires judgment and evidence. The catalog's method describes how to gather evidence. It conveys no severity on its own. Human approval of core flows remains separate under ADR 0005.
