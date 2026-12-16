# 0056 · A Table's cells are the system's

Accepted 2026-12-17, Claude for Felix, after a trial whose Mac window held a `Table`: about 960 of its review's 1009 warnings were the Table's cells, taken for the app's cards, fills and gaps.

## Decision

The macOS host marks each cell of a SwiftUI `Table`, and its header, as a `part`: a `container` the system lays out and fills. No rule judges its fill, its gaps or its edges, or the Table's own fill where that is a row's, and equal values in two cells are no repeat. What the app draws in a cell is judged as anywhere: contrast, size, target, its own fills.

## Rejected

The row's colors, as a grouped Form's are known: the selected row is the app's accent. A role of its own for a cell, which holds others as a container does.

## Limits

A fill the app gives a whole cell is read as the row's. A column's header stays the app's button, as its words are.
