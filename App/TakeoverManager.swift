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

        Task {
            for await activity in Activity<AITakeoverAttributes>.activityUpdates {
                await MainActor.run {
                    self.activeActivity = activity
                    self.isLocalActivityRunning = true
                    self.currentTaskTitle = activity.content.state.taskName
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
        if let first = Activity<AITakeoverAttributes>.activities.first {
            activeActivity = first
            isLocalActivityRunning = true
            currentTaskTitle = first.content.state.taskName
            if let t = first.pushToken {
                activeActivityPushTokenHex = t.map { String(format: "%02x", $0) }.joined()
            }
        }
    }

    func startLocalPreview(
        taskName: String = "AI 极光灵动岛实测",
        actionDetail: String = "由 knet-mac-mini 加密接管中，长按灵动岛可查看详情"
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
                phase: "running",
                startedAtUnix: Date().timeIntervalSince1970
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
                    self.syncStatus = "极光灵动岛已点亮，可切回桌面或小红书查看"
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
            let doneState = AITakeoverAttributes.ContentState(
                taskName: currentTaskTitle,
                actionDetail: "操作已完成，手机已归还",
                phase: "done",
                startedAtUnix: Date().timeIntervalSince1970
            )
            for act in Activity<AITakeoverAttributes>.activities {
                await act.end(.init(state: doneState, staleDate: nil), dismissalPolicy: .immediate)
            }
            await MainActor.run {
                self.activeActivity = nil
                self.isLocalActivityRunning = false
                self.syncStatus = "已熄灭全部灵动岛实时活动"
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
            req.timeoutInterval = 3.0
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
            self.syncStatus = "已获取令牌（可点下方按钮一键复制发给 Mac）"
        }
    }
}
