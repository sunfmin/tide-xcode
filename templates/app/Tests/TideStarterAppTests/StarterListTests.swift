import Foundation
import SwiftUI
import XCTest

@testable import TideStarterApp

/// The to-do list's own layout: the split view's sidebar of rows
/// (`ItemListScreen(sidebar:)`, `ItemRow`, `TickableRow`, its width), the
/// pane beside it (`AppRoot.pane`, "No Item Selected") and the detail's
/// margin in that pane. An app whose first screen takes the wide place
/// instead (`tide-xcode help design`, `wide`), a drawing, a grid or a chart,
/// deletes this file with the list; `ScenarioTests` holds what any shape
/// keeps (the scenarios, the window's toolbar, the catalog), and compiles and
/// passes without it. An app that keeps the sidebar and deletes the undo bar
/// (ADR 0093) deletes, with `UndoTests`, the tests here named for `UndoBar`.
final class StarterListTests: XCTestCase {
    #if os(macOS)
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

    /// What a person wrote, drawn as it is, is in the face of the app's
    /// language, as the string catalog's words beside it are: the root says
    /// the language where it draws its script its own way
    /// (`typesetInItsLocale`). Drawn as with the language said around it.
    @MainActor
    func testWhatAPersonWroteIsDrawnInTheFaceOfTheAppsLanguage() throws {
        func window(_ title: String, _ locale: String, said: Bool) -> NSWindow {
            let window = NSWindow(
                contentRect: NSRect(x: -20_000, y: -20_000, width: 1024, height: 720),
                styleMask: [.titled], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            let locale = Locale(identifier: locale)
            let root = AppRoot(state: AppState(list: .loaded([Item("written", title)]))) { _ in }
            window.contentView = NSHostingView(rootView: root.typesettingLanguage(locale.language, isEnabled: said).environment(\.locale, locale))
            window.orderBack(nil)
            return window
        }
        func pixels(_ window: NSWindow) throws -> Data {
            let view = try XCTUnwrap(window.contentView)
            let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: image)
            return try XCTUnwrap(image.tiffRepresentation)
        }
        // More than one language: the process's own needs none said.
        for (locale, written, other) in [("zh-Hant", "骨直，。", "骨"), ("zh-Hans", "骨直，。", "骨"), ("ko", "骨直，。", "骨"), ("ur", "پتنگ کی ڈور", "پتنگ")] {
            let windows = [window(written, locale, said: false), window(written, locale, said: true), window(other, locale, said: false)]
            defer { windows.forEach { $0.close() } }
            var same = false
            let end = Date().addingTimeInterval(5)
            while Date() < end, !same {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                let drawn = try windows.map(pixels)
                // Another title draws other pixels, once the words are drawn.
                same = drawn[0] == drawn[1] && drawn[0] != drawn[2]
            }
            XCTAssertTrue(same, "\(locale): the root ends `.typesetInItsLocale()` (`tide-xcode help scripts`)")
        }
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
        try ScenarioTests.brightness(view, width: 400, height: 400).joined().min() ?? 1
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
    /// sentence. An app whose pane shows content of its own there, or that
    /// opens its first item (`AppRoot.opened(in:)`), has dropped the habit,
    /// and deletes this test.
    @MainActor
    func testTheEmptyPaneBesideTheListSaysNoItemSelected() throws {
        let pane = AppRoot(state: AppState(list: .loaded(TideStarter.sample))) { _ in }.pane
        XCTAssertLessThan(try Self.darkest(pane), try Self.sentence() - 0.1, "the \"No Item Selected\" pane draws no heading darker than its sentence")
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
        let lines = try ScenarioTests.lines(bar, width: 320, height: 200)
        XCTAssertEqual(lines.count, 1, "the word is drawn on one line, whole: \(lines)")
        // The starter's own sentence still fits beside Undo: a lower bar.
        func height(_ bar: UndoBar) throws -> Int {
            try XCTUnwrap(ImageRenderer(content: bar.frame(width: 320).environment(\.dynamicTypeSize, .large)).cgImage).height
        }
        XCTAssertLessThan(try height(UndoBar(sidebar: true) { _ in }), try height(UndoBar(sidebar: true, words: Text(verbatim: word)) { _ in }))
    }

    /// A translation's Undo of one ordinary word, 10 letters ("Afturkalla",
    /// "Widerrufen"), beside a short sentence at an accessibility size on an
    /// iPhone's width: the bar draws the word whole on one line, under the
    /// sentence if it must, rather than break it inside beside it, as an
    /// Icelandic "Afturkall / a" did at accessibility3. Drawn in a window, as
    /// the Mac's renderer draws no button; its text is not sized by
    /// `dynamicTypeSize`, so a 40 pt font stands in for accessibility3's.
    @MainActor
    func testTheUndoBarBreaksNoWordOfUndo() throws {
        let word = "MWMWMWMWMW"
        XCTAssertEqual(word.count, 10)
        // Undo is the bar's only dark ink: the sentence is light.
        let bar = UndoBar(
            sidebar: false,
            words: Text(verbatim: "Skýi eytt").foregroundColor(Color(white: 0.9)),
            label: Text(verbatim: word).foregroundColor(.black)
        ) { _ in }
        let (width, height) = (393, 600)
        let window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: width, height: height),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = NSHostingView(rootView: bar.font(.system(size: 40)).frame(width: CGFloat(width), height: CGFloat(height)).background(Color.white))
        window.orderBack(nil)
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView)
        view.layoutSubtreeIfNeeded()
        let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        // The runs of rows with dark ink: one for each line of Undo.
        var lines = 0, inked = false
        for y in 0..<image.pixelsHigh {
            let dark = (0..<image.pixelsWide).contains { x in
                guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                return max(color.redComponent, color.greenComponent, color.blueComponent) < 0.5
            }
            if dark, !inked { lines += 1 }
            inked = dark
        }
        XCTAssertEqual(lines, 1, "Undo is drawn on one line, whole")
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

