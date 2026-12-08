import SwiftUI
import UIKit

final class TakeoverAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 关键修复：在 App 进程刚被后台 Push-to-Start 唤醒时立刻启动令牌监听，
        // 不再依赖前台 ContentView 挂载，确保新 Activity 的 update token 0.5 秒内同步给 Mac mini！
        Task { @MainActor in
            _ = TakeoverManager.shared
        }
        return true
    }
}

@main
struct KnetAITakeoverApp: App {
    @UIApplicationDelegateAdaptor(TakeoverAppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
