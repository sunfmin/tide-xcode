import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The direction the platform lays out and draws an app in: its language's,
/// read once as it starts. SwiftUI's environment reaches neither a Mac
/// window's title bar and toolbar nor the natural alignment of a field's
/// text; on iOS the window's traits reach all but a field's prompt (its
/// typed text starts where its own letters do, in any language). A host
/// draws variants of either direction in one process, so what asks for the
/// app's direction (macOS and iOS 27.2) is answered that of the variant
/// being drawn: an Arabic variant's frame is then that of the app on a
/// device or a Mac set to Arabic.
@MainActor
enum AppDirection {
    /// Answers `direction` from now on: each canvas says its own
    /// before it lays out or draws.
    static func use(_ direction: LayoutDirection) {
        _ = available
        guard rightToLeft != (direction == .rightToLeft) else { return }
        #if os(iOS)
        // What another session's window has yet to draw is drawn in its own.
        CATransaction.flush()
        #endif
        rightToLeft = direction == .rightToLeft
    }

    #if os(macOS)
    /// Answers `direction` while `body` runs: AppKit lays out every
    /// window in any turn of the run loop, another session's among them.
    static func using(_ direction: LayoutDirection, _ body: () -> Void) {
        let before = rightToLeft
        use(direction)
        body()
        rightToLeft = before
    }
    #endif

    /// Set on the main thread; text laid out off it reads it too.
    nonisolated(unsafe) private static var rightToLeft = false

    /// Whether this system asks there: without it a right-to-left variant's
    /// title bar, toolbar and fields on a Mac, and its fields' prompts on
    /// iOS, stay left to right. Teaches, once, the class methods asked to
    /// answer `rightToLeft`: on a Mac the application's default direction,
    /// which views, controls and constraints take, and on both that of text
    /// naming none. 1 is right to left in both's enums.
    static let available: Bool = {
        let answer: @convention(block) (AnyObject) -> Int = { _ in rightToLeft ? 1 : 0 }
        var asked = [class_getClassMethod(NSParagraphStyle.self, NSSelectorFromString("_defaultWritingDirection"))]
        #if os(macOS)
        asked.append(class_getClassMethod(NSApplication.self, NSSelectorFromString("_defaultUserInterfaceLayoutDirection")))
        #endif
        let found = asked.compactMap { $0 }
        for method in found { method_setImplementation(method, imp_implementationWithBlock(answer)) }
        return found.count == asked.count
    }()
}
