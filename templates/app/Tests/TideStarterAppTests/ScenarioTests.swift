import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideStarterApp

/// The app's behaviour, whatever shape its first screen takes and whichever
/// of the starter's flows it keeps: its scenarios, opening an item, the
/// window's title, toolbar and least size, the states with no items, the
/// catalog. Each flow an app may delete (ADR 0093) has its tests in a file of
/// its own, deleted whole with it: the editor sheet's `EditorTests`, the undo
/// bar's `UndoTests`, the recovery's `RecoveryTests`, the to-do's tick's
/// (`Item.done`, `toggle`) `TickTests`. The to-do list's own
/// layout, its sidebar's rows and the pane beside them, is
/// `StarterListTests`', which an app whose first screen takes the wide place
/// deletes with the list (`tide-xcode help design`, `wide`). This file holds
/// none of those, so it passes unedited without them.
final class ScenarioTests: XCTestCase, ReadsTheSample {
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

    func testOpeningAnItemTheListDoesNotHoldChangesNothing() {
        var run = TideStarter.scenarios.first { $0.id == "list-loaded" }!.start
        run.send(.open(id: "gone"))
        XCTAssertEqual(run.state.path, [])
    }

    /// The opened item shows more than its row: its detail says, as text,
    /// something the list does not, and holds no field but a conversation's
    /// docked reply (`unread(_:saying:)`). The starter's is the
    /// note, said where an item has one; an item with none still opens to
    /// more than its row, as an app's own facts may stand in the note's
    /// place (a sign's code and look-alikes).
    func testTheOpenedItemShowsMoreThanItsRow() {
        let list = TideStarter.semantics(of: AppState(list: .loaded(TideStarter.sample))).map(\.label)
        for item in TideStarter.sample {
            let said = TideStarter.semantics(of: AppState(path: [.detail(item.id)], list: .loaded(TideStarter.sample)))
            XCTAssertNil(Self.unread(said, saying: [item.title, item.note]), item.id)
            let more = said.filter { text in text.role == "text" && !text.label.isEmpty && !list.contains { $0.contains(text.label) } }
            XCTAssertFalse(more.isEmpty, "\(item.id): the opened item says nothing as text that its row does not")
            if !item.note.isEmpty {
                XCTAssertEqual(said.first { $0.id == StarterID.note }?.label, item.note, item.id)
                XCTAssertFalse(list.contains { $0.contains(item.note) }, "\(item.id): the list does not say the note")
            }
        }
    }

    /// Why `said`, an opened item's semantics, is not read, or nil where it
    /// is. An opened item is read and holds no field (ADR 0087), but for a
    /// conversation's next turn, docked at the thread's foot (`tide-xcode
    /// help screens`, A conversation): one field, after every title and
    /// text, only its buttons (Send) after it, its label a prompt or a
    /// draft, none of `words`, the item's own. A field among the facts, a
    /// second one, or one that holds the item's words is an editor inline:
    /// its editing waits behind Edit or in a sheet.
    static func unread(_ said: [SemanticItem], saying words: [String]) -> String? {
        let fields = said.indices.filter { said[$0].role == "field" }
        guard let field = fields.first else { return nil }
        if fields.count > 1 {
            return "the opened item is read: \(fields.count) fields, where only a conversation's reply is docked at its foot"
        }
        let after = said[(field + 1)...]
        if after.isEmpty || after.contains(where: { $0.role != "button" }) {
            return "the opened item is read: \(said[field].id) is no docked reply, after every text with only its send after it"
        }
        if words.contains(where: { !$0.isEmpty && $0 == said[field].label }) {
            return "the opened item is read: \(said[field].id) holds the item's own words, an editor inline"
        }
        return nil
    }

