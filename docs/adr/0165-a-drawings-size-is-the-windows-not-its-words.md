# 0165 · A drawing's size is the window's, not its words'

Accepted 2026-12-24, Claude for Felix, from nine QA trials warned under AD-194 for a drawing that changes size or place between its states (0.1.233's Kaset the last). It is the author's side of [ADR 0162](0162-a-drawings-states-keep-its-size-over-the-free-room.md).

The cause was one: the drawing had the room its words left, and the words differ from state to state. `help screens`' own `under` was made so. Kaset's room stood under the words on its wall, and moved by 18 to 78 pt as a person kept an answer.

## Decision

A drawing's size and place come from the window and the text size alone, never from its words or the state. The rule holds for every state a person moves between on that screen, by an act of theirs too.

`help screens` (The states of a drawing) is its home, with what to look for in the code. `under`, `beside` and `on` hold it by construction, and the first two take the loaded words as well as a state's. At the accessibility sizes the drawing goes first, its words under it.

The window is measured with its safe area: an undo bar or a shrinking title takes from the room, not from the window.

## Rejected

- A rule on the evidence, an element told to have moved between the states of one variant. Of 166 kept apps' last evidence, ten have an element of their own that moves between the loaded screen and a bare state, and it is no sign of the drawing: Kapoaka's tins stay where they are while its readout and its button move. After an act nearly every app's elements move, most with reason: rows pushed down, a part opened. A bare drawing is hidden from VoiceOver, so it is in no evidence itself.
- An id for the drawing, to judge it alone: only an author who knows the rule would give it.
- A test in the starter: the starter has no drawing, and `swift test` on the Mac does not grow the text.

## Limits

The code is held on the iPhone, at large and accessibility3, by a test that leases a simulator and so runs at idle ([ADR 0132](0132-the-simulator-tests-run-at-idle.md)). The reviewer is still told of the empty, loading and failed states alone. That authors draw fewer jumps is not measured.
