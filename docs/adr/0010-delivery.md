# 0010 · Delivery is rehearsed here and taken by the owner

Accepted 2026-12-13. Decided by the implementing agent for Felix, under ADR 0001's “Keep irreversible submission and publication under explicit owner control” and his brief of that day: “rehearse the whole delivery of a generated project locally, uploading and publishing nothing”.

## Builds

`check` runs the checks a project's `inspect` answers, in order, through one function that refuses any simulator. It builds into the project's `.build/tide/` and keeps each step's log there.

## Owner actions

`release submit` and `release publish` are refused always. The binary carries no App Store Connect client. No package imports a network client but the [WebDriver endpoint](0011-webdriver-endpoint.md), added 2026-12-13, which only listens on loopback. The owner uploads, submits and publishes in App Store Connect, signed in to their own account. `release rehearse` archives each target unsigned and reports what an upload would send.

## What a project declares

The manifest's optional `team` is the owner's Team ID; without it nothing can be signed. Every target signs automatically. Each target declares `ITSAppUsesNonExemptEncryption` `NO`: the template uses no encryption. The privacy manifest and the store listing are seeds, the project's own. The icon is an Icon Composer `.icon` drawn on the design system's accent, so it stays text in the ledger.

## Apple's rules, as read

Read 2026-12-13 on developer.apple.com:

- Required-reason API categories and reasons: documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype.
- Encryption key: documentation/bundleresources/information-property-list/itsappusesnonexemptencryption.
- App icon sizes, macOS needing each: documentation/xcode/configuring-your-app-icon.
- Name and subtitle of 30 characters, privacy policy URL required: help/app-store-connect/reference/app-information/app-information.
- Description and what's new of 4000, promotional text of 170, keywords of 100 bytes: help/app-store-connect/reference/app-information/platform-version-information.
- Screenshots of 1 to 10 per display size, the iPhone medium Dynamic Island, iPad 13-inch and Mac displays required: help/app-store-connect/reference/screenshot-specifications.

Recheck them before each release of tide-xcode that changes `release`.

## Store screenshots

`release screenshots` draws the scenarios the listing names through the native host, never a simulator. Each display a platform requires is drawn at a size App Store Connect takes, its points times its scale: iPhone 393×852 at 3x, iPad 1032×1376 at 2x, Mac 1440×900 at 2x. The window, bars included, is the display; the image is opaque.

Each screenshot records its approximations. A listing naming an undeclared scenario is refused.

## Devices

What only a device or the owner's account settles stays a pending gap: launch and layout on iPhone and iPad, the ADR 0002 budget on a device, touch and sensors, a signed install, the App Privacy answers.
