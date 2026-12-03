import SwiftUI

/// 「恋の視線センサー」アプリのエントリーポイント
@main
struct LoveGazeSensorApp: App {
    var body: some Scene {
        WindowGroup {
            GazeDiagnosticView()
        }
    }
}
