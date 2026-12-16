import Foundation
import TideScene
import XCTest

@testable import TideHost

/// Input and observation through a session's own window: controls read from
/// the production views' accessibility elements, presses and typing that
/// run the views' own actions and bindings, frames answered in memory.
extension HostCommand {
    /// A wheel scroll of `dy` points at `x, y` in `session`.
    init(wheel x: Double, _ y: Double, dy: Double, session: String) {
        self.init(.wheel, session: session)
        (self.x, self.y, self.dy) = (x, y, dy)
    }
}

extension HostTests {
    func controls(_ session: String) -> [Control] {
        ok(HostCommand(.controls, session: session)).controls!
    }

    func control(_ session: String, _ id: String) -> Control {
        controls(session).first { $0.id == id }!
    }

    func testTheConformanceSceneIsDrawnAtTheProfilesPlacesAndTranslated() {
        ok(HostCommand(.open, session: "c", scenario: "moonlight.conformance"))
        let shown = controls("c")
        let messages = (1...5).map { "message:\($0)" }
        XCTAssertEqual(shown.map(\.id), ["name", "secret", "submit", "status", "archived", "row:42", "row:7", "twin", "twin", "feed"] + messages)
        XCTAssertEqual(shown.map(\.role), ["textbox", "textbox", "button", "status", "button", "row", "row", "button", "button", "list"] + messages.map { _ in "row" })
        XCTAssertEqual(control("c", "row:7").rect, Rect(x: 0, y: 436, width: 390, height: 56))
        XCTAssertEqual(control("c", "submit").rect, Rect(x: 16, y: 220, width: 358, height: 44))
        XCTAssertTrue(control("c", "feed").traits.contains("scrollable"))
        XCTAssertEqual(shown.filter { !$0.traits.contains("offscreen") }.map(\.id).filter { $0.hasPrefix("message:") }, ["message:1", "message:2", "message:3"],
                       "a row outside the shown part of its scroll container is offscreen")
        ok(HostCommand(wheel: 20, 580, dy: 112, session: "c"))
        XCTAssertEqual(control("c", "message:5").rect, Rect(x: 0, y: 672, width: 390, height: 56), "a wheel moves the container's content")
        XCTAssertTrue(control("c", "message:2").traits.contains("offscreen"))
        XCTAssertNotNil(host.handle(HostCommand(wheel: 26, 230, dy: 50, session: "c")).error, "nothing scrolls outside a scroll container")
        ok(HostCommand(wheel: 20, 580, dy: -1120, session: "c"))
        XCTAssertEqual(control("c", "message:1").rect.y, 560, "a scroll is held to the content")
        let observed = ok(HostCommand(.controls, session: "c"))
        XCTAssertEqual(observed.bounds?.width, 390)
        XCTAssertEqual(observed.textSize, "large", "the session's text size, an observation's text category")
        XCTAssertNotNil(observed.approximations, "what its frame does not show, an observation's limitations")
        XCTAssertEqual(control("c", "submit").label, "Sign in")
        XCTAssertTrue(control("c", "archived").traits.contains("disabled"))
        XCTAssertTrue(control("c", "secret").traits.contains("secure"))
        ok(HostCommand(.variant, session: "c", variant: "zh-Hans"))
        XCTAssertEqual(control("c", "submit").label, "登录")
        XCTAssertEqual(controls("c").map(\.id), shown.map(\.id), "semantic IDs survive translation")
        XCTAssertEqual(ok(HostCommand(.catalog)).catalogs!.map(\.prototype), ["Tasks", "Moonlight conformance"])
    }

