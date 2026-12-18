import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideStarterApp

final class ScenarioTests: XCTestCase {
    /// The sample's first three items, by whatever ids it gives them: the
    /// tests read the sample, so an app's own, of any size, keeps them green.
    let first = TideStarter.sample[0].id, second = TideStarter.sample[1].id, third = TideStarter.sample[2].id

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

    /// The many items mix done and open ones past the sample's, as a long
    /// list a person keeps does, so a screenshot of it shows both.
    func testTheManyItemsMixDoneAndOpenPastTheSample() {
        let past = TideStarter.many.dropFirst(TideStarter.sample.count)
        XCTAssertTrue(past.contains(where: \.done))
        XCTAssertTrue(past.contains { !$0.done })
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
        XCTAssertEqual(run.state.editor, Draft())
        XCTAssertEqual(run.state.items, TideStarter.sample)
        run.send(.editTitle(text: "Milk"))
        run.send(.editNote(text: "Oat"))
        XCTAssertEqual(run.state.items, TideStarter.sample, "nothing is added while it is typed")
        run.send(.save)
        XCTAssertNil(run.state.editor)
        XCTAssertEqual(run.state.items, TideStarter.sample + [Item("item-1", "Milk", note: "Oat")])
        XCTAssertEqual(run.state.path, [])
    }

    /// Edit opens the editor on the opened item's title and note; Save
    /// changes them, done or not, and the item stays open.
    func testEditOpensTheEditorOnTheOpenedItemAndSaveChangesIt() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        let item = TideStarter.sample[0]
        run.send(.edit)
        XCTAssertEqual(run.state.editor, Draft(id: item.id, title: item.title, note: item.note))
        run.send(.editNote(text: "Tuesday"))
        run.send(.save)
        XCTAssertEqual(run.state.items[0], Item(item.id, item.title, note: "Tuesday", done: item.done))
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
        XCTAssertEqual(run.state.path, [.detail(first)])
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
        run.send(.delete(id: first))
        XCTAssertEqual(run.state.items.map(\.id), ids(without: first))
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

    /// The Mac window is titled by the opened item, and by the list with
    /// none open; its toolbar holds the same items in every scenario, the +
    /// among them: none comes or goes as loading ends.
    @MainActor
    func testEveryScenariosWindowIsTitledByWhatItShowsUnderOneToolbar() {
        let shown = TideStarter.scenarios.map { ($0.id, $0.finish.state) }
        var toolbars: [String: Int] = [:]
        for (id, state) in shown {
            // Derived from what the scenario ends on, not from its id: one
            // an app adds that ends on an opened item is held to its title.
            let opened: Item? = {
                guard case .detail(let id)? = state.path.last else { return nil }
                return state.items.first { $0.id == id }
            }()
            let title = opened?.title ?? String(localized: StarterWord.items)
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

    /// A row selected in the sidebar opens in place of the one opened.
    @MainActor
    func testSelectingAnotherRowOfTheSidebarOpensItsItem() throws {
        var sent: [AppAction] = []
        let items = TideStarter.sample
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ItemListScreen(list: .loaded(items), sidebar: true, selected: items[0].id) { sent.append($0) })
        window.orderBack(nil)
        defer { window.close() }
        func table(_ view: NSView?) -> NSTableView? {
            (view as? NSTableView) ?? view?.subviews.lazy.compactMap(table).first
        }
        func wait(_ done: () -> Bool) {
            let end = Date().addingTimeInterval(5)
            while Date() < end, !done() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        }
        wait { table(window.contentView)?.selectedRow ?? -1 >= 0 }
        let rows = try XCTUnwrap(table(window.contentView))
        rows.selectRowIndexes([rows.selectedRow + 1], byExtendingSelection: false)
        wait { !sent.isEmpty }
        XCTAssertEqual(sent, [.open(id: items[1].id)])
    }

    /// With no items the sidebar still holds a row: a List with none draws
    /// no background, and adding the first item would flip the column.
    @MainActor
    func testTheSidebarHoldsARowWithNoItems() {
        XCTAssertEqual(Self.rows(.loaded([])), 1)
        XCTAssertEqual(Self.rows(.loading), 1)
        XCTAssertEqual(Self.rows(.loaded(TideStarter.sample)), TideStarter.sample.count)
    }

    /// How many rows the sidebar draws of `list`.
    @MainActor
    private static func rows(_ list: ListPhase) -> Int? {
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ItemListScreen(list: list, sidebar: true) { _ in })
        window.orderBack(nil)
        defer { window.close() }
        func table(_ view: NSView?) -> NSTableView? {
            (view as? NSTableView) ?? view?.subviews.lazy.compactMap(table).first
        }
        let end = Date().addingTimeInterval(2)
        while Date() < end, (table(window.contentView)?.numberOfRows ?? 0) == 0 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        return table(window.contentView)?.numberOfRows
    }

