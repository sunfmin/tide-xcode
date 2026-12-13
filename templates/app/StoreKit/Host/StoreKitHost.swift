import SwiftUI

/// The macOS app the StoreKit tests run in: StoreKit answers a test session
/// only inside an app (`tide-xcode help modules`). It shows nothing of its own.
@main
struct StoreKitHost: App {
    var body: some Scene {
        WindowGroup { Text(verbatim: "StoreKit test host") }
    }
}
