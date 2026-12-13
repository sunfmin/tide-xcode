import SwiftUI
import TideStarterApp

/// The macOS app the StoreKit tests run in: StoreKit answers a test session
/// only inside an app (`tide-xcode help modules`). It shows nothing of its own.
@main
struct StoreKitHost: App {
    /// Every app that sells listens for transactions from its launch.
    private let updates = LivePurchaseClient.listenForUpdates()

    var body: some Scene {
        WindowGroup { Text(verbatim: "StoreKit test host") }
    }
}
