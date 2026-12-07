import ActivityKit
import Foundation

public struct AITakeoverAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var taskName: String
        public var actionDetail: String
        /// "running" (T3任务运行中) | "takeover" (AI真机接管中) | "waiting" (等待boss确认) | "done" (已完成)
        public var phase: String
        public var startedAtUnix: Double
        /// 当前并行的活跃任务数（默认 1，兼容旧版载荷）
        public var activeCount: Int

        public init(
            taskName: String,
            actionDetail: String,
            phase: String = "running",
            startedAtUnix: Double = Date().timeIntervalSince1970,
            activeCount: Int = 1
        ) {
            self.taskName = taskName
            self.actionDetail = actionDetail
            self.phase = phase
            self.startedAtUnix = startedAtUnix
            self.activeCount = activeCount
        }

        enum CodingKeys: String, CodingKey {
            case taskName
            case actionDetail
            case phase
            case startedAtUnix
            case activeCount
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.taskName = try c.decodeIfPresent(String.self, forKey: .taskName) ?? "AI 任务运行中"
            self.actionDetail = try c.decodeIfPresent(String.self, forKey: .actionDetail) ?? "knet-mac-mini 正在处理中"
            self.phase = try c.decodeIfPresent(String.self, forKey: .phase) ?? "running"
            self.startedAtUnix = try c.decodeIfPresent(Double.self, forKey: .startedAtUnix) ?? Date().timeIntervalSince1970
            self.activeCount = try c.decodeIfPresent(Int.self, forKey: .activeCount) ?? 1
        }

        public var startDate: Date {
            Date(timeIntervalSince1970: startedAtUnix)
        }
    }

    public var deviceName: String

    public init(deviceName: String = "iPhone 16 Pro Max") {
        self.deviceName = deviceName
    }
}
