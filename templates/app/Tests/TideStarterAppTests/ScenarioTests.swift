import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideStarterApp

/// The app's behaviour, whatever shape its first screen takes: its
/// scenarios, adding and editing, deleting and undo, the window's title,
/// toolbar and least size, the states with no items, the catalog. The to-do
/// list's own layout, its sidebar's rows and the pane beside them, is
/// `StarterListTests`', which an app whose first screen takes the wide place
/// deletes with the list (`tide-xcode help design`, `wide`).
final class ScenarioTests: XCTestCase {
    /// The sample's first three items, by whatever ids it gives them: the
    /// tests read the sample, so an app's own, of any size, keeps them green.
    /// Those that start from `detail` take the item it opens from it, `opened`.
    let first = TideStarter.sample[0].id, second = TideStarter.sample[1].id, third = TideStarter.sample[2].id

    /// The item the `detail` scenario opens, read from its own state, so
    /// an app's `detail` may open any item of its sample.
    let opened: String = {
        guard case .detail(let id)? = TideStarter.scenarios.first(where: { $0.id == "detail" })!.state.path.last else {
            preconditionFailure("the detail scenario opens an item")
        }
        return id
    }()

    /// An item as the tests compare one they add: its id, title and note, so
    /// an app's `Item` may gain fields the tests do not name.
    func fields(_ item: Item?) -> [String]? {
        item.map { [$0.id, $0.title, $0.note] }
    }

    /// The editor's draft by the fields the starter edits, so `Draft` may
    /// gain fields too.
    func fields(_ draft: Draft?) -> [String?]? {
        draft.map { [$0.id, $0.title, $0.note] }
    }

    /// The sample's ids, in its order, with the deleted ones gone.
    func ids(without deleted: String...) -> [String] {
        TideStarter.sample.map(\.id).filter { !deleted.contains($0) }
    }

    func testEveryScenarioMeetsItsExpectations() {
        for scenario in TideStarter.scenarios {
            XCTAssertEqual(scenario.failures(), [], scenario.id)
        }
    }

    /// Each locale's scenarios are the source's but for the words a person
    /// wrote: the same IDs, steps and expectations, each met; and a locale
    /// the sample catalog has is drawn in its own words, one it lacks in the
    /// source's.
    func testEachLocalesSampleIsItsOwnAndItsScenariosTheSourcesIDs() throws {
        let source = TideStarter.scenarios
        func shape(_ s: [Scenario<TideStarter>]) -> [String] {
            s.map { "\($0.id) \($0.steps.count) \($0.expect)" }
        }
        let locales = Bundle.module.localizations.filter { $0 != Bundle.module.developmentLocalization } + ["cs_CZ"]
        for locale in locales {
            let built = SampleLocale.building(in: locale) { TideStarter.scenarios }
            XCTAssertEqual(shape(built), shape(source), locale)
            for scenario in built {
                XCTAssertEqual(scenario.failures(), [], "\(scenario.id) in \(locale)")
            }
            let own = SampleLocale.building(in: locale) { TideStarter.many + [TideStarter.longTitle] }.map(\.title)
            let words = Bundle.module.path(forResource: Bundle.preferredLocalizations(from: Bundle.module.localizations, forPreferences: [locale]).first, ofType: "lproj")
                .flatMap(Bundle.init(path:))
            for (title, sourceTitle) in zip(own, (TideStarter.many + [TideStarter.longTitle]).map(\.title)) {
                let catalog = words?.localizedString(forKey: sourceTitle, value: nil, table: "Sample") ?? sourceTitle
                XCTAssertEqual(title, catalog, "\(locale): the catalog's words for \(sourceTitle)")
            }
        }
    }

