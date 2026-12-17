# 0059 · A Swift Charts `Chart` is an element of the role `chart`, and its text is counted `unjudged`

Accepted 2026-12-17, Claude for Felix, after a QA trial of 0.1.76 (an app with a split-times chart, iPad and Mac) whose labelled chart the iPad host read as a `progress`, by the value the app gave it, and the Mac host as nothing, by its role `AXUnknown` with no value; its axis labels, 3.4:1 in Swift Charts' own grey, drew no finding and no `unjudged`.

## Decision

A chart is one element of a role of its own, whatever it draws, its marks none of their own: its `label` and `value` the app's, as VoiceOver reads them. Rejected: `image`, whose rule asks a description of a picture, and `progress`, which a chart is not.

It is told by the chart descriptor Swift Charts gives VoiceOver (`accessibilityChartDescriptor`), on the element itself, or, where the app makes it one element (`.accessibilityElement(children: .ignore)`), on the SwiftUI node it hides, which no accessibility child reaches: read through the node's own `children`, as SwiftUI names them on both systems.

Of an element the app makes one, the chart may lie deeper, under a stack holding it and its key, and Swift Charts gives a chart of interval marks (`RectangleMark(xStart:xEnd:yStart:yEnd:)`) no descriptor: there it is told by its marks, SwiftUI nodes with nothing under them, each given a sort priority for VoiceOver, as no other view's are (amended 2026-12-17 after a QA trial of 0.1.86, an app whose bar chart the iPhone host read as a `progress` and the Mac host as nothing). A container is no chart for one it holds deeper than its own node.

Its text is in no element. Neither host reads it: Swift Charts puts its axis labels and annotations in no accessibility element, and on the Mac in none of the text layers the host's drawings read (macOS 27.2). So `contrast` counts each `chart` under `unjudged`, "the text a chart draws (its axis labels, its annotations) is in no element", and `help design` sends the app to give its axis labels a color token. Rejected for now: reading the text from the pixels, which no host does for any element.

## Limits

Measured on macOS 27.2 and iOS 27.2. A chart the app draws without Swift Charts carries no descriptor, and is read as before: with a value and no role, a `progress`.
