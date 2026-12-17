#if os(iOS)
import Foundation
import UIKit

/// iPhone Duo's hinge, in its simulator: no simctl, Simulator or DeviceHub
/// command folds one, so the app asks SpringBoard itself, through
/// SpringBoardServices' `SBSDisplayToolService`, which answers a client that
/// holds `com.apple.springboard.sbdisplay.service`; the simulator's app is
/// linked with it (`IOSHost.linked`). The hinge is swept to the position
/// asked, the device turned as asked, and the app's scene moves to the
/// display that shows then (docs/adr/0071-iphone-duo-unfolds-in-its-simulator.md).
@MainActor
enum Hinge {
    /// Stands the device so that `scene`'s screen is `size` points, its
    /// inner display, unfolded, or its outer one, folded, each upright or
    /// turned as `size` stands. Nothing is asked when it is already, or no
    /// SpringBoard answers (an iPhone, a device); a capture's approximations
    /// say when it is not.
    static func stand(_ scene: UIWindowScene, at size: CGSize) {
        if scene.screen.bounds.size == size { return }
        // The inner display's shorter side is 669 pt, the outer's 466. Each
        // stands upright as the other lies: the inner display is 951 × 669
        // with the device upright, and 669 × 951 with it on its side.
        let open = min(size.width, size.height) >= 600
        let turned = open == (size.height > size.width)
        // A sweep to where the hinge is turns nothing: when one leaves the
        // screen as it was, the hinge is swept away and back.
        for position in [open, !open, open].map({ $0 ? 1.0 : 0.0 }) {
            guard sweep(to: position, turned: turned) else { return }
            // The scene moves to the other display as the reply comes, or a
            // moment after.
            if wait(until: { scene.screen.bounds.size == size }) { return }
        }
    }

    /// Sweeps the hinge to `position`, 0 closed, 1 open, the device turned
    /// (on its left side) or upright: answers whether SpringBoard swept it.
    private static func sweep(to position: Double, turned: Bool) -> Bool {
        guard let service, let swap = service.method(for: selector) else { return false }
        // SpringBoardServices' SBFDisplayToolSwapSettings, `{qdqqBqdd}`: an
        // unspecified mode, the seconds the sweep takes, the device's
        // orientation (UIDeviceOrientation), its hinge profile (0, the
        // selected one), whether the reply waits for the sweep, whether a
        // position is given, the position, and an unused tail. As a struct
        // wider than 16 bytes it is passed by its address (arm64).
        var settings: (Int64, Double, Int64, Int64, Int64, Int64, Double, Double) =
            (0, 0.6, turned ? Int64(UIDeviceOrientation.landscapeLeft.rawValue) : Int64(UIDeviceOrientation.portrait.rawValue), 0, 1, 1, position, 0)
        let reply = Reply()
        let call = unsafeBitCast(swap, to: (@convention(c) (NSObject, Selector, UnsafeRawPointer, @escaping @convention(block) (NSError?) -> Void) -> Void).self)
        withUnsafeBytes(of: &settings) { call(service, selector, $0.baseAddress!, { reply.finish($0) }) }
        return wait(until: { reply.swept != nil }) && reply.swept == true
    }

    /// Whether `done` holds within `bound` seconds, the main run loop turning
    /// meanwhile, where the reply and the scene's move come.
    private static func wait(until done: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(Hinge.bound)
        while !done(), Date() < deadline { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02)) }
        return done()
    }

    /// The seconds a sweep's reply, and then the move it makes, are each
    /// waited for: a sweep took 1.3 s, its reply waiting for it (2026-12-18).
    static let bound = 5.0

    private static let selector = NSSelectorFromString("swapDisplayWithSettings:completionHandler:")

    /// SpringBoard's display tool service: kept for the app's life, as one
    /// released uninvalidated stops the app. None outside a simulator of
    /// iOS 27.3 or later, which lacks the class.
    private static let service: NSObject? = {
        dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW)
        guard let type = NSClassFromString("SBSDisplayToolService") as? NSObject.Type else { return nil }
        let service = type.init()
        return service.responds(to: selector) ? service : nil
    }()

    /// The reply to a sweep, from SpringBoardServices' queue: none yet,
    /// swept, or refused.
    private final class Reply: @unchecked Sendable {
        private let lock = NSLock()
        private var answer: Bool?
        func finish(_ error: NSError?) { lock.withLock { answer = error == nil } }
        var swept: Bool? { lock.withLock { answer } }
    }
}
#endif
