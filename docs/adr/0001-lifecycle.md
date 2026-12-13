# 0001 · One independent CLI for the whole app lifecycle

Accepted 2026-12-13. Felix, control design session, “agent-xcode 我想用 TIDE CLI 这个工具重新写一遍，叫做 tide-xcode 吧” and “要包含整个生命周期。其余所有都同意。”

## Architecture

Use [tide-cli](https://github.com/sunfmin/tide-cli) for the MoonBit command layer, help, diagnostics, typed results and packaging. Use Swift for the native runtime and app templates. Start fresh with SwiftUI for iOS, iPadOS and macOS. Keep [agent-xcode](https://github.com/sunfmin/agent-xcode) operational for existing projects. Its interface and implementation impose no compatibility requirement.

## First product release

The acceptance path spans the entire lifecycle. Keep these capabilities coherent across generation, inspection, upgrades, validation and recovery.

- Establish product scope, critical paths, native design system and testable scenarios before wiring real services.
- Generate the project, configure targets and editions, build, test, localize and maintain assets. Support model evolution, data migration and OpenAPI client generation.
- Cover privacy and consent, accounts including China login, purchase and subscription states with StoreKit, typed analytics, feedback, support and push notifications.
- Prepare compliance evidence, signing checks, store metadata and screenshots, TestFlight and App Store delivery. Keep irreversible submission and publication under explicit owner control.
- Rehearse upgrades, performance checks and regression replay. Preserve user changes on regeneration and expose a way to recover from a failed update.

Intermediate tool builds can prove individual pieces. Completion is judged by the reference app in ADR 0006. Each capability needs a working path and a diagnosable failure case.