    /// At an accessibility size a row's title, and the opened item's action,
    /// start every line of their words at one edge, with the symbol alone
    /// above them, not after that edge; below those the words sit beside it,
    /// and no line of them starts under it. The edge is the row's own, not
    /// x 0: an app that draws its words inset (a bubble) keeps it there. How
    /// wide the words are is not held: what an app adds after them leaves
    /// them less room. A row drawn with no symbol, as an app that drops the
    /// check from its rows draws it (`tide-xcode help design`, Layout), holds
    /// its words to one edge alone.
    @MainActor
    func testARowsWordsStartEveryLineAtOneEdge() throws {
        let words = "Height Height Height Height"
        let action = Label { Text(verbatim: words) } icon: { Image(systemName: "checkmark.circle") }
        func row(_ title: String) -> AnyView {
            AnyView(TickableRow(item: Item("item-1", title), inset: 8, toggle: {}, open: {}))
        }
        func lines(_ row: AnyView, _ size: DynamicTypeSize) throws -> [CGRect] {
            let drawn = row.frame(maxWidth: .infinity, alignment: .leading).environment(\.dynamicTypeSize, size)
            return try ScenarioTests.lines(drawn, width: 110, height: 200)
        }
        // What a row with no title draws: its symbol, or nothing.
        let symbolled = try !lines(row(""), .accessibility1).isEmpty
        for (row, name, symbol) in [
            (row(words), "row", symbolled),
            (AnyView(action.labelStyle(WrappingLabelStyle())), "action", true),
        ] {
            let stacked = try lines(row, .accessibility1)
            XCTAssertGreaterThan(stacked.count, symbol ? 2 : 1, "\(name): words that wrap")
            let words = symbol ? stacked.dropFirst() : stacked[...]
            let edge = try XCTUnwrap(words.map(\.minX).min())
            for line in words where line.minX > edge + 2 {
                XCTFail("\(name): a line of the words starts at x \(Int(line.minX)), another at \(Int(edge)). \(Self.oneEdge)")
            }
            let beside = try lines(row, .xxxLarge)
            let start = try XCTUnwrap(beside.map(\.minX).min())
            guard symbol else {
                for line in beside where line.minX > start + 2 {
                    XCTFail("\(name): a line of the words starts at x \(Int(line.minX)), another at \(Int(start)). \(Self.oneEdge)")
                }
                continue
            }
            let mark = try XCTUnwrap(stacked.first)
            XCTAssertLessThan(mark.width, 20, "\(name): the symbol is alone on its line")
            XCTAssertLessThanOrEqual(mark.minX, edge + 2, "\(name): the symbol starts at x \(Int(mark.minX)), after the words' edge at \(Int(edge)), not above them. \(Self.oneEdge)")
            XCTAssertEqual(beside.filter { $0.minX < start + 20 }.count, 1, "\(name): a line of the words starts under the symbol, not beside it. \(Self.oneEdge)")
        }
    }

