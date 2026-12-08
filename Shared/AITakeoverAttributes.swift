import ActivityKit
import Foundation

public struct AITakeoverAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var taskName: String
        public var actionDetail: String
        /// "running" | "huawei" | "takeover" | "dual" | "waiting" | "done"
        public var phase: String
        public var startedAtUnix: Double
        public var activeCount: Int
        /// 三合一并发字段：各自独立非空即展示（完全兼容旧版 JSON）
        public var iphoneTask: String
        public var huaweiTask: String
        public var t3Count: Int

        public init(
            taskName: String,
            actionDetail: String,
            phase: String = "running",
            startedAtUnix: Double = Date().timeIntervalSince1970,
            activeCount: Int = 1,
            iphoneTask: String = "",
            huaweiTask: String = "",
            t3Count: Int = 0
        ) {
            self.taskName = taskName
            self.actionDetail = actionDetail
            self.phase = phase
            self.startedAtUnix = startedAtUnix
            self.activeCount = activeCount
            self.iphoneTask = iphoneTask
            self.huaweiTask = huaweiTask
            self.t3Count = t3Count
        }

        enum CodingKeys: String, CodingKey {
            case taskName, actionDetail, phase, startedAtUnix, activeCount
            case iphoneTask, huaweiTask, t3Count
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.taskName = try c.decodeIfPresent(String.self, forKey: .taskName) ?? "AI 任务运行中"
            self.actionDetail = try c.decodeIfPresent(String.self, forKey: .actionDetail) ?? "knet-mac-mini 正在处理中"
            self.phase = try c.decodeIfPresent(String.self, forKey: .phase) ?? "running"
            self.startedAtUnix = try c.decodeIfPresent(Double.self, forKey: .startedAtUnix) ?? Date().timeIntervalSince1970
            self.activeCount = try c.decodeIfPresent(Int.self, forKey: .activeCount) ?? 1
            self.iphoneTask = try c.decodeIfPresent(String.self, forKey: .iphoneTask) ?? ""
            self.huaweiTask = try c.decodeIfPresent(String.self, forKey: .huaweiTask) ?? ""
            self.t3Count = try c.decodeIfPresent(Int.self, forKey: .t3Count) ?? 0
        }

        public var startDate: Date {
            Date(timeIntervalSince1970: startedAtUnix)
        }

        public var isIPhoneActive: Bool {
            !iphoneTask.isEmpty || phase == "takeover" || phase == "dual"
        }

        public var isHuaweiActive: Bool {
            !huaweiTask.isEmpty || phase == "huawei" || phase == "dual"
        }

        public var effectiveT3Count: Int {
            if t3Count > 0 { return t3Count }
            return phase == "running" ? max(1, activeCount) : 0
        }
    }

    public var deviceName: String

    public init(deviceName: String = "iPhone 16 Pro Max") {
        self.deviceName = deviceName
    }
}
