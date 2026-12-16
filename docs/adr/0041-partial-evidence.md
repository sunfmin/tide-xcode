# 0041 · Evidence of some platforms is partial, and passes nothing

Accepted 2026-12-16. Claude, for Felix, from the trial of 0.1.54: on an iPad and Mac project, a look at one change on the Mac waited for the iPad's captures too, 246 s in place of 115 to 178 s, and 2250 s for the shared simulators before that. A copy of the project cut down by hand to the Mac was drawn 735 s before the first iPad capture, and its review's findings were corrected before the iPad was drawn at all. It amends [ADR 0023](0023-host-failure-costs-its-platforms.md).

## Decision

`evidence --platform` draws only the platforms named, and runs no host the others need. Where that leaves out a platform the project targets, the evidence is partial: it names each one left out, and `review check` stays blocked on it, naming them, whatever else passes. The evidence says so itself, so a copy of it is as partial.

Partial evidence goes to `.build/tide/evidence.partial/`, never over the last whole evidence. Compared with a base, it says nothing of the platforms it left out: their captures there are neither removed nor their warnings corrected.

Naming every platform the project targets leaves none out, and is the whole evidence.
