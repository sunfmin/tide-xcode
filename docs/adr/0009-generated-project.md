# 0009 · A generated project keeps every edit

Accepted 2026-12-13. Decided by the implementing agent for Felix, under ADR 0001 and his brief of that day: “Verify reruns preserve local edits”, “Leave affected core integration closed until independently verifiable approval is available”, “No VM/simulator, including hidden test or fallback paths.”

## The template

The app template is a Swift package in `templates/app`, built and tested by the gate like any other suite. Its `TideScene` is a link to the runtime's, so a project carries the runtime it was generated with. The binary embeds the template's files and writes them under the project's name. `new` refuses a directory that holds anything.

## Ownership

The manifest tide-xcode.json, the design system and the string catalog belong to the project from the moment they are written. An upgrade adds to the last two only a locale the manifest declares and they lack, every edit kept; a string the template has no words for in a locale is written in English, marked for translation, so a project takes any locale Xcode names.

Every other file belongs to tide-xcode until it is edited. The ledger .tide/ledger.json records the digest of each file as tide-xcode wrote it. An upgrade never overwrites a file edited since tide-xcode wrote it, nor one it did not write. Where it would write that file otherwise, it writes its text beside it and blocks until the owner resolves it. A file the owner deleted stays deleted.

## Recovery

Before an upgrade writes, it records what undoes it. A failed upgrade puts back everything it wrote. `upgrade --rollback` undoes the last upgrade that wrote, keeping any file it created that was edited since.

## Fixtures and builds

A new app starts on fixtures, and `inspect` answers every core flow's integration closed until a verified owner approval exists. The checks it answers build each app target for a generic device and run the scenarios on this Mac; none uses a simulator.

## Where the runtime lives

Amended 2026-12-13 by [ADR 0019](0019-host-in-tide-xcode.md). A project carries TideScene alone, ledgered: the app's own code imports it and nothing else of the runtime (25 template files import `TideScene`, none `TideHost` or `TideConformance`: `grep -rl "import Tide" templates/app`), and the app builds from its commit, offline, with no tide-xcode installed.

The macOS host and the iOS host live in tide-xcode: source in its binary, built on this Mac into a cache per release, the iOS host's app still signed per run with the project's library inside. Of the 4,558 runtime lines a project carried, 3,751 are host, the part that changes most.
