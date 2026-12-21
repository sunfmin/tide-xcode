import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideStarterApp

/// The starter's editor sheet, the flow of `new-item`, `add-item` and
/// `edit-item`: the + and the empty list's Add, Edit, the sheet's Save and
/// Cancel, and its fields. An app whose core tasks name none of those
/// scenarios deletes this file whole with the sheet (ADR 0093);
/// `ScenarioTests` passes without it.
final class EditorTests: XCTestCase, ReadsTheSample {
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
        XCTAssertEqual(sampled(run.state.items), TideStarter.sample)
        XCTAssertEqual(fields(added(run.state.items)), ["item-1", "Milk", "Oat"])
        XCTAssertEqual(run.state.path, [])
    }

    /// Edit opens the editor on the opened item's title and note; Save
    /// changes them alone, keeping every other field an app's `Item` has or
    /// gains, and the item stays open. It sends no tick, so an app whose
    /// items are not ticked keeps this file (`TickTests`).
    func testEditOpensTheEditorOnTheOpenedItemAndSaveChangesIt() {
        var run = TideStarter.scenarios.first { $0.id == "detail" }!.start
        let at = run.state.items.firstIndex { $0.id == opened }!
        let item = run.state.items[at]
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
        XCTAssertEqual(added(run.state.items)?.title, "Milk")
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

    func testTheAddedScenarioNamesItsItem() {
        let run = TideStarter.scenarios.first { $0.id == "add-item" }!.finish
        XCTAssertEqual(fields(added(run.state.items)), ["item-1", TideStarter.added, TideStarter.addedNote])
    }

    func testEditingRenamesTheOpenedItemAndKeepsItsPlace() {
        let run = TideStarter.scenarios.first { $0.id == "edit-item" }!.finish
        XCTAssertEqual(run.state.items.map(\.id), TideStarter.sample.map(\.id))
        var renamed = TideStarter.sample[0]
        renamed.title = TideStarter.renamed
        XCTAssertEqual(run.state.items.first, renamed, "renaming keeps every other field")
    }

    #if os(macOS)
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
        try withMacFields(of: Draft()) { editable in
            for field in editable {
                // The words the form draws at its leading edge, its title.
                let title = field.cell?.accessibilityTitleUIElement() as? NSObject
                let label = title?.value(forKey: "accessibilityValue") as? String ?? ""
                let prompt = field.placeholderString ?? field.placeholderAttributedString?.string ?? ""
                XCTAssertFalse(label.isEmpty, "a field without a label, its prompt \"\(prompt)\"")
                XCTAssertNotEqual(prompt, label, "a field's prompt says its label again: \(prompt)")
            }
        }
    }

    /// The Mac's grouped form aligns a field's value to its trailing edge,
    /// where the lines of a long note would each start at another place:
    /// the note's start at one, its leading edge.
    @MainActor
    func testTheMacEditorsNoteStartsItsLinesAtOneEdge() throws {
        let note = "Oat\nThe one in the blue carton"
        try withMacFields(of: Draft(title: "Milk", note: note)) { editable in
            let field = try XCTUnwrap(editable.first { $0.stringValue == note }, "the note's field")
            XCTAssertTrue([.left, .natural].contains(field.alignment), "aligned \(field.alignment.rawValue)")
        }
    }

    /// Reads the editor's fields as the Mac draws them, in a window.
    @MainActor
    private func withMacFields(of draft: Draft, _ read: ([NSTextField]) throws -> Void) throws {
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
        window.contentView = NSHostingView(rootView: ItemEditorScreen(draft: draft) { _ in })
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
        try read(editable)
    }
    #endif
}

extension EditorTests {
    /// The item an add put in the list: the one whose id the sample lacks,
    /// wherever the app places it, at the foot of a to-do or first in a log
    /// or a conversation, whose newest come first.
    func added(_ items: [Item]) -> Item? {
        let sample = Set(TideStarter.sample.map(\.id))
        return items.first { !sample.contains($0.id) }
    }

    /// The list without what an add put in it, in its order.
    func sampled(_ items: [Item]) -> [Item] {
        let sample = Set(TideStarter.sample.map(\.id))
        return items.filter { sample.contains($0.id) }
    }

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
}
