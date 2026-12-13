import Foundation
import TideScene
import XCTest

@testable import TideHost

/// Input and observation through a session's own window: controls read from
/// the production views' accessibility elements, presses and typing that
/// run the views' own actions and bindings, frames answered in memory.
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
        XCTAssertEqual(shown.map(\.id), ["name", "secret", "submit", "status", "archived", "row:42", "row:7", "twin", "twin"])
        XCTAssertEqual(shown.map(\.role), ["textbox", "textbox", "button", "status", "button", "row", "row", "button", "button"])
        XCTAssertEqual(control("c", "row:7").rect, Rect(x: 0, y: 436, width: 390, height: 56))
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

    func testEnterSubmitsAFieldThroughTheViewsOwnSubmit() {
        ok(HostCommand(.open, session: "t", scenario: "list-loaded"))
        let reply = ok(HostCommand(.type, session: "t", target: "tasks.draft", text: "Milk\u{E007}"))
        XCTAssertEqual(reply.actions?.last, .object(["add": .object([:])]))
        XCTAssertEqual(control("t", "task-1").label, "Milk")
        XCTAssertTrue(reply.changed!.contains("task-1"))
    }

    func testAShotIsAnsweredInMemoryWithItsSessionAndWrittenNowhere() throws {
        ok(HostCommand(.open, session: "c", scenario: "moonlight.conformance"))
        let scratch = HostTests.standins.appendingPathComponent("loads")
        func pngs() throws -> Set<String> {
            Set(try FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path).filter { $0.hasSuffix(".png") })
        }
        let before = try FileManager.default.contentsOfDirectory(atPath: scratch.path)
        let pngsBefore = try pngs()
        let whole = ok(HostCommand(.shot, session: "c"))
        let png = Data(base64Encoded: whole.png!)!
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        XCTAssertEqual(whole.session?.scenario, "moonlight.conformance")
        let part = Data(base64Encoded: ok(HostCommand(.shot, session: "c", target: "row:7")).png!)!
        XCTAssertLessThan(part.count, png.count)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: scratch.path), before)
        XCTAssertEqual(try pngs(), pngsBefore)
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