    func testInputRunsTheViewsOwnActionsAndNamesWhatChanged() {
        ok(HostCommand(.open, session: "c", scenario: "moonlight.conformance"))
        let typed = ok(HostCommand(.type, session: "c", target: "name", text: "alice"))
        XCTAssertEqual(typed.changed, ["name"])
        XCTAssertEqual(typed.actions?.last, .object(["name": .object(["_0": .string("alice")])]))
        XCTAssertEqual(control("c", "name").value, "alice")
        ok(HostCommand(.type, session: "c", target: "secret", text: "hunter2"))
        XCTAssertNil(control("c", "secret").value, "a secure field's text is never read out")
        XCTAssertEqual(typed.session?.presentation.focus, "name")

        let pressed = ok(HostCommand(.press, session: "c", target: "submit"))
        XCTAssertEqual(pressed.actions, [.object(["submit": .object([:])])])
        XCTAssertEqual(pressed.changed, ["status", "submit"])
        XCTAssertEqual(control("c", "status").value, "Signed in as alice")
        XCTAssertTrue(control("c", "submit").traits.contains("selected"))

        let refused = host.handle(HostCommand(.press, session: "c", target: "archived"))
        XCTAssertEqual([refused.refusal, host.handle(HostCommand(.type, session: "c", target: "submit", text: "x")).refusal], [.notInteractable, .notInteractable])
        XCTAssertEqual(host.handle(HostCommand(.press, session: "c", target: "twin", index: 2)).refusal, .missingTarget)
        ok(HostCommand(.press, session: "c", target: "twin", index: 1))
        ok(HostCommand(.clear, session: "c", target: "name"))
        XCTAssertEqual(control("c", "name").value, "")
    }

    /// An input answers once the window shows its effect: the two
    /// inspections after it read the tree it answered.
    func testAnInputAnswersTheSettledTreeThatTheInspectionsAfterItRead() {
        ok(HostCommand(.open, session: "c", scenario: "moonlight.conformance"))
        for command in [
            HostCommand(.type, session: "c", target: "name", text: "Plan the first two screens"),
            HostCommand(.press, session: "c", target: "submit"),
            HostCommand(.clear, session: "c", target: "name"),
            HostCommand(.type, session: "c", target: "name", text: "alice"),
        ] {
            let answered = ok(command).controls
            let (first, second) = (controls("c"), controls("c"))
            XCTAssertEqual(first, answered, "\(command.command) \(command.target ?? "")")
            XCTAssertEqual(second, first, "\(command.command) \(command.target ?? "")")
        }
        XCTAssertEqual(control("c", "name").value, "alice")
    }

    func testARowIsPressedByItsIdentityWhereverItIsAndScrolledToFirst() {
        ok(HostCommand(.open, session: "t", scenario: "list-long"))
        XCTAssertTrue(control("t", "task-40").traits.contains("offscreen"))
        let opened = ok(HostCommand(.press, session: "t", target: "task-40"))
        XCTAssertEqual(opened.actions, [.object(["open": .object(["id": .string("task-40")])])])
        XCTAssertEqual(opened.session?.screen, "detail")

        ok(HostCommand(.open, session: "u", scenario: "list-loaded"))
        let before = control("u", "task-report").rect
        ok(HostCommand(.press, session: "u", target: "task-groceries"))
        ok(HostCommand(.press, session: "u", target: "detail.delete"))
        XCTAssertNotEqual(control("u", "task-report").rect.y, before.y, "the row moved up")
        XCTAssertEqual(ok(HostCommand(.press, session: "u", target: "task-report")).actions, [.object(["open": .object(["id": .string("task-report")])])])
    }

    /// A row only its list's selection opens: its title takes no press.
    func testAPressSelectsTheRowOfASelectableListAndOpensItsDetail() throws {
        ok(HostCommand(.open, session: "t", scenario: "list-selection"))
        let before = try Pixels(capture("t", "before").path)
        for id in ["task-report", "task-groceries"] {
            let pressed = ok(HostCommand(.press, session: "t", target: id))
            XCTAssertEqual(pressed.actions, [.object(["open": .object(["id": .string(id)])])])
            XCTAssertEqual(pressed.session?.screen, "detail")
            XCTAssertTrue(pressed.changed!.contains("detail.title"))
            let drawn = try Pixels(capture("t", id).path)
            XCTAssertEqual(controls("t").filter { $0.role == "row" && drawn.refills($0, since: before) }.map(\.id), [id], "its row alone is drawn selected")
        }
        XCTAssertEqual(control("t", "detail.title").label, "Buy groceries")
        XCTAssertEqual(ok(HostCommand(.press, session: "t", target: "task-groceries")).actions, [], "selected already")
    }