    /// The darkest pixel `view` draws in a 400-point pane: 1.0 when it
    /// draws nothing, as `ImageRenderer` draws no `ScrollView`'s content.
    @MainActor
    private static func darkest(_ view: some View) throws -> CGFloat {
        try brightness(view, width: 400, height: 400).joined().min() ?? 1
    }

    /// The darkest pixel of a secondary sentence, which a heading is darker than.
    @MainActor
    private static func sentence() throws -> CGFloat {
        try darkest(Text(verbatim: "Height").foregroundStyle(DesignTokens.Colors.textSecondary))
    }

    /// Each full-pane state's heading (an empty list's, a failure's) is in
    /// the primary text color, darker than the sentence
    /// under it: the Mac's own for it is a paler grey.
    @MainActor
    func testEachStatesHeadingIsDarkerThanItsSentence() throws {
        let sentence = try Self.sentence()
        for list in [ListPhase.loaded([]), .failed(TideStarter.failure)] {
            let pane = AppRoot(state: AppState(list: list)) { _ in }.pane
            XCTAssertLessThan(try Self.darkest(pane), sentence - 0.1, "\(list)")
        }
    }

    /// The starter's habit, not a state: beside a loaded list with no item
    /// open, the pane says "No Item Selected" under a heading darker than its
    /// sentence. An app whose pane shows content of its own there has
    /// dropped the habit, and deletes this test.
    @MainActor
    func testTheEmptyPaneBesideTheListSaysNoItemSelected() throws {
        let pane = AppRoot(state: AppState(list: .loaded(TideStarter.sample))) { _ in }.pane
        XCTAssertLessThan(try Self.darkest(pane), try Self.sentence() - 0.1, "the \"No Item Selected\" pane draws no heading darker than its sentence")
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

    /// More rows than the Mac's sidebar holds, and a deletion: the bar stands
    /// over the list, which fills the rest of the column to its foot, so no
    /// row is drawn behind the bar and no control is at the window's foot.
    @MainActor
    func testTheMacsUndoBarStandsOverTheSidebarsListNotAtItsFoot() throws {
        func list(undoable: Bool) throws -> (top: CGFloat, foot: CGFloat, inset: CGFloat) {
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            let items = (0..<40).map { Item("item-\($0)", "Item \($0)") }
            window.contentView = NSHostingView(rootView: ItemListScreen(list: .loaded(items), sidebar: true, undoable: undoable) { _ in })
            window.orderBack(nil)
            defer { window.close() }
            let view = try XCTUnwrap(window.contentView)
            func scroll(_ view: NSView) -> NSScrollView? { view as? NSScrollView ?? view.subviews.lazy.compactMap(scroll).first }
            let end = Date().addingTimeInterval(5)
            while Date() < end, scroll(view) == nil { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            view.layoutSubtreeIfNeeded()
            let found = try XCTUnwrap(scroll(view))
            let frame = found.convert(found.bounds, to: nil)
            return (view.bounds.height - frame.maxY, frame.minY, found.contentInsets.bottom)
        }
        let (plain, offered) = (try list(undoable: false), try list(undoable: true))
        XCTAssertGreaterThanOrEqual(offered.top - plain.top, 32, "the bar is over the list")
        XCTAssertEqual(offered.foot, plain.foot, "the list reaches as far down as with no bar")
        XCTAssertEqual(offered.inset, plain.inset, "nothing stands over the list's foot")
    }

    /// A translation's sentence of one ordinary word, 20 characters, in the
    /// 320 pt sidebar at the default text size: the bar draws it whole on a
    /// line of its own rather than break it inside beside Undo, as a Telugu
    /// "Brew Deleted" (బ్రూ తొలగించబడింది) broke in three on a 13-inch iPad.
    @MainActor
    func testTheUndoBarBreaksNoWordInTheSidebar() throws {
        let word = "MWMWMWMWMWMWMWMWMWMW"
        XCTAssertEqual(word.count, 20)
        let bar = UndoBar(sidebar: true, words: Text(verbatim: word)) { _ in }.environment(\.dynamicTypeSize, .large)
        // The words are the bar's only ink this dark: its edge and Undo are lighter.
        let lines = try Self.lines(bar, width: 320, height: 200)
        XCTAssertEqual(lines.count, 1, "the word is drawn on one line, whole: \(lines)")
        // The starter's own sentence still fits beside Undo: a lower bar.
        func height(_ bar: UndoBar) throws -> Int {
            try XCTUnwrap(ImageRenderer(content: bar.frame(width: 320).environment(\.dynamicTypeSize, .large)).cgImage).height
        }
        XCTAssertLessThan(try height(UndoBar(sidebar: true) { _ in }), try height(UndoBar(sidebar: true, words: Text(verbatim: word)) { _ in }))
    }

    /// The bar's words are at the edge of the rows' text: in the stack, 4 pt
    /// further in than in the sidebar, on each side.
    @MainActor
    func testTheStacksUndoBarIsFurtherInThanTheSidebars() throws {
        func width(sidebar: Bool) throws -> CGFloat {
            let renderer = ImageRenderer(content: UndoBar(sidebar: sidebar) { _ in }.environment(\.dynamicTypeSize, .large))
            return CGFloat(try XCTUnwrap(renderer.cgImage).width) / renderer.scale
        }
        XCTAssertEqual(try width(sidebar: false) - width(sidebar: true), 2 * DesignTokens.Spacing.xs, accuracy: 0.5)
    }

    /// The sidebar, and a row of the stack, is the bar's own color, or
    /// nearly: an edge all round it shows the undo bar as one, in both
    /// appearances. Read at the top, where the Mac puts the bar (AD-019),
    /// from its leading edge, wherever the app's margin sets it.
    @MainActor
    func testTheUndoBarHasAnEdgeOfAnotherColor() throws {
        for (name, sidebar) in [(NSAppearance.Name.aqua, true), (.darkAqua, true), (.aqua, false), (.darkAqua, false)] {
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 400),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: name)
            window.contentView = NSHostingView(rootView: ItemListScreen(list: .loaded(TideStarter.sample), sidebar: sidebar, undoable: true) { _ in })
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
            XCTAssertGreaterThan(abs(drawn.edge - drawn.beside), 0.04, "\(name.rawValue), sidebar \(sidebar): beside the bar, \(drawn)")
            XCTAssertGreaterThan(abs(drawn.edge - drawn.bar), 0.04, "\(name.rawValue), sidebar \(sidebar): around the bar, \(drawn)")
        }
    }

