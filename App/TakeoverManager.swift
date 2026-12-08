import ActivityKit
import Foundation
import SwiftUI
import UIKit

private struct RelayConfig: Decodable {
    let relay_url: String
    let relay_secret: String
}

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
    private let relayConfig: RelayConfig?

    private init() {
        if let url = Bundle.main.url(forResource: "relay_config", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let cfg = try? JSONDecoder().decode(RelayConfig.self, from: data) {
            self.relayConfig = cfg
        } else {
            self.relayConfig = nil
        }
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
                        self.syncStatus = "已获取隔空启动令牌，正在同步..."
                    }
                    await self.syncTokensWithBgGuard()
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

                if let initialTok = activity.pushToken {
                    let hex = initialTok.map { String(format: "%02x", $0) }.joined()
                    await MainActor.run {
                        self.activeActivityPushTokenHex = hex
                    }
                    await self.syncTokensWithBgGuard()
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
                        await self.syncTokensWithBgGuard()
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
                Task { await self.syncTokensWithBgGuard() }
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
                    self.syncStatus = "v2.3 全球云同步灵动岛已点亮"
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

    /// 申请 iOS 后台保活任务，确保 App 在后台被 Push-to-Start 唤醒后有充足时间完成公网回传！
    func syncTokensWithBgGuard() async {
        var bgId: UIBackgroundTaskIdentifier = .invalid
        bgId = UIApplication.shared.beginBackgroundTask(withName: "KnetTokenSync") {
            if bgId != .invalid {
                UIApplication.shared.endBackgroundTask(bgId)
                bgId = .invalid
            }
        }
        defer {
            if bgId != .invalid {
                UIApplication.shared.endBackgroundTask(bgId)
            }
        }
        await syncTokensToMac()
    }

    func syncTokensToMac() async {
        let payload: [String: String] = [
            "push_to_start_token": pushToStartTokenHex,
            "activity_push_token": activeActivityPushTokenHex,
            "device": "iPhone 16 Pro Max",
            "bundle_id": Bundle.main.bundleIdentifier ?? "com.doudou.knet.aitakeover"
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return }

        // 1. 优先尝试公司局域网直连（1.2s 极速超时，在公司毫秒达）
        if await postToken(urlStr: "http://192.168.1.9:18765/api/ios-token", secret: nil, body: body, timeout: 1.2) {
            await MainActor.run {
                self.syncStatus = "已实时同步 Mac mini（公司局域网）"
            }
            return
        }

        // 2. 离开公司（家里 Wi-Fi / 4G / 出差，无需开 Tailscale、不碰小火箭）自动走杭州阿里云私有加密中继！
        if let rc = relayConfig, !rc.relay_url.isEmpty, !rc.relay_secret.isEmpty {
            if await postToken(urlStr: rc.relay_url, secret: rc.relay_secret, body: body, timeout: 4.5) {
                await MainActor.run {
                    self.syncStatus = "已实时同步 Mac mini（杭州私有云中继）"
                }
                return
            }
        }

        // 3. 兜底 Tailscale 内网
        if await postToken(urlStr: "http://100.74.7.120:18765/api/ios-token", secret: nil, body: body, timeout: 2.0) {
            await MainActor.run {
                self.syncStatus = "已实时同步 Mac mini（Tailscale）"
            }
            return
        }

        await MainActor.run {
            self.syncStatus = "令牌待同步（网络恢复后自动重传）"
        }
    }

    private func postToken(urlStr: String, secret: String?, body: Data, timeout: TimeInterval) async -> Bool {
        guard let url = URL(string: urlStr) else { return false }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let s = secret {
            req.setValue(s, forHTTPHeaderField: "X-Knet-Token")
        }
        req.httpBody = body
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, http.statusCode == 200 {
                return true
            }
        } catch {
            return false
        }
        return false
    }
}