    /// A press no control takes is refused: a row its list does not let
    /// select, a text.
    func testAPressNothingTakesIsRefused() {
        ok(HostCommand(.open, session: "t", scenario: "list-selection"))
        ok(HostCommand(.press, session: "t", target: "task-report"))
        for id in ["task-dentist", "detail.title"] {
            let refused = host.handle(HostCommand(.press, session: "t", target: id))
            XCTAssertEqual(refused.refusal, .notInteractable, id)
            XCTAssertEqual(refused.error, "\(id) took no press: it has no action of its own, and no list selects its row")
        }
    }

    func testEnterSubmitsAFieldThroughTheViewsOwnSubmit() {
        ok(HostCommand(.open, session: "t", scenario: "list-loaded"))
        let reply = ok(HostCommand(.type, session: "t", target: "tasks.draft", text: "Milk\u{E007}"))
        XCTAssertEqual(reply.actions?.last, .object(["add": .object([:])]))
        XCTAssertEqual(control("t", "task-1").label, "Milk")
        XCTAssertTrue(reply.changed!.contains("task-1"))
    }

    func testTypingIntoAnUnfocusedToolbarFieldKeepsEveryCharacter() {
        ok(HostCommand(.open, session: "t", scenario: "list-sidebar", variant: "mac-light"))
        XCTAssertNil(ok(HostCommand(.inspect, session: "t")).session?.presentation.focus, "the field is not focused yet")
        ok(HostCommand(.type, session: "t", target: "tasks.draft", text: "Pick up"))
        XCTAssertEqual(control("t", "tasks.draft").value, "Pick up")
        ok(HostCommand(.press, session: "t", target: "tasks.add"))
        XCTAssertEqual(control("t", "task-1").label, "Pick up")
    }

    func testAShotIsAnsweredInMemoryWithItsSessionAndWrittenNowhere() throws {
        ok(HostCommand(.open, session: "c", scenario: "moonlight.conformance"))
        // The host under test writes only under its scratch: that tree is
        // judged, never the user's temporary directory, which every process
        // on the host shares and which TMPDIR does not move.
        let scratch = HostTests.standins.appendingPathComponent("loads")
        func written() throws -> [String] {
            try FileManager.default.subpathsOfDirectory(atPath: scratch.path).sorted()
        }
        let before = try written()
        let whole = ok(HostCommand(.shot, session: "c"))
        let png = Data(base64Encoded: whole.png!)!
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        XCTAssertEqual(whole.session?.scenario, "moonlight.conformance")
        let part = Data(base64Encoded: ok(HostCommand(.shot, session: "c", target: "row:7")).png!)!
        XCTAssertLessThan(part.count, png.count)
        XCTAssertEqual(try written(), before)
    }

    func testAWheelScrollsTheListUnderThePointOnly() {
        ok(HostCommand(.open, session: "t", scenario: "list-long"))
        let top = control("t", "task-01").rect
        ok(HostCommand(.wheel, session: "t", text: nil).with { $0.x = 100; $0.y = 300; $0.dy = 400 })
        XCTAssertTrue(control("t", "task-01").traits.contains("offscreen") || control("t", "task-01").rect.y < top.y)
        XCTAssertEqual(host.handle(HostCommand(.wheel, session: "t").with { $0.x = 100; $0.y = 20 }).refusal, .missingTarget)
    }
}

extension HostCommand {
    func with(_ change: (inout HostCommand) -> Void) -> HostCommand {
        var copy = self
        change(&copy)
        return copy
    }
}

extension Pixels {
    /// Whether the row a control's text is in is filled anew since `before`,
    /// just beside the text: a selected one's shade moves by 0.11 on the
    /// iPad, and by 0.03 that of the whole sidebar as the detail opens.
    func refills(_ control: Control, since before: Pixels) -> Bool {
        func beside(_ pixels: Pixels) -> RGB {
            pixels.within(x: Double(control.rect.x) - 4, y: Double(control.rect.y + control.rect.height / 2), width: 1, height: 1)[0]
        }
        return abs(beside(self).green - beside(before).green) > 0.06
    }
}