    /// At an accessibility size a row's title, and the opened item's action,
    /// start every line of their words at one edge, with the symbol alone
    /// above them, not after that edge; below those the words sit beside it,
    /// and no line of them starts under it. The edge is the row's own, not
    /// x 0: an app that draws its words inset (a bubble) keeps it there. How
    /// wide the words are is not held: what an app adds after them leaves
    /// them less room.
    @MainActor
    func testARowsWordsStartEveryLineAtOneEdge() throws {
        let words = "Height Height Height Height"
        let action = Label { Text(verbatim: words) } icon: { Image(systemName: "checkmark.circle") }
        for (row, name) in [
            (AnyView(TickableRow(item: Item("item-1", words), inset: 8, toggle: {}, open: {})), "row"),
            (AnyView(action.labelStyle(WrappingLabelStyle())), "action"),
        ] {
            func lines(_ size: DynamicTypeSize) throws -> [CGRect] {
                let drawn = row.frame(maxWidth: .infinity, alignment: .leading).environment(\.dynamicTypeSize, size)
                return try Self.lines(drawn, width: 110, height: 200)
            }
            let stacked = try lines(.accessibility1)
            XCTAssertGreaterThan(stacked.count, 2, "\(name): the symbol, then words that wrap")
            let symbol = try XCTUnwrap(stacked.first)
            XCTAssertLessThan(symbol.width, 20, "\(name): the symbol is alone on its line")
            let words = stacked.dropFirst()
            let edge = try XCTUnwrap(words.map(\.minX).min())
            for line in words where line.minX > edge + 2 {
                XCTFail("\(name): a line of the words starts at x \(Int(line.minX)), another at \(Int(edge)). \(Self.oneEdge)")
            }
            XCTAssertLessThanOrEqual(symbol.minX, edge + 2, "\(name): the symbol starts at x \(Int(symbol.minX)), after the words' edge at \(Int(edge)), not above them. \(Self.oneEdge)")
            let beside = try lines(.xxxLarge)
            let start = try XCTUnwrap(beside.map(\.minX).min())
            XCTAssertEqual(beside.filter { $0.minX < start + 20 }.count, 1, "\(name): a line of the words starts under the symbol, not beside it. \(Self.oneEdge)")
        }
    }

