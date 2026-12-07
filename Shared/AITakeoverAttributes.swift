import ActivityKit
import Foundation

public struct AITakeoverAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var taskName: String
        public var actionDetail: String
        public var phase: String       // "running" | "done"
        public var startedAtUnix: Double

        public init(
            taskName: String,
            actionDetail: String,
            phase: String = "running",
            startedAtUnix: Double = Date().timeIntervalSince1970
        ) {
            self.taskName = taskName
            self.actionDetail = actionDetail
            self.phase = phase
            self.startedAtUnix = startedAtUnix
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
