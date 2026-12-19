import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideStarterApp

/// The starter's deleting and the undo bar it leaves, the `delete-item`
/// scenario's flow: deleting with Undo in its place, the list's undo bar,
/// the system's Undo and Redo, the Delete key. An app whose core tasks do not
/// name `delete-item` deletes this file whole with the undo bar (ADR 0093),
/// and with it the tests of `StarterListTests` named for the undo bar;
/// `ScenarioTests` passes without them.
final class UndoTests: XCTestCase, ReadsTheSample {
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
        run.send(.open(id: first))
        run.send(.back)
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
    #endif
}

extension UndoTests {
    /// The sample's ids, in its order, with the deleted ones gone.
    func ids(without deleted: String...) -> [String] {
        TideStarter.sample.map(\.id).filter { !deleted.contains($0) }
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
