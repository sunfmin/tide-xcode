#if os(macOS)
import AppKit
import SwiftUI

/// The direction AppKit lays out and draws an app in: its language's, read
/// once as it starts. SwiftUI's environment reaches neither a window's title
/// bar and toolbar nor the natural alignment of a field's text. A host draws
/// variants of either direction in one process, so AppKit's views and its
/// text, which each ask for the app's (macOS 27.2), are answered that of the
/// variant being drawn: an Arabic variant's frame is then that of the app on
/// a Mac set to Arabic.
@MainActor
enum AppDirection {
    /// Answers `direction` from now on: each canvas says its own
    /// before it lays out or draws.
    static func use(_ direction: LayoutDirection) {
        _ = available
        rightToLeft = direction == .rightToLeft
    }

    /// Answers `direction` while `body` runs: AppKit lays out every
    /// window in any turn of the run loop, another session's among them.
    static func using(_ direction: LayoutDirection, _ body: () -> Void) {
        let before = rightToLeft
        use(direction)
        body()
        rightToLeft = before
    }

    /// Set on the main thread; text laid out off it reads it too.
    nonisolated(unsafe) private static var rightToLeft = false

    /// Whether this macOS asks there: without it a right-to-left variant's
    /// title bar, toolbar and fields stay left to right. Teaches, once, the
    /// two class methods asked to answer `rightToLeft`: the application's
    /// default direction, which views, controls and constraints take, and
    /// that of text naming none. 1 is right to left in both's enums.
    static let available: Bool = {
        let answer: @convention(block) (AnyObject) -> Int = { _ in rightToLeft ? 1 : 0 }
        let asked = [class_getClassMethod(NSApplication.self, NSSelectorFromString("_defaultUserInterfaceLayoutDirection")),
                     class_getClassMethod(NSParagraphStyle.self, NSSelectorFromString("_defaultWritingDirection"))].compactMap { $0 }
        for method in asked { method_setImplementation(method, imp_implementationWithBlock(answer)) }
        return asked.count == 2
    }()
}
#endif
