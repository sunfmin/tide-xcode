# 0014 · A core flow opens on the owner's signed verdicts, judged by tide-xcode

Accepted 2026-12-13. Claude for Felix, under ADR 0005 and his brief of that day: “Verify owner provenance and exact visual and flow scope against Moonlight before wiring any affected core business dependencies. Keep unrelated approved paths available.” and “Do not allow a human decision from automation.”

## The boundary

`tide-xcode inspect --verdicts --captures` decides each core flow's integration. It reads what `moonlight verdicts` answers and judges every verdict itself. Moonlight's own `verified` and `current` are not read. A flow opens only when the owner approves its recorded trot-cli flow and every capture of its scenarios in every variant. Each approval must be the latest on its subject and cover the subject as it is now. Each flow is judged alone, so a closed one leaves the others as they are. tide-xcode has no command that records or stands in for an approval.

## Owner provenance

The manifest's `owner_key` pins the public key of the owner's Moonlight passkey. tide-xcode needs the key itself to check a signature, so it pins the key, not only its fingerprint. A verdict counts when its statement chains to the one before it on its subject. Its WebAuthn ceremony must be an assertion over that statement, on `http://localhost`, with the owner present and verified. The pinned key must have signed it, checked by `/usr/bin/openssl`. An unsigned, forged, edited or replayed verdict counts for nothing, and the flow stays closed with the reason.

## Scope

A capture counts only when its manifest is of the project's sources as they are and its PNG has the digest it names. tide-xcode recomputes the host's source revision for this check. A test holds both sides to one value. A changed PNG reopens its variant. A changed route or state, or a changed script, reopens the flow even when every PNG is identical. A change elsewhere needs new captures. When their PNGs are the same, every decision holds.

## Host

Amended 2026-12-13 by [ADR 0016](0016-target-host.md). A capture counts only when its platform's own host drew it. A mobile capture the macOS host drew, or naming no host, is historical, even with an approved digest. A missing variant [ADR 0005](0005-approval.md) requires, or a capture of an untargeted platform, keeps the flow closed. Mac verdicts still hold.

Amended 2026-12-13: a core flow names a recorded flow per target, as trot-cli binds one. Its verdict counts for a target only when that flow is bound to it and was last replayed green there, on a runtime of that platform and family or, on iPhone and iPad, the iOS host's app on a Mac.

## Limits

An agent on this host can delete the owner's latest verdict, which brings an older one back. It can also run the host on other sources and hand over those captures. Neither can make a verdict, but both are seen only in Moonlight's history and git. Deleting the latest verdict is Moonlight ADR 0005's own limit. Checking the captures fully needs `inspect` to capture again itself.
