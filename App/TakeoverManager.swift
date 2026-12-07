import ActivityKit
import Foundation
import SwiftUI

@MainActor
final class TakeoverManager: ObservableObject {
    @Published var pushToStartTokenHex: String = ""
    @Published var activeActivityPushTokenHex: String = ""
    @Published var isLocalActivityRunning: Bool = false
    @Published var syncStatus: String = "等待获取系统推送令牌..."
    @Published var currentTaskTitle: String = "等待 Mac mini 指令"

    private var activeActivity: Activity<AITakeoverAttributes>?
    private var tokenMonitorTask: Task<Void, Never>?
    private var activityMonitorTask: Task<Void, Never>?

    init() {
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
                // 关键防残留机制：一旦有新灵动岛启动，立刻销毁所有旧的残留 Activity，确保系统里最多只存在 1 条！
                for existing in Activity<AITakeoverAttributes>.activities where existing.id != activity.id {
                    await existing.end(nil, dismissalPolicy: .immediate)
                }

                await MainActor.run {
                    self.activeActivity = activity
                    self.isLocalActivityRunning = (activity.activityState == .active)
                    self.currentTaskTitle = activity.content.state.taskName
                }

                // 监听该 Activity 的状态变化（一旦被 APNs 熄灭，立即更新 UI 状态）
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

                // 监听该 Activity 的 pushToken，并第一时间同步给 Mac mini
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
            }
            // 清理多余旧实例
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
        taskName: String = "T3 任务光圈实测",
        actionDetail: String = "霓虹光圈已点亮，长按灵动岛可展开极光仪表盘",
        phase: String = "running",
        activeCount: Int = 1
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
                activeCount: activeCount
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
                    self.syncStatus = "高显眼霓虹光圈灵动岛已点亮，可切回桌面或 T3 查看"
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
                        self.syncStatus = "已自动同步到公司 Mac mini（\(ep.contains("192.168") ? "局域网" : "Tailscale")）"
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