    /// The habit a row's lines keep, as the plan states it.
    private static let oneEdge = "Every line of a row's words starts at one edge, at each text size, the symbol alone above them at the accessibility sizes (design/plan.md, Layout). An app that draws its words inset, as in a bubble, holds them to its own edge, not to x 0."

    /// Where `view` draws anything in a frame of that size, from its top
    /// left; nil where it draws nothing.
    @MainActor
    private static func ink(_ view: some View, width: CGFloat, height: CGFloat) throws -> CGRect? {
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
    #endif

    /// A failure's sentence of 120 characters, an app's own as `starter_words`
    /// asks for, in the pane beside a 13-inch iPad's sidebar (1032 pt, the
    /// sidebar's 280 beside it): each line holds 80 characters or fewer,
    /// counted as `inspect`'s `readable_width` counts them, half the body
    /// text's size a character. The lines the heading draws without the
    /// sentence are left out. The Mac's own `ContentUnavailableView` holds
    /// its sentence narrow; an iPad's, run here under Mac Catalyst, does not.
    @MainActor
    func testAStatesSentenceInAWidePaneKeepsItsLinesReadable() throws {
        let sentence = String(String(repeating: "Your brews are kept online, and that did not answer. ", count: 3).prefix(120))
        let width = 1032 - AppRoot.sidebarWidth(.large).ideal
        func lines(_ reason: String) throws -> [CGRect] {
            try Self.lines(AppRoot(state: AppState(list: .failed(reason))) { _ in }.pane, width: width, height: 600)
        }
        #if canImport(UIKit)
        let points = UIFont.preferredFont(forTextStyle: .body).pointSize
        #else
        let points = NSFont.preferredFont(forTextStyle: .body).pointSize
        #endif
        let said = try lines(sentence).dropFirst(try lines("").count)
        XCTAssertFalse(said.isEmpty, "the sentence draws nothing")
        for line in said {
            XCTAssertLessThanOrEqual(line.width / (points * 0.5), 80, "a line \(line.width) pt wide, at \(points) pt")
        }
    }

    /// A rectangle for each run of rows of `view` with ink, in a frame of
    /// that size, from the top: a line of text is one.
    @MainActor
    private static func lines(_ view: some View, width: CGFloat, height: CGFloat) throws -> [CGRect] {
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
    private static func brightness(_ view: some View, width: CGFloat, height: CGFloat) throws -> [[CGFloat]] {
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
        XCTAssertEqual(run.state.items.last, Item("item-1", TideStarter.added, note: TideStarter.addedNote))
    }

    /// The opened item shows more than its row: every item of the sample has
    /// a note, which the detail says and its row does not.
    func testTheOpenedItemShowsANoteItsRowDoesNot() {
        for item in TideStarter.sample {
            XCTAssertFalse(item.note.isEmpty, item.id)
            let opened = AppState(path: [.detail(item.id)], list: .loaded(TideStarter.sample))
            let said = TideStarter.semantics(of: opened)
            XCTAssertEqual(said.first { $0.id == StarterID.note }?.label, item.note)
            XCTAssertFalse(said.contains { $0.role == "field" }, "the opened item is read: no field")
            let row = TideStarter.semantics(of: AppState(list: .loaded(TideStarter.sample))).filter { $0.label.contains(item.note) }
            XCTAssertEqual(row, [], "the list does not say the note")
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

    /// A regular-width iPad pane centres the detail's readable column; a pane
    /// it would nearly fill keeps the system's inset.
    func testTheDetailCentresItsReadableColumnOnlyInAWidePane() {
        XCTAssertEqual(ItemDetailScreen.margin(1032), 236)
        XCTAssertEqual(ItemDetailScreen.margin(640), 40)
        XCTAssertNil(ItemDetailScreen.margin(600))
        XCTAssertNil(ItemDetailScreen.margin(390))
    }

    /// The split view's sidebar keeps its width up to the largest standard
    /// text size, and widens at the accessibility sizes, so a title's words
    /// stay whole under the check.
    func testTheSidebarWidensOnlyAtAccessibilitySizes() {
        XCTAssertEqual(AppRoot.sidebarWidth(.xxxLarge), AppRoot.sidebarWidth(.large))
        XCTAssertEqual(AppRoot.sidebarWidth(.large).ideal, 280)
        XCTAssertGreaterThan(AppRoot.sidebarWidth(.accessibility1).min, AppRoot.sidebarWidth(.large).max)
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
