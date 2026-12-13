import CoreGraphics
import XCTest

@testable import TideHost

/// The decisions a canvas makes of each element it finds, without a
/// window: what text it carries, whether a split view's primary column is
/// a sidebar, and which views are containers.
final class EvidenceTests: XCTestCase {
    func testATextFieldCarriesItsInputsTextAndATextItsLabel() {
        XCTAssertEqual(Evidence.text(role: "text_field", input: "typed", label: "Name"), "typed")
        XCTAssertNil(Evidence.text(role: "text_field", input: nil, label: "Name"))
        XCTAssertEqual(Evidence.text(role: "text", input: "typed", label: "Hello"), "Hello")
        XCTAssertNil(Evidence.text(role: "button", input: "typed", label: "OK"))
    }

    func testAPrimaryColumnIsASidebarOnlyWhenShownNarrowerThanTheWindow() {
        let window = CGRect(x: 0, y: 0, width: 1000, height: 700)
        XCTAssertEqual(
            Evidence.sidebar(CGRect(x: 0, y: -20, width: 320, height: 800), in: window),
            CGRect(x: 0, y: 0, width: 320, height: 700)
        )
        XCTAssertNil(Evidence.sidebar(CGRect(x: 0, y: 0, width: 1000, height: 700), in: window))
        XCTAssertNil(Evidence.sidebar(CGRect(x: -330, y: 0, width: 320, height: 700), in: window))
    }

    func testContainersAreTheControllersViewScrollViewsThatAreNoTextViewAndCells() {
        func container(_ controllersView: Bool = false, scroll: Bool = false, text: Bool = false, cell: Bool = false) -> Bool {
            Evidence.isContainer(controllersView: controllersView, scrollView: scroll, textView: text, cell: cell)
        }
        XCTAssertTrue(container(true))
        XCTAssertTrue(container(scroll: true))
        XCTAssertTrue(container(cell: true))
        XCTAssertFalse(container(scroll: true, text: true))
        XCTAssertFalse(container())
    }
}