    /// The habit a row's lines keep, as the plan states it.
    private static let oneEdge = "Every line of a row's words starts at one edge, at each text size, the symbol alone above them at the accessibility sizes (design/plan.md, Layout). An app that draws its words inset, as in a bubble, holds them to its own edge, not to x 0."
    #endif

    /// Rows whose symbols differ in width start their words at one x, and the
    /// widest symbol stays within the row's margin and clear of the words.
    @MainActor
    func testRowsOfUnequalSymbolsStartTheirWordsAtOneEdge() throws {
        let margin: CGFloat = 40
        /// The ink of a row's symbol, or of its words, the other drawn clear.
        func ink(_ symbol: String, words: Bool, _ size: DynamicTypeSize) throws -> CGRect {
            let row = Label {
                Text(verbatim: "Height").opacity(words ? 1 : 0)
            } icon: {
                Image(systemName: symbol).opacity(words ? 0 : 1)
            }
            .labelStyle(WrappingLabelStyle())
            .padding(.leading, margin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.dynamicTypeSize, size)
            let lines = try ScenarioTests.lines(row, width: 240, height: 60)
            let first = try XCTUnwrap(lines.first, "\(symbol) draws nothing")
            return lines.reduce(first) { $0.union($1) }
        }
        let symbols = ["house", "moon.stars", "mountain.2"]
        for size in [DynamicTypeSize.large, .xxxLarge] {
            let edges = try symbols.map { try ink($0, words: true, size).minX }
            XCTAssertEqual(Set(edges).count, 1, "\(size): the words of \(symbols) start at x \(edges)")
            for (symbol, edge) in zip(symbols, edges) {
                let mark = try ink(symbol, words: false, size)
                XCTAssertGreaterThanOrEqual(mark.minX, margin, "\(size): \(symbol) starts outside the row's margin")
                XCTAssertLessThan(mark.maxX, edge, "\(size): \(symbol) runs into the words")
            }
        }
    }

    /// A property row's value ends its label's line where both fit whole;
    /// where they do not, and at an accessibility size, it starts under the
    /// label's words, at their x.
    @MainActor
    func testAPropertyRowsValueThatDoesNotFitBesideItsLabelStartsAtTheLabelsEdge() throws {
        let width: CGFloat = 260
        func lines(_ value: String, _ size: DynamicTypeSize) throws -> [CGRect] {
            let row = PropertyRow(id: "height", label: Text(verbatim: "Height"), symbol: "mountain.2") { Text(verbatim: value) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.dynamicTypeSize, size)
            return try ScenarioTests.lines(row, width: width, height: 300)
        }
        let label = Label { Text(verbatim: "Height") } icon: { Color.clear.frame(width: 1, height: 1) }
            .labelStyle(WrappingLabelStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.dynamicTypeSize, .large)
        let edge = try XCTUnwrap(ScenarioTests.lines(label, width: width, height: 300).first).minX
        let beside = try lines("High", .large)
        XCTAssertEqual(beside.count, 1, "a short value stands on its label's line: \(beside)")
        XCTAssertGreaterThan(try XCTUnwrap(beside.first).maxX, width - 3, "a short value is trailing")
        let under = try lines("Height Height Height Height Height Height", .large)
        XCTAssertGreaterThan(under.count, 2, "a long value wraps under its label: \(under)")
        for line in under.dropFirst() {
            XCTAssertEqual(line.minX, edge, accuracy: 1, "a line of the value starts at x \(line.minX), the label's words at \(edge)")
        }
        let stacked = try lines("High", .accessibility1)
        XCTAssertEqual(stacked.count, 3, "the symbol, the label and the value, each under the last: \(stacked)")
        XCTAssertEqual(try XCTUnwrap(stacked.last).minX, stacked.dropLast().last?.minX ?? -1, accuracy: 1)
    }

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
            try ScenarioTests.lines(AppRoot(state: AppState(list: .failed(reason))) { _ in }.pane, width: width, height: 600)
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

