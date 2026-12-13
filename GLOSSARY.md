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
- A **guidance entry** is one line of the design catalog: Apple's guidance paraphrased under a stable `AD-` id, with its kind, method, evidence and source.
- A **design system** is the project's one file of SwiftUI tokens (colors, type, spacing, controls, motion) and the variants every screen covers.
- **Evidence** is every capture the host made at one source revision. A **capture** is one screen in one state in one variant, its image digest and its elements.
- The **scope** of a change is the captures added or whose digest changed since the base evidence, the evidence last reviewed.
- A **review request** binds the scope, the rules' findings and the relevant guidance to a revision under one digest. The reviewer answers it with a **verdict**; `review run` keeps both in a **review record**.
- An **Error** is a deterministic violation of a mandatory rule. A **Warning** is corrected or explained. A **Review** item is the reviewer's judgment with its evidence. An **explanation** records why a Warning may stay.
- A **run** is a prototype's state on its deterministic world: clock, identifiers, fixtures and pending work.
- The **host** is the macOS process that loads a prototype's library and draws its runs offscreen.
- A **session** is one client's run, presentation, variant and window in the host, isolated from every other session.