    func testScenarioIDsAreUnique() {
        let ids = TideStarter.scenarios.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testAFailedLoadRecoversOnRetry() {
        var run = TideStarter.scenarios.first { $0.id == "recovered" }!.start
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .failed(TideStarter.failure))
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(TideStarter.sample))
    }

    /// Add asks for nothing first: it opens the editor on an empty draft,
    /// and only its Add puts what was typed in the list.
    func testAddOpensTheEditorAndTheItemIsAddedOnlyByItsAdd() {
        var run = TideStarter.scenarios.first { $0.id == "new-item" }!.finish
        XCTAssertEqual(fields(run.state.editor), [nil, "", ""])
        XCTAssertEqual(run.state.items, TideStarter.sample)
        run.send(.editTitle(text: "Milk"))
        run.send(.editNote(text: "Oat"))
        XCTAssertEqual(run.state.items, TideStarter.sample, "nothing is added while it is typed")
        run.send(.save)
        XCTAssertNil(run.state.editor)
        XCTAssertEqual(Array(run.state.items.dropLast()), TideStarter.sample)
        XCTAssertEqual(fields(run.state.items.last), ["item-1", "Milk", "Oat"])
        XCTAssertEqual(run.state.path, [])
    }

    /// Edit opens the editor on the opened item's title and note; Save
    /// changes them alone, keeping done and every other field an app's
    /// `Item` gains, and the item stays open.
    func testEditOpensTheEditorOnTheOpenedItemAndSaveChangesIt() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.toggle(id: opened))
        let at = run.state.items.firstIndex { $0.id == opened }!
        let item = run.state.items[at]
        XCTAssertNotEqual(item.done, TideStarter.sample[at].done, "ticking flips the opened item, done or not in the sample")
        run.send(.edit)
        XCTAssertEqual(fields(run.state.editor), [item.id, item.title, item.note])
        run.send(.editNote(text: "Tuesday"))
        run.send(.save)
        var saved = item
        saved.note = "Tuesday"
        XCTAssertEqual(run.state.items[at], saved)
        XCTAssertEqual(run.state.path, [.detail(item.id)])
        var none = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        none.send(.edit)
        XCTAssertNil(none.state.editor, "with no item open there is nothing to edit")
    }

    /// Cancel drops what was typed, of a new item or the opened one.
    func testCancelDropsTheDraft() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.edit)
        run.send(.editTitle(text: "Milk"))
        run.send(.cancel)
        run.send(.add)
        run.send(.editTitle(text: "Eggs"))
        run.send(.cancel)
        XCTAssertNil(run.state.editor)
        XCTAssertEqual(run.state.items, TideStarter.sample)
    }

    /// One action, one name: the bar's + and the empty list's button add alike.
    func testBothWaysToAddOnAnEmptyListHaveOneLabel() {
        let run = TideStarter.scenarios.first { $0.id == "list-empty" }!.finish
        let adds = TideStarter.semantics(of: run.state).filter { [StarterID.add, StarterID.addFirst].contains($0.id) }
        XCTAssertEqual(adds.count, 2)
        XCTAssertEqual(adds[0].label, adds[1].label)
    }

    /// The editor is a sheet over the opened item, which is still open under
    /// it once the new one is added.
    func testAddingWhileAnItemIsOpenKeepsItOpen() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.add)
        run.send(.editTitle(text: "Milk"))
        run.send(.save)
        XCTAssertEqual(run.state.path, [.detail(opened)])
        XCTAssertEqual(run.state.items.last?.title, "Milk")
    }

    /// Add and Save with no title keep the sheet open and say what it lacks,
    /// changing nothing: an item always has a title.
    func testSavingWithNoTitleSaysSoAndChangesNothing() {
        func said(_ state: AppState) -> Bool { TideStarter.semantics(of: state).contains { $0.id == StarterID.untitled } }
        var run = TideStarter.scenarios.first { $0.id == "new-item" }!.finish
        XCTAssertFalse(said(run.state))
        run.send(.editTitle(text: "  "))
        run.send(.save)
        XCTAssertTrue(said(run.state))
        XCTAssertNotNil(run.state.editor)
        XCTAssertEqual(run.state.items, TideStarter.sample)
        run.send(.cancel)
        run.send(.open(id: first))
        run.send(.edit)
        run.send(.editTitle(text: ""))
        run.send(.save)
        XCTAssertTrue(said(run.state))
        XCTAssertEqual(run.state.items, TideStarter.sample)
    }

    func testOpeningAnItemTheListDoesNotHoldChangesNothing() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.open(id: "gone"))
        XCTAssertEqual(run.state.path, [])
    }

    /// Deleting asks nothing, as Undo takes it back: an item of the list,
    /// with another opened or none, leaves what is open as it is.
    func testDeletingAnItemNotOpenedTakesItAloneFromTheList() {
        for path in [[], [Route.detail(first)]] {
            var run = Run<TideStarter>(state: AppState(path: path, list: .loaded(TideStarter.sample)), world: World(fixtures: TideStarter.loadsSample))
            run.send(.delete(id: second))
            XCTAssertEqual(run.state.items.map(\.id), ids(without: second))
            XCTAssertEqual(run.state.path, path)
            run.send(.delete(id: "gone"))
            XCTAssertEqual(run.state.deletions.count, 1, "an item the list does not hold is not deleted")
        }
    }

    func testDeletingTheOpenedItemClosesIt() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        run.send(.delete(id: opened))
        XCTAssertEqual(run.state.items.map(\.id), ids(without: opened))
        XCTAssertEqual(run.state.path, [])
    }

    /// Each Undo puts the last one deleted back where it was, done or not.
    func testUndoPutsDeletedItemsBackOneByOneWhereTheyWere() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.delete(id: second))
        run.send(.delete(id: first))
        run.send(.undoDelete)
        XCTAssertEqual(run.state.items.map(\.id), ids(without: second))
        run.send(.undoDelete)
        XCTAssertEqual(run.state.items, TideStarter.sample)
        run.send(.undoDelete)
        XCTAssertEqual(run.state.items, TideStarter.sample, "nothing is left to undo")
    }

    /// The list offers Undo until the next thing done; the system's Undo
    /// still takes the deletion back after it.
    func testTheListOffersUndoUntilTheNextThingDone() {
        func offered(_ state: AppState) -> Bool { TideStarter.semantics(of: state).contains { $0.id == StarterID.undo } }
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        XCTAssertFalse(offered(run.state))
        run.send(.delete(id: second))
        XCTAssertTrue(offered(run.state))
        run.send(.toggle(id: first))
        XCTAssertFalse(offered(run.state))
        run.send(.undoDelete)
        XCTAssertEqual(run.state.items.map(\.id), TideStarter.sample.map(\.id))
    }

    /// A list loaded anew holds what the service does: nothing deleted from
    /// the one before is put back into it.
    func testLoadingAgainLeavesNothingToUndo() {
        var run = TideStarter.scenarios.first { $0.id == "delete-item" }!.finish
        run.send(.refresh)
        run.advance(300)
        run.send(.undoDelete)
        XCTAssertEqual(run.state, AppState(list: .loaded(TideStarter.sample)))
    }

    func testTickingAnItemFromTheListOpensNothing() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.toggle(id: third))
        var done = TideStarter.sample.map(\.done)
        done[2].toggle()
        XCTAssertEqual(run.state.items.map(\.done), done)
        XCTAssertEqual(run.state.path, [])
    }

    /// Ticking changes done alone: the item keeps its note and every other
    /// field an app's `Item` gains. The test gives the item its note, so a
    /// sample's first item may have none.
    func testTickingAnItemKeepsEveryOtherField() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        var item = TideStarter.sample[0]
        item.note = "A note the tick keeps"
        run.state.list = .loaded([item] + TideStarter.sample.dropFirst())
        run.send(.toggle(id: first))
        var ticked = item
        ticked.done.toggle()
        XCTAssertEqual(run.state.items[0], ticked)
    }

    #if os(macOS)
    /// The system's Undo and Redo, the Edit menu's, follow each deletion,
    /// and one the list's own Undo took back is no longer theirs.
    @MainActor
    func testTheSystemsUndoAndRedoFollowDeletions() {
        var state = AppState(list: .loaded(TideStarter.sample))
        var world = World<AppAction, AppFixtures>(fixtures: TideStarter.loadsSample)
        let manager = UndoManager()
        manager.groupsByEvent = false
        let undo = DeletionUndo()
        func send(_ action: AppAction) {
            TideStarter.reduce(&state, action, &world)
            undo.follow(state.deletions, manager, send: send)
        }
        func shown() -> [String] { state.items.map(\.id) }
        send(.delete(id: second))
        send(.delete(id: first))
        XCTAssertEqual(manager.undoActionName, String(localized: StarterWord.deleteItem))
        manager.undo()
        XCTAssertEqual(shown(), ids(without: second))
        manager.redo()
        XCTAssertEqual(shown(), ids(without: second, first))
        manager.undo()
        manager.undo()
        XCTAssertEqual(state.items, TideStarter.sample)
        XCTAssertFalse(manager.canUndo)
        send(.delete(id: third))
        send(.undoDelete)
        XCTAssertFalse(manager.canUndo)
    }

    /// Delete, where the window holds the items, deletes the opened one, and
    /// the window's own Undo takes it back: the sidebar's list in the split
    /// view, or the content a wide layout lays across the window, made
    /// focusable for it (`tide-xcode help design`).
    @MainActor
    func testTheDeleteKeyDeletesTheSelectedItemAndTheWindowUndoesIt() throws {
        let app = Shown(AppState(path: [.detail(second)], list: .loaded(TideStarter.sample)))
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: 900, height: 500),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ShownApp(app: app))
        window.orderBack(nil)
        defer { window.close() }
        // The items' column, wherever the window has it: the first a split
        // view arranges, the sidebar's or the content's of a wide layout
        // (its inspector beside it), not the opened item's pane; the whole
        // window where there is no split view.
        func splits(_ views: [NSView]) -> NSSplitView? {
            guard !views.isEmpty else { return nil }
            return views.lazy.compactMap { $0 as? NSSplitView }.first ?? splits(views.flatMap(\.subviews))
        }
        func column() -> NSView? { splits([window.contentView].compactMap { $0 })?.arrangedSubviews.first ?? window.contentView }
        // The first view there to take the keys itself: the sidebar's table,
        // or what stands in the window's key loop for a focusable view; not a
        // text, where Delete edits the words (a field, or a selectable text
        // SwiftUI draws in an AppKitTextInteractionView, as a grouped form's
        // LabeledContent value), nor the scroll view around a list.
        func items(_ view: NSView?) -> NSView? {
            guard let view else { return nil }
            let text = view is NSTextField || view is NSText || view is NSTextInputClient || "\(type(of: view))".contains("Text")
            let passes = text || view is NSScrollView || view is NSClipView
            if view.acceptsFirstResponder, !passes { return view }
            return view.subviews.lazy.compactMap(items).first
        }
        func wait(_ done: () -> Bool) {
            let end = Date().addingTimeInterval(5)
            while Date() < end, !done() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        }
        wait { items(column()) != nil }
        let place = column() === window.contentView ? "the window" : "the window's first column, the items' beside the opened one"
        let focused = try XCTUnwrap(items(column()), "nothing but a text takes the focus in \(place)")
        window.makeFirstResponder(focused)
        let press = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
            characters: "\u{7f}", charactersIgnoringModifiers: "\u{7f}", isARepeat: false, keyCode: 51
        ))
        // Pressed until heard: the list takes the key some turns after the
        // window hands it the focus. With nothing selected it deletes nothing.
        wait { window.firstResponder?.keyDown(with: press); return app.run.state.items.count < TideStarter.sample.count }
        XCTAssertEqual(
            app.run.state.items.map(\.id), ids(without: second),
            "Delete on \(type(of: focused)) in \(place) deleted nothing: give the view holding the items .onDeleteCommand, and .focusable() where it is no List"
        )
        wait { window.undoManager?.canUndo == true }
        window.undoManager?.undo()
        XCTAssertEqual(app.run.state.items, TideStarter.sample)
    }

    /// The Mac window is titled by the item beside the list
    /// (`AppRoot.opened(in:)`), and by the list with none; its toolbar holds the same items in every scenario, the +
    /// among them: none comes or goes as loading ends.
    @MainActor
    func testEveryScenariosWindowIsTitledByWhatItShowsUnderOneToolbar() {
        let shown = TideStarter.scenarios.map { ($0.id, $0.finish.state) }
        var toolbars: [String: Int] = [:]
        for (id, state) in shown {
            // Derived from what the scenario ends on, not from its id, by the
            // root's own notion of the item beside the list: one an app adds
            // that ends on an opened item, or an app that opens its first
            // item first, is held to that item's name, as the module's
            // `name(_:)` says it (in a test case, `name` is the test's).
            let title = AppRoot.opened(in: state).map(TideStarterApp.name) ?? String(localized: StarterWord.items)
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 1024, height: 720),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            defer { window.close() }
            window.contentView = NSHostingView(rootView: AppRoot(state: state) { _ in })
            let end = Date().addingTimeInterval(5)
            while Date() < end, window.title != title || window.toolbar == nil {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                window.layoutIfNeeded()
            }
            XCTAssertEqual(window.title, title, id)
            toolbars[id] = window.toolbar?.items.count
        }
        XCTAssertEqual(toolbars.count, shown.count)
        XCTAssertEqual(Set(toolbars.values).count, 1, "\(toolbars)")
    }

    /// The window cannot be made smaller than the root's least size, below
    /// which what it shows is cut (both columns of the split view, the
    /// content of a wide one), and opens no smaller than that.
    @MainActor
    func testTheWindowsLeastSizeKeepsTheRootWhole() {
        let window = NSWindow(
            contentRect: NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: DesignTokens.Window.size),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = NSHostingView(rootView: AppRoot(state: AppState(list: .loaded(TideStarter.sample))) { _ in })
        let least = AppRoot.least
        let end = Date().addingTimeInterval(5)
        while Date() < end, window.contentMinSize.width < least.width || window.contentMinSize.height < least.height {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            window.layoutIfNeeded()
        }
        XCTAssertGreaterThanOrEqual(window.contentMinSize.width, least.width, "a .frame(minWidth:) inside a column or an inspector gives the window none: put it on the root")
        XCTAssertGreaterThanOrEqual(window.contentMinSize.height, least.height)
        XCTAssertLessThanOrEqual(window.contentMinSize.width, DesignTokens.Window.size.width)
        XCTAssertLessThanOrEqual(window.contentMinSize.height, DesignTokens.Window.size.height)
    }

    /// The stack shows its empty list as it shows a failure: alone, in the
    /// middle of the screen, never a row under the title.
    @MainActor
    func testTheStackCentresEachStateWithNoItems() throws {
        func ink(_ list: ListPhase) throws -> CGRect {
            try XCTUnwrap(Self.ink(ItemListScreen(list: list) { _ in }, width: 300, height: 400), "\(list) draws nothing")
        }
        let failed = try ink(.failed(TideStarter.failure))
        // The renderer leaves out the button at its foot, so it sits high.
        XCTAssertEqual(failed.midY, 200, accuracy: 30)
        let empty = try ink(.loaded([]))
        XCTAssertEqual(empty.midX, failed.midX, accuracy: 4)
        XCTAssertEqual(empty.midY, failed.midY, accuracy: 4)
    }

    /// A loading message too long for one line, as a translation is, keeps
    /// each line centred under its spinner. The words are the test's own, so
    /// the app's may change.
    @MainActor
    func testAWrappedLoadingMessageIsCentred() throws {
        let width = 100 + 2 * DesignTokens.Spacing.m
        for (message, count) in [("Loading your items…", 2), ("Loading your life list…", 2), ("Loading every item on your list…", 3)] {
            let status = ListStatus(list: .loading, loading: Text(verbatim: message)) { _ in }
            let lines = try Self.lines(status, width: width, height: 200)
            XCTAssertEqual(lines.count, count, "\(message): its lines")
            let widths = lines.map(\.width)
            XCTAssertGreaterThan(try XCTUnwrap(widths.max()), try XCTUnwrap(widths.min()) + 10, "\(message): one line is shorter")
            for line in lines { XCTAssertEqual(line.midX, width / 2, accuracy: 2, message) }
        }
    }

    /// A loading message wider than its pane wraps inside a margin, as a
    /// failure's sentence does, to within a word: never at the pane's edges.
    @MainActor
    func testAWrappedLoadingMessageKeepsTheOtherStatesMargin() throws {
        let words = Array(repeating: "i", count: 200).joined(separator: " ")
        func text(_ list: ListPhase) throws -> CGRect {
            let status = ListStatus(list: list, loading: Text(verbatim: words)) { _ in }
            return try XCTUnwrap(Self.lines(status, width: 200, height: 600).max { $0.width < $1.width })
        }
        let loading = try text(.loading), failed = try text(.failed(words))
        XCTAssertGreaterThanOrEqual(loading.minX, DesignTokens.Spacing.m)
        XCTAssertLessThanOrEqual(loading.maxX, 200 - DesignTokens.Spacing.m)
        XCTAssertEqual(loading.minX, failed.minX, accuracy: 8)
        XCTAssertEqual(loading.maxX, failed.maxX, accuracy: 8)
    }
    /// A row of the stack is the bar's own color, or nearly: an edge all
    /// round it shows the undo bar as one, in both appearances.
    @MainActor
    func testTheUndoBarHasAnEdgeOfAnotherColor() throws {
        try Self.undoBarHasAnEdge("stack") { ItemListScreen(list: .loaded(TideStarter.sample), undoable: true) { _ in } }
    }

    /// Content that scrolls, as an app under `wide` gives the list, and a
    /// deletion: the Mac's undo bar stands over the scroll view, never in its
    /// top inset, where the toolbar's scroll edge blurs it.
    @MainActor
    func testTheMacsUndoBarStandsOverTheScrollViewNotInItsInset() throws {
        func scrolled(undoable: Bool) throws -> (top: CGFloat, inset: CGFloat) {
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            let rows = ScrollView { VStack { ForEach(0..<40, id: \.self) { Text(verbatim: "Row \($0)") } } }
            window.contentView = NSHostingView(rootView: ItemListScreen.placing(rows, sidebar: false, undoable: undoable) { _ in })
            window.orderBack(nil)
            defer { window.close() }
            let view = try XCTUnwrap(window.contentView)
            func scroll(_ view: NSView) -> NSScrollView? { view as? NSScrollView ?? view.subviews.lazy.compactMap(scroll).first }
            let end = Date().addingTimeInterval(5)
            while Date() < end, scroll(view) == nil { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            view.layoutSubtreeIfNeeded()
            let found = try XCTUnwrap(scroll(view))
            let frame = found.convert(found.bounds, to: nil)
            return (view.bounds.height - frame.maxY, found.contentInsets.top + found.contentView.contentInsets.top)
        }
        let (plain, offered) = (try scrolled(undoable: false), try scrolled(undoable: true))
        XCTAssertGreaterThanOrEqual(offered.top - plain.top, 32, "the bar is over the scroll view")
        XCTAssertEqual(offered.inset, plain.inset, "nothing stands in the scroll view's top inset")
    }

    /// The undo bar `list` draws has an edge of another color than what is
    /// beside it and than the bar inside it, in both appearances. Read at the
    /// top, where the Mac puts the bar (AD-019), from its leading edge,
    /// wherever the app's margin sets it.
    @MainActor
    static func undoBarHasAnEdge(_ shape: String, _ list: () -> some View) throws {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: name)
            window.contentView = NSHostingView(rootView: list())
            window.orderBack(nil)
            defer { window.close() }
            let view = try XCTUnwrap(window.contentView)
            // What is beside the bar, the bar's edge, and the bar inside
            // it, along a line through the bar near the window's top: the
            // edge is the first pixel in from the window's side that differs
            // from the side's, and its most different within a point.
            func brightness() throws -> (beside: CGFloat, edge: CGFloat, bar: CGFloat) {
                let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
                view.cacheDisplay(in: view.bounds, to: image)
                let scale = CGFloat(image.pixelsWide) / view.bounds.width
                let y = Int((DesignTokens.Spacing.s + DesignTokens.Spacing.m) * scale)
                func at(_ x: Int) throws -> CGFloat {
                    try XCTUnwrap(image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)).brightnessComponent
                }
                let beside = try at(Int(scale))
                let within = Int(view.bounds.width / 3 * scale)
                guard let start = try (Int(scale)..<within).first(where: { abs(try at($0) - beside) >= 0.04 }) else {
                    return (beside, beside, beside)
                }
                let edge = try (start..<start + Int(scale)).map(at).max { abs($0 - beside) < abs($1 - beside) }!
                return (beside, edge, try at(start + Int(4 * scale)))
            }
            var drawn = try brightness()
            let end = Date().addingTimeInterval(5)
            while Date() < end, abs(drawn.edge - drawn.beside) < 0.04 {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                drawn = try brightness()
            }
            XCTAssertGreaterThan(abs(drawn.edge - drawn.beside), 0.04, "\(name.rawValue), \(shape): beside the bar, \(drawn)")
            XCTAssertGreaterThan(abs(drawn.edge - drawn.bar), 0.04, "\(name.rawValue), \(shape): around the bar, \(drawn)")
        }
    }

    /// Where `view` draws anything in a frame of that size, from its top
    /// left; nil where it draws nothing.
    @MainActor
    static func ink(_ view: some View, width: CGFloat, height: CGFloat) throws -> CGRect? {
        let lines = try lines(view, width: width, height: height)
        return lines.first.map { lines.reduce($0) { $0.union($1) } }
    }

    /// The editor on a new item opens with the cursor in its title. SwiftUI
    /// drops a request for focus that the window refuses, so the title's is
    /// made again until it is taken. (On the Mac a sheet's first field takes
    /// the focus of itself, so an item with a title is not asked.)
    @MainActor
    func testANewItemsEditorOpensWithTheCursorInItsTitle() {
        /// Refuses the first `refusals` views that ask for its focus.
        class RefusingWindow: NSWindow {
            var refusals = 0

            override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
                guard responder is NSView, refusals > 0 else { return super.makeFirstResponder(responder) }
                refusals -= 1
                return false
            }
        }
        func editing(_ draft: Draft, refusals: Int = 0) -> Bool {
            let window = RefusingWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 700, height: 400),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            window.refusals = refusals
            window.contentView = NSHostingView(rootView: ItemEditorScreen(draft: draft) { _ in })
            window.orderBack(nil)
            defer { window.close() }
            let end = Date().addingTimeInterval(5)
            while Date() < end, !(window.firstResponder is NSTextView) {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            return window.firstResponder is NSTextView
        }
        XCTAssertTrue(editing(Draft()))
        XCTAssertTrue(editing(Draft(), refusals: 2))
    }

    /// The Mac's grouped form draws each field's label at its leading edge:
    /// a prompt of the same words at its trailing edge would say the name
    /// twice, "Title … Title". Each field there shows its name once, its
    /// prompt not its label, however many fields the editor has and whatever
    /// they are called: each one's label is read from the form.
    @MainActor
    func testTheMacEditorSaysEachFieldsNameOnce() throws {
        // SwiftUI tells which words name an AppKit field only to an
        // assistive app, which says it is there by this attribute of the
        // application (set by its selector: the setter is deprecated, and no
        // other sets it), and asks for the window's elements.
        func assist(_ on: Bool) {
            let set = NSSelectorFromString("accessibilitySetValue:forAttribute:")
            _ = NSApplication.shared.perform(set, with: NSNumber(value: on), with: "AXEnhancedUserInterface")
        }
        assist(true)
        defer { assist(false) }
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: 700, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ItemEditorScreen(draft: Draft()) { _ in })
        window.orderBack(nil)
        defer { window.close() }
        func fields(in view: NSView) -> [NSTextField] {
            view.subviews.flatMap { ($0 as? NSTextField).map { [$0] } ?? [] + fields(in: $0) }
        }
        // The editor's fields, once it has some and their count has held
        // for ten turns of the run loop.
        var editable: [NSTextField] = []
        var held = 0
        let end = Date().addingTimeInterval(5)
        while Date() < end, editable.isEmpty || held < 10 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            let content = try XCTUnwrap(window.contentView)
            _ = content.accessibilityChildren()
            let now = fields(in: content).filter(\.isEditable)
            held = now.count == editable.count ? held + 1 : 0
            editable = now
        }
        XCTAssertFalse(editable.isEmpty, "the editor's fields")
        for field in editable {
            // The words the form draws at its leading edge, its title.
            let title = field.cell?.accessibilityTitleUIElement() as? NSObject
            let label = title?.value(forKey: "accessibilityValue") as? String ?? ""
            let prompt = field.placeholderString ?? field.placeholderAttributedString?.string ?? ""
            XCTAssertFalse(label.isEmpty, "a field without a label, its prompt \"\(prompt)\"")
            XCTAssertNotEqual(prompt, label, "a field's prompt says its label again: \(prompt)")
        }
    }
    #endif

    /// A rectangle for each run of rows of `view` with ink, in a frame of
    /// that size, from the top: a line of text is one.
    @MainActor
    static func lines(_ view: some View, width: CGFloat, height: CGFloat) throws -> [CGRect] {
        var lines: [CGRect] = []
        for (y, pixels) in try brightness(view, width: width, height: height).enumerated() {
            let inked = pixels.indices.filter { pixels[$0] < 0.8 }
            guard let left = inked.first, let right = inked.last else { continue }
            let row = CGRect(x: left, y: y, width: right - left + 1, height: 1)
            if let line = lines.last, line.maxY == row.minY {
                lines[lines.count - 1] = line.union(row)
            } else {
                lines.append(row)
            }
        }
        return lines
    }

    /// How bright each pixel of `view` is, in a frame of that size on white
    /// in the light scheme: its rows from the top, each from the left.
    @MainActor
    static func brightness(_ view: some View, width: CGFloat, height: CGFloat) throws -> [[CGFloat]] {
        let framed = view.frame(width: width, height: height).background(Color.white).environment(\.colorScheme, .light)
        let image = try XCTUnwrap(ImageRenderer(content: framed).cgImage)
        // Read from the bytes of one sRGB bitmap: a color object for each
        // pixel takes far longer than the drawing.
        let context = try XCTUnwrap(CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = UnsafeRawBufferPointer(start: try XCTUnwrap(context.data), count: image.width * image.height * 4)
        return (0..<image.height).map { y in
            (0..<image.width).map { x in
                let pixel = (y * image.width + x) * 4
                return CGFloat(max(bytes[pixel], bytes[pixel + 1], bytes[pixel + 2])) / 255
            }
        }
    }

    func testTheAddedScenarioNamesItsItem() {
        let run = TideStarter.scenarios.first { $0.id == "add-item" }!.finish
        XCTAssertEqual(fields(run.state.items.last), ["item-1", TideStarter.added, TideStarter.addedNote])
    }

    /// The opened item shows more than its row: its detail says, as text,
    /// something the list does not, and holds no field. The starter's is the
    /// note, said where an item has one; an item with none still opens to
    /// more than its row, as an app's own facts may stand in the note's
    /// place (a sign's code and look-alikes).
    func testTheOpenedItemShowsMoreThanItsRow() {
        let list = TideStarter.semantics(of: AppState(list: .loaded(TideStarter.sample))).map(\.label)
        for item in TideStarter.sample {
            let said = TideStarter.semantics(of: AppState(path: [.detail(item.id)], list: .loaded(TideStarter.sample)))
            XCTAssertFalse(said.contains { $0.role == "field" }, "\(item.id): the opened item is read: no field")
            let more = said.filter { text in text.role == "text" && !text.label.isEmpty && !list.contains { $0.contains(text.label) } }
            XCTAssertFalse(more.isEmpty, "\(item.id): the opened item says nothing as text that its row does not")
            if !item.note.isEmpty {
                XCTAssertEqual(said.first { $0.id == StarterID.note }?.label, item.note, item.id)
                XCTAssertFalse(list.contains { $0.contains(item.note) }, "\(item.id): the list does not say the note")
            }
        }
    }

    func testEditingRenamesTheOpenedItemAndKeepsItsPlace() {
        let run = TideStarter.scenarios.first { $0.id == "edit-item" }!.finish
        XCTAssertEqual(run.state.items.map(\.id), TideStarter.sample.map(\.id))
        XCTAssertEqual(run.state.items.first?.title, TideStarter.renamed)
        XCTAssertEqual(run.state.items.first?.done, TideStarter.sample.first?.done)
    }

    func testTheAppLaunchesOnTheFixtures() {
        var run = TideStarter.launch
        run.send(.refresh)
        run.advance(300)
        XCTAssertEqual(run.state.list, .loaded(TideStarter.sample))
    }

    /// Every string of the catalog has a translation in every locale the
    /// catalog names: `tide-xcode` writes the project's locales into it.
    func testEveryStringIsTranslatedInEveryLocaleOfTheCatalog() throws {
        XCTAssertEqual(Self.untranslated(try Self.catalog()), [])
    }

    /// The source language needs no entry, a key being its own words, but may
    /// have one: English plural forms ask no `en` of the other strings.
    func testPluralFormsInTheSourceLanguageAskNothingOfTheOtherStrings() throws {
        let catalog = """
            {"sourceLanguage": "en", "strings": {
              "%lld days": {"localizations": {
                "en": {"variations": {"plural": {
                  "one": {"stringUnit": {"state": "translated", "value": "%lld day"}},
                  "other": {"stringUnit": {"state": "translated", "value": "%lld days"}}}}},
                "fr": {}, "ja": {}}},
              "Add": {"localizations": {"fr": {}, "ja": {}}},
              "Title": {"localizations": {"fr": {}}}}}
            """
        let object = try JSONSerialization.jsonObject(with: Data(catalog.utf8)) as! [String: Any]
        XCTAssertEqual(Self.untranslated(object), ["Title: ja"])
    }

    /// The words a screen reads from a constant are the app's, so they are
    /// translated too.
    func testTheWordsOfTheStatesAreStringsOfTheCatalog() throws {
        let strings = try Self.catalog()["strings"] as! [String: Any]
        for words in [TideStarter.failure] {
            XCTAssertNotNil(strings[words], words)
        }
    }

    private static func catalog() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/TideStarterApp/Localizable.xcstrings")
        return try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    }

    /// Each string of `catalog` and a locale it lacks, of those any string
    /// names, the source language aside.
    private static func untranslated(_ catalog: [String: Any]) -> [String] {
        let strings = (catalog["strings"] as! [String: [String: Any]]).mapValues {
            Set(($0["localizations"] as? [String: Any] ?? [:]).keys)
        }
        let locales = strings.values.reduce(into: Set<String>()) { $0.formUnion($1) }
            .subtracting([catalog["sourceLanguage"] as! String])
        return strings.flatMap { key, translated in
            locales.subtracting(translated).map { "\(key): \($0)" }
        }.sorted()
    }
}

#if os(macOS)
/// The app's screens on a run of their own, as the app's store holds it.
@MainActor @Observable
private final class Shown {
    var run: Run<TideStarter>
    init(_ state: AppState) { run = Run(state: state, world: World(fixtures: TideStarter.loadsSample)) }
}

private struct ShownApp: View {
    let app: Shown
    var body: some View { TideStarter.view(app.run.state) { app.run.send($0) } }
}
#endif