    /// Body text across the readable column, at its margin of `Spacing.m` a
    /// side, holds no more characters a line than `review check`'s
    /// `readable_width` allows (80, a character half the text's points), at
    /// the Mac's body size, the smallest a platform draws.
    func testBodyTextAcrossTheReadableColumnPassesReadableWidthOnTheMac() {
        #if os(macOS)
        XCTAssertEqual(NSFont.preferredFont(forTextStyle: .body).pointSize, ItemDetailScreen.macBody)
        #endif
        let text = ItemDetailScreen.readable - 2 * DesignTokens.Spacing.m
        XCTAssertLessThanOrEqual(text / (ItemDetailScreen.macBody * 0.5), 80, "a line \(text) pt wide")
    }

    /// A regular-width iPad pane centres the detail's readable column; a pane
    /// it would nearly fill keeps the system's inset.
    func testTheDetailCentresItsReadableColumnOnlyInAWidePane() {
        XCTAssertEqual(ItemDetailScreen.margin(1032), 240)
        XCTAssertEqual(ItemDetailScreen.margin(640), 44)
        XCTAssertNil(ItemDetailScreen.margin(592))
        XCTAssertNil(ItemDetailScreen.margin(390))
    }

    #if canImport(UIKit)
    /// In light an iPad's or an unfolded iPhone's sidebar is white: while
    /// the list is loading, empty or failed, the pane beside it stands on the
    /// grouped grey an opened item does, so the window shows two columns and
    /// an edge between them, not one white field (AD-011). The Mac's sidebar
    /// has a ground of its own.
    @MainActor
    func testThePaneWithNothingOpenedStandsOnAnotherGroundThanTheSidebar() throws {
        let sidebar = try ScenarioTests.brightness(DesignTokens.Colors.surfaceBase, width: 4, height: 4)[1][1]
        for list in [ListPhase.loading, .loaded([]), .failed(TideStarter.failure)] {
            let pane = AppRoot(state: AppState(list: list)) { _ in }.pane
            XCTAssertLessThan(try ScenarioTests.brightness(pane, width: 400, height: 400)[2][2], sidebar - 0.02, "\(list)")
        }
    }
    #endif

    /// The split view's sidebar keeps its width up to the largest standard
    /// text size, and widens at the accessibility sizes, so a title's words
    /// stay whole under the check.
    func testTheSidebarWidensOnlyAtAccessibilitySizes() {
        XCTAssertEqual(AppRoot.sidebarWidth(.xxxLarge), AppRoot.sidebarWidth(.large))
        XCTAssertEqual(AppRoot.sidebarWidth(.large).ideal, 280)
        XCTAssertGreaterThan(AppRoot.sidebarWidth(.accessibility1).min, AppRoot.sidebarWidth(.large).max)
    }

    #if os(macOS)
    /// The sidebar is the bar's own color, or nearly: an edge all round it
    /// shows the undo bar as one, in both appearances.
    @MainActor
    func testTheUndoBarHasAnEdgeOfAnotherColorInTheSidebar() throws {
        try UndoTests.undoBarHasAnEdge("sidebar") {
            ItemListScreen(list: .loaded(TideStarter.sample), sidebar: true, undoable: true) { _ in }
        }
    }
    #endif
}
