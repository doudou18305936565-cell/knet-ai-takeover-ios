import ActivityKit
import Foundation
import SwiftUI

@MainActor
final class TakeoverManager: ObservableObject {
    static let shared = TakeoverManager()

    @Published var pushToStartTokenHex: String = ""
    @Published var activeActivityPushTokenHex: String = ""
    @Published var isLocalActivityRunning: Bool = false
    @Published var syncStatus: String = "等待获取系统推送令牌..."
    @Published var currentTaskTitle: String = "等待 Mac mini 指令"

    private var activeActivity: Activity<AITakeoverAttributes>?
    private var tokenMonitorTask: Task<Void, Never>?
    private var activityMonitorTask: Task<Void, Never>?

    private init() {
        startMonitoringTokens()
        restoreExistingActivities()
    }

    func startMonitoringTokens() {
        tokenMonitorTask?.cancel()
        tokenMonitorTask = Task {
            if #available(iOS 17.2, *) {
                for await tokenData in Activity<AITakeoverAttributes>.pushToStartTokenUpdates {
                    let hex = tokenData.map { String(format: "%02x", $0) }.joined()
                    await MainActor.run {
                        self.pushToStartTokenHex = hex
                        self.syncStatus = "已获取隔空启动令牌，正在同步 Mac..."
                    }
                    await self.syncTokensToMac()
                }
            }
        }

        activityMonitorTask?.cancel()
        activityMonitorTask = Task {
            for await activity in Activity<AITakeoverAttributes>.activityUpdates {
                // 一旦有新灵动岛启动，立刻销毁所有旧的残留 Activity，保证系统里永远最多 1 条！
                for existing in Activity<AITakeoverAttributes>.activities where existing.id != activity.id {
                    await existing.end(nil, dismissalPolicy: .immediate)
                }

                await MainActor.run {
                    self.activeActivity = activity
                    self.isLocalActivityRunning = (activity.activityState == .active)
                    self.currentTaskTitle = activity.content.state.taskName
                }

                // 如果创建时已有 pushToken，立刻先同步一次
                if let initialTok = activity.pushToken {
                    let hex = initialTok.map { String(format: "%02x", $0) }.joined()
                    await MainActor.run {
                        self.activeActivityPushTokenHex = hex
                    }
                    await self.syncTokensToMac()
                }

                Task {
                    for await state in activity.activityStateUpdates {
                        if state == .dismissed || state == .ended {
                            await MainActor.run {
                                if self.activeActivity?.id == activity.id {
                                    self.activeActivity = nil
                                    self.isLocalActivityRunning = false
                                    self.syncStatus = "灵动岛已自动熄灭（0 残留）"
                                }
                            }
                            break
                        }
                    }
                }

                Task {
                    for await updateToken in activity.pushTokenUpdates {
                        let hex = updateToken.map { String(format: "%02x", $0) }.joined()
                        await MainActor.run {
                            self.activeActivityPushTokenHex = hex
                        }
                        await self.syncTokensToMac()
                    }
                }
            }
        }
    }

    private func restoreExistingActivities() {
        let all = Activity<AITakeoverAttributes>.activities
        if let latest = all.last {
            activeActivity = latest
            isLocalActivityRunning = (latest.activityState == .active)
            currentTaskTitle = latest.content.state.taskName
            if let t = latest.pushToken {
                activeActivityPushTokenHex = t.map { String(format: "%02x", $0) }.joined()
                Task { await self.syncTokensToMac() }
            }
            if all.count > 1 {
                Task {
                    for old in all.dropLast() {
                        await old.end(nil, dismissalPolicy: .immediate)
                    }
                }
            }
        }
    }

    func startLocalPreview(
        taskName: String = "三线并发 · 极光控制台",
        actionDetail: String = "本机苹果 + 华为P50E + T3电脑同时运行中",
        phase: String = "running",
        activeCount: Int = 1,
        iphoneTask: String = "",
        huaweiTask: String = "",
        t3Count: Int = 0
    ) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            syncStatus = "请在系统设置中开启「实时活动」权限"
            return
        }
        Task {
            for act in Activity<AITakeoverAttributes>.activities {
                await act.end(nil, dismissalPolicy: .immediate)
            }
            let attr = AITakeoverAttributes(deviceName: "iPhone 16 Pro Max")
            let state = AITakeoverAttributes.ContentState(
                taskName: taskName,
                actionDetail: actionDetail,
                phase: phase,
                startedAtUnix: Date().timeIntervalSince1970,
                activeCount: activeCount,
                iphoneTask: iphoneTask,
                huaweiTask: huaweiTask,
                t3Count: t3Count
            )
            do {
                let activity = try Activity.request(
                    attributes: attr,
                    content: .init(state: state, staleDate: nil),
                    pushType: .token
                )
                await MainActor.run {
                    self.activeActivity = activity
                    self.isLocalActivityRunning = true
                    self.currentTaskTitle = taskName
                    self.syncStatus = "v2.2 三合一灵动岛已点亮，可切回桌面查看"
                }
            } catch {
                await MainActor.run {
                    self.syncStatus = "点亮失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func stopAllActivities() {
        Task {
            for act in Activity<AITakeoverAttributes>.activities {
                await act.end(nil, dismissalPolicy: .immediate)
            }
            await MainActor.run {
                self.activeActivity = nil
                self.isLocalActivityRunning = false
                self.syncStatus = "已彻底熄灭全部灵动岛（0 残留）"
            }
        }
    }

    func syncTokensToMac() async {
        let payload: [String: String] = [
            "push_to_start_token": pushToStartTokenHex,
            "activity_push_token": activeActivityPushTokenHex,
            "device": "iPhone 16 Pro Max",
            "bundle_id": Bundle.main.bundleIdentifier ?? "com.doudou.knet.aitakeover"
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return }

        let endpoints = [
            "http://192.168.1.9:18765/api/ios-token",
            "http://100.74.7.120:18765/api/ios-token"
        ]
        for ep in endpoints {
            guard let url = URL(string: ep) else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 2.5
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body
            do {
                let (_, resp) = try await URLSession.shared.data(for: req)
                if let http = resp as? HTTPURLResponse, http.statusCode == 200 {
                    await MainActor.run {
                        self.syncStatus = "已实时同步 Mac mini（\(ep.contains("192.168") ? "局域网" : "Tailscale")）"
                    }
                    return
                }
            } catch {
                continue
            }
        }
        await MainActor.run {
            self.syncStatus = "令牌已就绪（连回公司 Wi-Fi 或 Tailscale 后自动同步）"
        }
    }
}
