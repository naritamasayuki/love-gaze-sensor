import SwiftUI

/// 「恋の視線センサー」アプリのエントリーポイント
@main
struct LoveGazeSensorApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            GazeDiagnosticView()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                AdMobManager.shared.requestTrackingAndStartAds()
            }
        }
    }
}
