# 0012 · Capability modules run on fixtures until integrated

Accepted 2026-12-13. Decided by the implementing agent for Felix, under ADR 0001 (“Cover privacy and consent, accounts including China login, purchase and subscription states with StoreKit, typed analytics, feedback, support and push notifications”) and the acceptance its issue set that day: “Real credentials stay outside the project and its fixtures (environment or optokens)”, “Core flows stay closed (ADR 0005)”.

## Modules

The manifest declares a project's modules, and the plan of ADR 0009 writes them. An edited module file is kept. A module that needs another is refused until that one is declared. One template holds every module, so the gate builds and tests them all; a base file's line marked `tide-module` is written only while its module is declared.

## Fixtures and credentials

Each module's dependency is a protocol with a live implementation and fixtures for success, cancellation, denial and recovery. Its flow has a scenario on each fixture. A project runs every module on its fixtures until the owner passes the live implementation. Real credentials and endpoints come from the environment, and no fixture holds one. Nothing is collected or sent before the user's consent.

## Generated Swift

The OpenAPI document and the tracking plan belong to the project. tide-xcode writes their Swift itself, as it writes the design tokens: no package is fetched, and a document it cannot read is refused before anything is written.

## Purchases

StoreKit's test session answers only inside an app. Measured on this Mac on 2026-12-13: under `swift test` it fails with `SKServiceErrorDomain` code 2 and loads no product; in a macOS app-hosted XCTest run by `xcodebuild test`, products load and a purchase succeeds. The StoreKit tests run in a macOS host app, signed to run locally, never on a simulator.

## Sources

Apple's pages, read 2026-12-13, are listed per module in `tide-xcode help modules`, among them [Sign in with Apple](https://developer.apple.com/documentation/authenticationservices/implementing-user-authentication-with-sign-in-with-apple), [SKTestSession](https://developer.apple.com/documentation/storekittest/sktestsession), [user privacy and data use](https://developer.apple.com/app-store/user-privacy-and-data-use/) and [registering with APNs](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns).
