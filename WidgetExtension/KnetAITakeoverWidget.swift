import ActivityKit
import SwiftUI
import WidgetKit

private enum AuroraPalette {
    static let cyan = Color(red: 0.16, green: 0.90, blue: 1.00)
    static let blue = Color(red: 0.25, green: 0.46, blue: 1.00)
    static let violet = Color(red: 0.68, green: 0.29, blue: 1.00)
    static let emerald = Color(red: 0.18, green: 0.88, blue: 0.56)
    static let obsidian = Color(red: 0.05, green: 0.06, blue: 0.11)

    static var gradient: LinearGradient {
        LinearGradient(
            colors: [cyan, blue, violet],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var barGradient: LinearGradient {
        LinearGradient(
            colors: [cyan, blue, violet, cyan],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

struct KnetAITakeoverLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AITakeoverAttributes.self) { context in
            LockScreenTakeoverView(context: context)
                .activityBackgroundTint(AuroraPalette.obsidian.opacity(0.92))
                .activitySystemActionForegroundColor(AuroraPalette.cyan)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(AuroraPalette.gradient.opacity(0.24))
                                .frame(width: 28, height: 28)
                            Image(systemName: context.state.phase == "done" ? "checkmark.seal.fill" : "sparkles")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(
                                    context.state.phase == "done"
                                    ? AnyShapeStyle(AuroraPalette.emerald)
                                    : AnyShapeStyle(AuroraPalette.gradient)
                                )
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(context.state.phase == "done" ? "AI 操作已结束" : "AI 接管中")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(
                                    context.state.phase == "done"
                                    ? AnyShapeStyle(AuroraPalette.emerald)
                                    : AnyShapeStyle(AuroraPalette.gradient)
                                )
                            Text("knet-mac-mini")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        if context.state.phase == "done" {
                            Text("已归还")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AuroraPalette.emerald)
                        } else {
                            Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AuroraPalette.cyan)
                                .monospacedDigit()
                                .frame(minWidth: 48, alignment: .trailing)
                        }
                        Text("已加密")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.white.opacity(0.48))
                    }
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule()
                            .fill(context.state.phase == "done" ? AnyShapeStyle(AuroraPalette.emerald) : AnyShapeStyle(AuroraPalette.barGradient))
                            .frame(height: 2.5)
                            .opacity(0.9)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(context.state.taskName)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(context.state.actionDetail)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(2)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: context.state.phase == "done" ? "checkmark.circle.fill" : "sparkles")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(
                            context.state.phase == "done"
                            ? AnyShapeStyle(AuroraPalette.emerald)
                            : AnyShapeStyle(AuroraPalette.gradient)
                        )
                    Text("AI")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(
                            context.state.phase == "done"
                            ? AnyShapeStyle(AuroraPalette.emerald)
                            : AnyShapeStyle(AuroraPalette.cyan)
                        )
                }
                .padding(.leading, 2)
            } compactTrailing: {
                if context.state.phase == "done" {
                    Text("完成")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(AuroraPalette.emerald)
                        .padding(.trailing, 2)
                } else {
                    Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AuroraPalette.cyan)
                        .monospacedDigit()
                        .frame(maxWidth: 46, alignment: .trailing)
                }
            } minimal: {
                Image(systemName: context.state.phase == "done" ? "checkmark.circle.fill" : "sparkles")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(
                        context.state.phase == "done"
                        ? AnyShapeStyle(AuroraPalette.emerald)
                        : AnyShapeStyle(AuroraPalette.gradient)
                    )
            }
            .keylineTint(context.state.phase == "done" ? AuroraPalette.emerald : AuroraPalette.cyan)
        }
    }
}

private struct LockScreenTakeoverView: View {
    let context: ActivityViewContext<AITakeoverAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Capsule()
                .fill(context.state.phase == "done" ? AnyShapeStyle(AuroraPalette.emerald) : AnyShapeStyle(AuroraPalette.barGradient))
                .frame(height: 3)

            HStack(alignment: .center) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(AuroraPalette.gradient.opacity(0.22))
                            .frame(width: 30, height: 30)
                        Image(systemName: context.state.phase == "done" ? "checkmark.seal.fill" : "sparkles")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(
                                context.state.phase == "done"
                                ? AnyShapeStyle(AuroraPalette.emerald)
                                : AnyShapeStyle(AuroraPalette.gradient)
                            )
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(context.state.phase == "done" ? "AI 操作已结束" : "AI 接管中")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(
                                context.state.phase == "done"
                                ? AnyShapeStyle(AuroraPalette.emerald)
                                : AnyShapeStyle(AuroraPalette.cyan)
                            )
                        Text(context.attributes.deviceName)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                Spacer()
                if context.state.phase == "done" {
                    Text("已归还")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AuroraPalette.emerald)
                } else {
                    Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(context.state.taskName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(context.state.actionDetail)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.74))
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

@main
struct KnetAITakeoverWidgetBundle: WidgetBundle {
    var body: some Widget {
        KnetAITakeoverLiveActivityWidget()
    }
}