    /// A thread's reply docked at its foot is read as such; an opened item
    /// whose facts are fields is not, wherever they stand.
    func testOnlyAConversationsDockedReplyIsAFieldOfAnOpenedItem() {
        func shown(_ roles: [(String, String)]) -> [SemanticItem] {
            roles.enumerated().map { SemanticItem(String($0.offset), role: $0.element.0, label: $0.element.1) }
        }
        let words = ["Mira's rug", "Wool, 2 by 3 m"]
        let read: [[(String, String)]] = [
            [("title", "Mira's rug"), ("text", "Wool, 2 by 3 m")],
            [("title", "Mira's rug"), ("text", "Is it ready?"), ("text", "On Friday."), ("field", "Reply"), ("button", "Send")],
        ]
        for roles in read {
            XCTAssertNil(Self.unread(shown(roles), saying: words), "\(roles)")
        }
        let editors: [[(String, String)]] = [
            [("title", "Mira's rug"), ("field", "Title"), ("field", "Note"), ("button", "Save")],
            [("title", "Mira's rug"), ("field", "Reply"), ("text", "On Friday."), ("button", "Send")],
            [("title", "Mira's rug"), ("text", "On Friday."), ("field", "Reply")],
            [("title", "Mira's rug"), ("text", "On Friday."), ("field", "Reply"), ("button", "Send"), ("field", "Reply")],
            [("title", "Mira's rug"), ("text", "On Friday."), ("field", "Wool, 2 by 3 m"), ("button", "Save")],
        ]
        for roles in editors {
            XCTAssertNotNil(Self.unread(shown(roles), saying: words), "\(roles)")
        }
    }

    #if os(macOS)
    /// The Mac window is titled as the root says (`AppRoot.windowTitle(in:)`,
    /// the starter's the item beside the list), and by the list with nil; its toolbar holds the same items in every scenario, the +
    /// among them: none comes or goes as loading ends, but for the way back
    /// from a drawing's opened part (`uneven(_:)`).
    @MainActor
    func testEveryScenariosWindowIsTitledByWhatItShowsUnderOneToolbar() {
        let shown = TideStarter.scenarios.map { ($0.id, $0.finish.state) }
        var toolbars: [Toolbar] = []
        for (id, state) in shown {
            // Derived from what the scenario ends on, not from its id, by the
            // root's own notion of the window's title: a scenario an app adds
            // that ends on an opened item, an app that opens its first item
            // first, or a one-thread conversation titled by its thread, is
            // held to what `AppRoot.windowTitle(in:)` answers.
            let title = AppRoot.windowTitle(in: state) ?? String(localized: StarterWord.items)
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
            toolbars.append(Toolbar(id: id, opened: !state.path.isEmpty, leading: window.toolbar?.items.map(\.isNavigational) ?? []))
        }
        XCTAssertNil(Self.uneven(toolbars))
    }

    /// A scenario's toolbar: whether an item is opened in it, and for each
    /// of its items, in order, whether it stands at the leading end, before
    /// the title (`.navigation`).
    struct Toolbar {
        let id: String, opened: Bool, leading: [Bool]
    }

    /// How `toolbars` differ, or nil where they are one. Those with an item
    /// opened may all hold one more than the rest, first at the leading end:
    /// the way back from a part opened in its drawing (`tide-xcode help
    /// screens`, The opened part of a drawing). Never the only one: a window
    /// with no item has no toolbar, and its title bar grows as one comes.
    static func uneven(_ toolbars: [Toolbar]) -> String? {
        let opened = Set(toolbars.filter(\.opened).map(\.leading)), rest = Set(toolbars.filter { !$0.opened }.map(\.leading))
        let back = Set(rest.map { [true] + $0 })
        if opened.union(rest).count == 1 || rest.count == 1 && rest != [[]] && opened == back { return nil }
        return "a toolbar item comes or goes between scenarios: \(toolbars.map { "\($0.id) \($0.leading.count)" })"
    }

