import SwiftUI
import TideScene

extension TideStarter {
    /// The service answers the sample.
    static var loadsSample: AppFixtures { AppFixtures(loads: [.items(sample)]) }
    /// The service fails once, then answers the sample.
    static var failsOnce: AppFixtures { AppFixtures(loads: [.failure(failure), .items(sample)]) }
    /// The item whose note is longer than an iPhone's screen, opened.
    static var longNoteOpened: AppState { AppState(path: [.detail(longNote.id)], list: .loaded([longNote] + sample)) }

    /// The opened item's title, expected where a view draws it: the page's
    /// heading on the iPhone and iPad. The Mac's is its window's title.
    static var titleDrawn: [Expectation] {
        #if os(macOS)
        []
        #else
        [.shows(StarterID.detailTitle)]
        #endif
    }

    /// The scenarios: every state a screen shows, and the flows between
    /// them. Previews, tests, the native host and store screenshots all
    /// read these, and nothing else. Built anew each time it is read, in
    /// the locale the host draws them in: the sample is that locale's.
    public static var scenarios: [Scenario<TideStarter>] { [
        Scenario(
            "list-loaded", "What a person has after some months of use", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "list-empty", "No items yet", state: AppState(list: .loaded([])),
            fixtures: AppFixtures(loads: [.items([])]),
            expect: [.shows(StarterID.empty), .items(role: "row", ids: [])]
        ),
        Scenario(
            "list-long", "A title too long for one line", state: AppState(list: .loaded([longTitle] + sample)),
            fixtures: loadsSample,
            expect: [.items(role: "row", ids: [longTitle.id] + sample.map(\.id))]
        ),
        Scenario(
            "list-many", "More items than the screen holds", state: AppState(list: .loaded(many)),
            fixtures: loadsSample,
            expect: [.items(role: "row", ids: many.map(\.id))]
        ),
        Scenario(
            "list-loading", "Loading", state: AppState(list: .loading),
            fixtures: loadsSample,
            expect: [.shows(StarterID.loading), .shows(StarterID.add)]
        ),
        Scenario(
            "list-failure", "The service failed", state: AppState(list: .failed(failure)),
            fixtures: loadsSample,
            expect: [.shows(StarterID.failure), .shows(StarterID.retry), .shows(StarterID.add)]
        ),
        Scenario(
            "recovered", "Fails, then recovers on retry", state: AppState(list: .loading),
            fixtures: failsOnce,
            steps: [.send(.refresh), .advance(300), .send(.refresh), .advance(300)],
            expect: [.items(role: "row", ids: sample.map(\.id)), .hides(StarterID.failure)]
        ),
        Scenario(
            "new-item", "The editor + opens, its title still to be typed", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.add)],
            expect: [.screen("editor"), .shows(StarterID.titleField), .shows(StarterID.save), .shows(StarterID.cancel)]
        ),
        Scenario(
            "add-item", "Adds an item, its title and a note, and is back on the list", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.add), .send(.editTitle(text: added)), .send(.editNote(text: addedNote)), .send(.save)],
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id) + ["item-1"])]
        ),
        Scenario(
            "edit-item", "Opens an item, renames it with Edit, saves, goes back", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [
                .send(.open(id: "item-first")), .send(.edit), .send(.editTitle(text: renamed)), .send(.save), .send(.back),
            ],
            expect: [.screen("list"), .items(role: "row", ids: sample.map(\.id))]
        ),
        Scenario(
            "complete-item", "Opens an item, completes it, goes back", state: AppState(list: .loaded(sample)),
            fixtures: loadsSample,
            steps: [.send(.open(id: "item-third")), .send(.toggle(id: "item-third")), .send(.back)],
            expect: [.screen("list"), .shows("item-third")]
        ),
        Scenario(
            "delete-item", "Deletes an item from a list longer than the screen, which offers to undo it", state: AppState(list: .loaded(many)),
            fixtures: loadsSample,
            steps: [.send(.delete(id: "item-second"))],
            expect: [.screen("list"), .items(role: "row", ids: many.map(\.id).filter { $0 != "item-second" }), .shows(StarterID.undo)]
        ),
        Scenario(
            "detail", "An item opened",
            state: AppState(path: [.detail("item-first")], list: .loaded(sample)),
            fixtures: loadsSample,
            expect: titleDrawn + [
                .screen("detail"), .shows(StarterID.note), .shows(StarterID.toggle),
                .shows(StarterID.edit), .shows(StarterID.delete), .hides(StarterID.titleField),
            ]
        ),
        Scenario(
            "detail-end", "An item with a note longer than the screen, scrolled to its end",
            state: longNoteOpened,
            fixtures: loadsSample,
            expect: [.screen("detail"), .shows(StarterID.note)], scroll: StarterID.note
        ),
        Scenario(
            "edit-item-end", "The editor on that item, scrolled to its end",
            state: longNoteOpened,
            fixtures: loadsSample,
            steps: [.send(.edit)],
            expect: [.screen("editor"), .shows(StarterID.noteField)], scroll: StarterID.noteField
        ),
    ] }

    /// The view a scenario shows after its steps: what a preview draws.
    @MainActor
    public static func preview(_ id: String) -> some View {
        let scenario = scenarios.first { $0.id == id }!
        return view(scenario.shown) { _ in }
    }
}

#Preview("Loaded") { TideStarter.preview("list-loaded") }
#Preview("Empty") { TideStarter.preview("list-empty") }
#Preview("Long title") { TideStarter.preview("list-long") }
#Preview("Many items") { TideStarter.preview("list-many") }
#Preview("Failure") { TideStarter.preview("list-failure") }
#Preview("Item deleted") { TideStarter.preview("delete-item") }
#Preview("Detail") { TideStarter.preview("detail") }
#Preview("Editor") { TideStarter.preview("new-item") }
