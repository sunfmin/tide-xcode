# Vocabulary

- A **screen** is a named production SwiftUI view with typed inputs and actions.
- A **scenario** defines a repeatable initial state, actions and observable expectations in Swift.
- A **variant** selects a rendering environment, such as locale, size, appearance or text scale.
- A **flow** is an ordered path through screens and states that ends in an observable result.
- A **core flow** is a product-critical path designated for the owner's approval before integration.
- A **prototype** runs production views with replaceable local dependencies.
- **Integration** connects the reviewed path to real business services or persistence.
- A **version** is a durable, reviewable capture in Moonlight.
- A **visual approval** covers a specified rendering. A **flow approval** covers behavior along a specified path.
- A **run** is a prototype's state on its deterministic world: clock, identifiers, fixtures and pending work.
- The **host** is the macOS process that loads a prototype's library and draws its runs offscreen.
- A **session** is one client's run, presentation, variant and window in the host, isolated from every other session.
- The **endpoint** is `tide-xcode webdriver`: the Moonlight WebDriver provider on loopback, which drives the host over stdio.
- A **generation** is the span of a session between two selects, resets or reloads; an element handle holds only within its own.
- A **pin** is one frame's PNG answered together with the state it was drawn at, held in memory until a client captures it.