    /// The way back comes with the opened part; nothing else comes or goes.
    func testOnlyTheWayBackFromAnOpenedPartComesAndGoes() {
        func differ(_ first: [Bool], _ loading: [Bool], _ opened: [Bool], _ other: [Bool]) -> Bool {
            Self.uneven([
                Toolbar(id: "list-loaded", opened: false, leading: first), Toolbar(id: "list-loading", opened: false, leading: loading),
                Toolbar(id: "detail", opened: true, leading: opened), Toolbar(id: "detail-other", opened: true, leading: other),
            ]) != nil
        }
        XCTAssertFalse(differ([false], [false], [false], [false]), "Hide Inspector, in every state")
        XCTAssertFalse(differ([false], [false], [true, false], [true, false]), "the way back")
        XCTAssertFalse(differ([], [], [], []), "no toolbar at all")
        XCTAssertTrue(differ([], [], [true], [true]), "the bar grows as the way back comes")
        XCTAssertTrue(differ([false], [], [true, false], [true, false]), "+ comes as loading ends")
        XCTAssertTrue(differ([false], [false], [true], [true]), "+ goes as the way back comes")
        XCTAssertTrue(differ([false], [false], [false, false], [false, false]), "another item comes with the part")
        XCTAssertTrue(differ([false], [false], [true, true, false], [true, true, false]), "one beside the way back")
        XCTAssertTrue(differ([false], [false], [true, false], [false]), "a part without its way back")
        XCTAssertTrue(differ([true, false], [true, false], [false], [false]), "a way back with nothing open")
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

    /// The stack shows a failure alone, in the middle of the screen, never a
    /// row under the title. An app whose first screen is a drawing, whose
    /// states stay in it, deletes this test (`tide-xcode help screens`).
    @MainActor
    func testTheStackCentresAFailure() throws {
        let failed = try Self.stateInk(.failed(TideStarter.failure))
        // The renderer leaves out the button at its foot, so it sits high.
        XCTAssertEqual(failed.midY, 200, accuracy: 30)
    }

    /// The stack shows its empty list as it shows a failure: alone, in the
    /// middle of the screen, with a button or without one, as an app whose
    /// empty list opens nothing to add draws it (ADR 0093). The renderer
    /// leaves a button out, so the two are not compared where they stand:
    /// drawn 200 pt taller, a state centred in the stack moves down by half
    /// that, as the failure does, and one drawn from the top, or under a row
    /// that stays there, moves less. The to-do's empty state, where the items
    /// are the first screen: a tool of one value, whose empty state is its
    /// readout at zero under the title, and a drawing, whose empty state is
    /// itself, bare, delete this test (`tide-xcode help screens`).
    @MainActor
    func testTheStackCentresAnEmptyListAsAFailure() throws {
        let failure = ListPhase.failed(TideStarter.failure), none = ListPhase.loaded([])
        let failed = try Self.stateInk(failure), empty = try Self.stateInk(none)
        let failedMoves = try Self.stateInk(failure, height: 600).midY - failed.midY
        let emptyMoves = try Self.stateInk(none, height: 600).midY - empty.midY
        XCTAssertEqual(empty.midX, failed.midX, accuracy: 4)
        XCTAssertEqual(failedMoves, 100, accuracy: 4, "the failure is centred in the stack")
        XCTAssertEqual(emptyMoves, failedMoves, accuracy: 4, "drawn 200 pt taller, the empty list moves \(emptyMoves) pt, the failure \(failedMoves): centred, it moves as far")
    }

    /// Where the list screen in that state draws anything at 300 × 400, or
    /// at 300 wide and that height.
    @MainActor
    static func stateInk(_ list: ListPhase, height: CGFloat = 400) throws -> CGRect {
        let screen = ItemListScreen(list: list) { _ in }
        let drawn = try ink(screen, width: 300, height: height)
        let why = try drawn == nil ? unfit(screen) : ""
        return try XCTUnwrap(drawn, "\(list) \(why)")
    }

    /// A state too tall for 300 × 400 is said to be, with how much shorter
    /// the picture over its words is to be: that much shorter, it fits.
    @MainActor
    func testAStateTooTallSaysHowMuchShorterItsPictureIsToBe() throws {
        func state(_ picture: CGFloat) -> some View {
            ContentUnavailableView {
                Label { Text(verbatim: "Heading") } icon: { Color.green.frame(width: 100, height: picture) }
            } description: { Text(verbatim: "One\nTwo\nThree") } actions: { Button("Again") {}.buttonStyle(.borderedProminent) }
        }
        let said = try Self.unfit(state(240))
        let over = try XCTUnwrap(said.firstMatch(of: #/at least (\d+) pt shorter/#).flatMap { Double($0.1) }, said)
        XCTAssertTrue(said.contains("does not fit 300 × 400"), said)
        XCTAssertNotNil(try Self.ink(state(240 - over), width: 300, height: 400), said)
        XCTAssertNotNil(try Self.ink(state(Self.tallestPicture), width: 300, height: 400))
        XCTAssertNil(try Self.ink(state(250 - over), width: 300, height: 400), said)
        XCTAssertEqual(try Self.unfit(EmptyView()), "draws nothing")
    }

    /// The tallest picture that fits at 300 × 400 over a heading of one line,
    /// a sentence of three and a button, in points.
    static let tallestPicture: CGFloat = 210

    /// Why `state` draws nothing at 300 × 400. One that does not fit scrolls,
    /// and `ImageRenderer` draws no `ScrollView`'s content: it is drawn
    /// taller, 10 points at a time, until it fits.
    @MainActor
    static func unfit(_ state: some View) throws -> String {
        guard try ink(state, width: 300, height: 1200) != nil, let needs = try stride(from: CGFloat(410), through: 1200, by: 10).first(where: {
            try ink(state, width: 300, height: $0) != nil
        }) else { return "draws nothing" }
        return "does not fit 300 × 400, where it scrolls: it needs \(Int(needs)) pt of height. Make the picture over its words "
            + "at least \(Int(needs) - 400) pt shorter, or its words fewer: \(Int(tallestPicture)) pt fits over a one-line heading, a three-line sentence and a button "
            + "(`tide-xcode help design`)"
    }

    /// A loading message of more than one line, as a translation is, keeps
    /// each line centred under its spinner, whatever picture of the app's own
    /// stands over it. The words are the test's own, so the app's may change,
    /// and broken by hand, as a picture's width may set where they wrap.
    @MainActor
    func testAWrappedLoadingMessageIsCentred() throws {
        for (message, count) in [("Loading\nyour whole list…", 2), ("Loading every\nitem on your long list\nof things…", 3)] {
            let alone = try Self.messageLines(message, width: 320, height: 400)
            let pictured = try Self.messageLines(message, width: 320, height: 400) { status in
                VStack {
                    // Three rows of dots on a filled ground, off centre.
                    VStack { ForEach(0..<3, id: \.self) { _ in Circle().fill(.black).frame(width: 8, height: 8) } }
                        .frame(width: 160).background(.green).padding(.trailing, 40)
                    status
                }
            }
            for lines in [alone, pictured] {
                XCTAssertEqual(lines.count, count, "\(message): its lines")
                for line in lines { XCTAssertEqual(line.midX, 160, accuracy: 2, message) }
            }
        }
    }

    /// A loading message wider than its pane wraps inside a margin, as a
    /// failure's sentence does, to within a word: never at the pane's edges.
    @MainActor
    func testAWrappedLoadingMessageKeepsTheOtherStatesMargin() throws {
        let words = Array(repeating: "i", count: 200).joined(separator: " ")
        func widest(_ lines: [CGRect]) throws -> CGRect { try XCTUnwrap(lines.max { $0.width < $1.width }) }
        let loading = try widest(Self.messageLines(words, width: 320, height: 600))
        let failed = try widest(Self.lines(ListStatus(list: .failed(words)) { _ in }, width: 320, height: 600))
        XCTAssertGreaterThanOrEqual(loading.minX, DesignTokens.Spacing.m)
        XCTAssertLessThanOrEqual(loading.maxX, 320 - DesignTokens.Spacing.m)
        XCTAssertEqual(loading.minX, failed.minX, accuracy: 8)
        XCTAssertEqual(loading.maxX, failed.maxX, accuracy: 8)
    }

    /// The lines of the loading state's `message` alone, in a frame of that
    /// size: the ink gone once its text is clear, so an app's picture, in
    /// `ListStatus` or in what `placed` puts around it, is none of them.
    @MainActor
    static func messageLines(
        _ message: String, width: CGFloat, height: CGFloat, placed: (ListStatus) -> some View = { $0 }
    ) throws -> [CGRect] {
        func drawn(_ text: Text) throws -> [[CGFloat]] {
            try brightness(placed(ListStatus(list: .loading, loading: text) { _ in }), width: width, height: height)
        }
        let text = Text(verbatim: message)
        let (shown, clear) = (try drawn(text), try drawn(text.foregroundStyle(.clear)))
        return runs(width: shown.first?.count ?? 0, height: shown.count) { x, y in abs(shown[y][x] - clear[y][x]) > 0.2 }
    }

    /// Where `view` draws anything in a frame of that size, from its top
    /// left; nil where it draws nothing.
    @MainActor
    static func ink(_ view: some View, width: CGFloat, height: CGFloat) throws -> CGRect? {
        let lines = try lines(view, width: width, height: height)
        return lines.first.map { lines.reduce($0) { $0.union($1) } }
    }
    #endif

    /// A rectangle for each run of rows of `view` with ink, in a frame of
    /// that size, from the top: a line of text is one. Read row by row from
    /// the bitmap, with no array of its pixels: the taller frames `unfit`
    /// draws cost their drawing alone.
    @MainActor
    static func lines(_ view: some View, width: CGFloat, height: CGFloat) throws -> [CGRect] {
        try drawn(view, width: width, height: height) { width, height, brightness in
            runs(width: width, height: height) { x, y in brightness(y * width + x) < 0.8 }
        }
    }

    /// A rectangle for each run of rows with a pixel `inked`, from the top,
    /// each row read from its ends.
    private static func runs(width: Int, height: Int, _ inked: (Int, Int) -> Bool) -> [CGRect] {
        var lines: [CGRect] = []
        for y in 0..<height {
            guard let left = (0..<width).first(where: { inked($0, y) }),
                  let right = (left..<width).last(where: { inked($0, y) })
            else { continue }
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
        try drawn(view, width: width, height: height) { width, height, brightness in
            (0..<height).map { y in (0..<width).map { x in brightness(y * width + x) } }
        }
    }

    /// What `read` makes of `view` drawn in a frame of that size on white in
    /// the light scheme, given the bitmap's width and height and the
    /// brightness of its `n`th pixel, counted by rows from the top.
    @MainActor
    private static func drawn<T>(_ view: some View, width: CGFloat, height: CGFloat, _ read: (Int, Int, (Int) -> CGFloat) -> T) throws -> T {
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
        return read(image.width, image.height) { n in
            let pixel = n * 4
            return CGFloat(max(bytes[pixel], bytes[pixel + 1], bytes[pixel + 2])) / 255
        }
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
    /// have one: English plural forms ask no `en` of the other strings. A key
    /// marked `shouldTranslate: false` (a name) is lacked nowhere, as
    /// `tide-xcode check` reads it.
    func testPluralFormsInTheSourceLanguageAskNothingOfTheOtherStrings() throws {
        let catalog = """
            {"sourceLanguage": "en", "strings": {
              "%lld days": {"localizations": {
                "en": {"variations": {"plural": {
                  "one": {"stringUnit": {"state": "translated", "value": "%lld day"}},
                  "other": {"stringUnit": {"state": "translated", "value": "%lld days"}}}}},
                "fr": {}, "ja": {}}},
              "Add": {"localizations": {"fr": {}, "ja": {}}},
              "Nana": {"shouldTranslate": false, "localizations": {"ja": {}}},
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
    /// names, the source language aside; a string marked
    /// `shouldTranslate: false` lacks none.
    private static func untranslated(_ catalog: [String: Any]) -> [String] {
        let entries = catalog["strings"] as! [String: [String: Any]]
        let strings = entries.mapValues { Set(($0["localizations"] as? [String: Any] ?? [:]).keys) }
        let locales = strings.values.reduce(into: Set<String>()) { $0.formUnion($1) }
            .subtracting([catalog["sourceLanguage"] as! String])
        return strings.filter { entries[$0.key]!["shouldTranslate"] as? Bool != false }.flatMap { key, translated in
            locales.subtracting(translated).map { "\(key): \($0)" }
        }.sorted()
    }
}

/// What the starter's tests read of the sample, by whatever ids it gives its
/// items, so an app's own, of any size, keeps them green.
protocol ReadsTheSample {}

extension ReadsTheSample {
    /// The sample's first three items.
    var first: String { TideStarter.sample[0].id }
    var second: String { TideStarter.sample[1].id }
    var third: String { TideStarter.sample[2].id }

    /// The item the `detail` scenario opens, read from its own state, so
    /// an app's `detail` may open any item of its sample.
    var opened: String {
        guard case .detail(let id)? = TideStarter.scenarios.first(where: { $0.id == "detail" })!.state.path.last else {
            preconditionFailure("the detail scenario opens an item")
        }
        return id
    }
}
