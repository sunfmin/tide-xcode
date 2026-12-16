# 0022 · The iOS host's app ends with its run, and never launches unseen

Accepted 2026-12-14. Claude, for Felix, from the plant-care trial of 2026-12-14: on a locked session the app wrote nothing and the error named no reason, and seven apps outlived the runs that launched them, holding the identifiers until every later run was refused. It amends [ADR 0021](0021-captures.md). [ADR 0034](0034-identifier-pools.md) amends it: each pool has identifiers of its own.

## A run's app ends with the run

The app runs apart from the tide-host that launched it: macOS makes launchd its parent. tide-host ends it on every way out: a reply, an error, a timeout, and SIGTERM, SIGINT or SIGHUP, which the heavy queue sends a run past its hold. After SIGKILL the app ends itself: it reads its input from launch, even before its scene connects, and exits when the input ends with the tide-host.

Each launch records its owner, the tide-host's pid, beside its identifier in the user's cache. When no identifier is free, one whose owner is gone is taken back and its app ended; one a live owner holds never is, and the refusal names each owner. An app no owner recorded, left by a tide-host before this, counts as gone.

## A session that cannot show it is refused at once

An iOS app launched on a locked session, or with no session of this user on the console, never gets a scene. It writes nothing until a 20-minute watchdog ends it, reported as a scene-create watchdog transgression. tide-host refuses at once there, naming the lock and the fix, and `doctor` names it. The watchdog's report comes 20 minutes after the launch, so an error 60 s in cannot carry it: a silent launch names the lock instead, when the session is locked then.

That a locked session never gives a scene did not hold on 2026-12-16: a probe app got one in three runs of three ([ADR 0026](0026-drawing-without-a-scene.md)). The refusal stands until the host's own app is measured locked.

## A launch asks nothing of an earlier run's windows

AppKit counts an app ended while starting up, as tide-host ends a silent one, as having crashed reopening its windows, and asks at its next launch whether to reopen them. The alert holds the app in its run loop before any scene connects, no one answers it, and the app is ended silent again: from the first such end, every launch on that Mac hung (trial of 2026-12-14, recipe-box and plant-care, unlocked: `sample` of the app showed `-[NSAlert runModal]` under `promptToIgnorePersistentStateWithCrashHistory:`; launched with the argument, the same app named its runtime at once).

tide-host launches the app with `-ApplePersistenceIgnoreState YES`, which asks nothing; a silent launch held at an alert names it, with the way out.

## Limits

`NSWorkspace`'s list of running apps changes only while the main run loop runs, which a tide-host's seldom does, so the host asks LaunchServices for each app instead.

A project whose manifest lists macOS before iOS draws its Mac captures before the iOS host refuses.
