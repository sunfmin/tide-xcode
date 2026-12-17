# 0061 · An endpoint serves its project's platforms alone

Accepted 2026-12-17, Claude for Felix. Moonlight offered BeanLog, an iPad and Mac project, on an iPhone and HabitStreaks, an iPhone and Mac one, on an iPad, because each iOS endpoint registered both `ipados` and `ios`; opening either was refused as an unknown scenario. It amends [ADR 0018](0018-target-and-runtime.md) and what [ADR 0032](0032-live.md)'s registration holds.

## Decision

The runtimes Status lists, the registry's `runtimes` and those a New Session binds to are ADR 0018's only for the platforms the endpoint's project declares in its manifest: an iPad and Mac project's iOS endpoint serves `ipados` alone, an iPhone and Mac one's `ios` alone, one with all three both. A package that is no project declares none and is served on every runtime ADR 0018 names.

A New Session for a target of a platform the project lacks is refused `target-unavailable`, naming the runtimes there are and the platforms the project declares, before a host starts.

## Rejected

Leaving the runtimes as the host renders them and having Moonlight read the project: the endpoint is what knows the project, and every reader of the registry would have to learn it again.
