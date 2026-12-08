import ActivityKit
import SwiftUI
import WidgetKit

private struct PhaseTheme {
    let primary: Color
    let secondary: Color
    let accent: Color
    let badgeText: String
    let compactTag: String
    let iconName: String
    let subtitle: String

    var ringGradient: AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: [primary, secondary, accent, primary]),
            center: .center
        )
    }

    var pillGradient: LinearGradient {
        LinearGradient(
            colors: [primary, secondary, accent],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var barGradient: LinearGradient {
        LinearGradient(
            colors: [primary, secondary, accent, primary],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static func forPhase(_ phase: String, activeCount: Int) -> PhaseTheme {
        switch phase {
        case "huawei":
            return PhaseTheme(
                primary: Color(red: 0.00, green: 0.98, blue: 0.56),
                secondary: Color(red: 0.00, green: 0.84, blue: 0.64),
                accent: Color(red: 0.24, green: 1.00, blue: 0.42),
                badgeText: "AI 操控华为中",
                compactTag: "华为",
                iconName: "iphone.radiowaves.left.and.right",
                subtitle: "华为 P50E · 自动化运行中"
            )
        case "takeover":
            return PhaseTheme(
                primary: Color(red: 1.00, green: 0.16, blue: 0.88),
                secondary: Color(red: 1.00, green: 0.24, blue: 0.48),
                accent: Color(red: 0.68, green: 0.20, blue: 1.00),
                badgeText: "AI 接管本机 iPhone",
                compactTag: "本机",
                iconName: "hand.tap.fill",
                subtitle: "正在操作您的苹果屏幕"
            )
        case "waiting":
            return PhaseTheme(
                primary: Color(red: 1.00, green: 0.82, blue: 0.00),
                secondary: Color(red: 1.00, green: 0.54, blue: 0.00),
                accent: Color(red: 1.00, green: 0.90, blue: 0.32),
                badgeText: "等你确认",
                compactTag: "确认",
                iconName: "bell.badge.fill",
                subtitle: "T3 Code · 等待决策"
            )
        case "done":
            return PhaseTheme(
                primary: Color(red: 0.00, green: 0.94, blue: 0.56),
                secondary: Color(red: 0.10, green: 0.82, blue: 0.72),
                accent: Color(red: 0.28, green: 1.00, blue: 0.72),
                badgeText: "任务已完成",
                compactTag: "完成",
                iconName: "checkmark.seal.fill",
                subtitle: "T3 Code · 已归还"
            )
        default: // "running"
            let tag = activeCount > 1 ? "T3·\(activeCount)" : "T3"
            let title = activeCount > 1 ? "T3 执行中 · \(activeCount)项" : "T3 执行中"
            return PhaseTheme(
                primary: Color(red: 0.00, green: 0.96, blue: 1.00),
                secondary: Color(red: 0.24, green: 0.44, blue: 1.00),
                accent: Color(red: 0.72, green: 0.26, blue: 1.00),
                badgeText: title,
                compactTag: tag,
                iconName: "sparkles",
                subtitle: "T3 Code · knet-mac-mini"
            )
        }
    }
}

/// 同心荧光光圈徽章（用于展开态与锁屏卡片）
private struct NeonHaloOrb: View {
    let theme: PhaseTheme
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(theme.primary.opacity(0.24))
                .frame(width: size * 1.18, height: size * 1.18)
            Circle()
                .stroke(theme.ringGradient, lineWidth: max(2.2, size * 0.09))
                .frame(width: size, height: size)
            Circle()
                .fill(theme.pillGradient.opacity(0.32))
                .frame(width: size * 0.80, height: size * 0.80)
            Image(systemName: theme.iconName)
                .font(.system(size: size * 0.44, weight: .black))
                .foregroundStyle(.white)
        }
    }
}

struct KnetAITakeoverLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AITakeoverAttributes.self) { context in
            LockScreenTakeoverView(context: context)
                .activityBackgroundTint(Color(red: 0.04, green: 0.05, blue: 0.11).opacity(0.96))
                .activitySystemActionForegroundColor(
                    PhaseTheme.forPhase(context.state.phase, activeCount: context.state.activeCount).primary
                )
        } dynamicIsland: { context in
            let theme = PhaseTheme.forPhase(context.state.phase, activeCount: context.state.activeCount)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        NeonHaloOrb(theme: theme, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.badgeText)
                                .font(.system(size: 13.5, weight: .heavy))
                                .foregroundStyle(theme.barGradient)
                                .lineLimit(1)
                            Text(theme.subtitle)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.68))
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                    .padding(.top, 2)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 3) {
                        if context.state.phase == "done" {
                            Text("已完成")
                                .font(.system(size: 12.5, weight: .heavy))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(theme.pillGradient, in: Capsule())
                        } else {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(theme.primary)
                                    .frame(width: 6, height: 6)
                                Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                                    .font(.system(size: 14, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(theme.primary)
                                    .monospacedDigit()
                            }
                            .frame(minWidth: 56, alignment: .trailing)
                        }

                        if context.state.activeCount > 1 {
                            Text("\(context.state.activeCount) 线程并发")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(theme.pillGradient, in: Capsule())
                        } else {
                            Text(context.state.phase == "waiting" ? "待你回复" : "光圈实时同步")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(theme.primary.opacity(0.85))
                        }
                    }
                    .padding(.trailing, 4)
                    .padding(.top, 2)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        // 发光极光光柱分割线
                        ZStack {
                            Capsule()
                                .fill(theme.barGradient)
                                .frame(height: 5)
                                .blur(radius: 3)
                                .opacity(0.75)
                            Capsule()
                                .fill(theme.barGradient)
                                .frame(height: 2.5)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(context.state.taskName)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(context.state.actionDetail)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(2)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
                    .padding(.bottom, 2)
                }
            } compactLeading: {
                // 高饱和实心发光霓虹胶囊 + 贴边强光晕 + 原生动态走圈光环
                HStack(spacing: 4) {
                    ZStack {
                        if context.state.phase != "done" {
                            ProgressView(
                                timerInterval: context.state.startDate...context.state.startDate.addingTimeInterval(90),
                                countsDown: false
                            ) {
                                EmptyView()
                            } currentValueLabel: {
                                EmptyView()
                            }
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .scaleEffect(0.62)
                            .frame(width: 16, height: 16)
                        }
                        Image(systemName: theme.iconName)
                            .font(.system(size: 8.5, weight: .black))
                            .foregroundStyle(.white)
                    }
                    Text(theme.compactTag)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                }
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2.5)
                .background(theme.pillGradient, in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.55), lineWidth: 0.9))
                .shadow(color: theme.primary.opacity(0.95), radius: 5)
                .padding(.leading, 1)
            } compactTrailing: {
                if context.state.phase == "done" {
                    Text("完成")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(theme.primary)
                        .padding(.trailing, 3)
                } else if context.state.phase == "waiting" {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(theme.primary)
                            .frame(width: 6, height: 6)
                        Text("待确认")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(theme.primary)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(theme.primary.opacity(0.18), in: Capsule())
                    .overlay(Capsule().stroke(theme.primary, lineWidth: 1.2))
                    .shadow(color: theme.primary.opacity(0.9), radius: 4)
                    .padding(.trailing, 1)
                } else {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(theme.primary)
                            .frame(width: 5.5, height: 5.5)
                        Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                            .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                            .foregroundStyle(theme.primary)
                            .monospacedDigit()
                            .frame(maxWidth: 42, alignment: .trailing)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(theme.primary.opacity(0.16), in: Capsule())
                    .overlay(Capsule().stroke(theme.primary.opacity(0.9), lineWidth: 1.1))
                    .shadow(color: theme.primary.opacity(0.85), radius: 4)
                    .padding(.trailing, 1)
                }
            } minimal: {
                // 最小化独立小圆球：整颗发光霓虹光圈灯珠
                ZStack {
                    Circle()
                        .fill(theme.pillGradient)
                        .frame(width: 22, height: 22)
                    Circle()
                        .stroke(.white.opacity(0.85), lineWidth: 1.5)
                        .frame(width: 18, height: 18)
                    Image(systemName: theme.iconName)
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.black)
                }
            }
            // iOS 灵动岛整圈外发光霓虹光圈描边
            .keylineTint(theme.primary)
        }
    }
}

private struct LockScreenTakeoverView: View {
    let context: ActivityViewContext<AITakeoverAttributes>

    var body: some View {
        let theme = PhaseTheme.forPhase(context.state.phase, activeCount: context.state.activeCount)

        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Capsule()
                    .fill(theme.barGradient)
                    .frame(height: 5)
                    .blur(radius: 2.5)
                    .opacity(0.8)
                Capsule()
                    .fill(theme.barGradient)
                    .frame(height: 3)
            }

            HStack(alignment: .center) {
                HStack(spacing: 10) {
                    NeonHaloOrb(theme: theme, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.badgeText)
                            .font(.system(size: 14.5, weight: .heavy))
                            .foregroundStyle(theme.barGradient)
                        Text(theme.subtitle)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                }
                Spacer()
                if context.state.phase == "done" {
                    Text("已完成")
                        .font(.system(size: 12.5, weight: .black))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(theme.pillGradient, in: Capsule())
                } else {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(theme.primary)
                            .frame(width: 7, height: 7)
                        Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                            .font(.system(size: 16, weight: .heavy, design: .monospaced))
                            .foregroundStyle(theme.primary)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(theme.primary.opacity(0.14), in: Capsule())
                    .overlay(
                        Capsule().stroke(theme.primary.opacity(0.75), lineWidth: 1.2)
                    )
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(context.state.taskName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(context.state.actionDetail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.80))
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(theme.barGradient, lineWidth: 2.0)
                .padding(1)
        )
    }
}

@main
struct KnetAITakeoverWidgetBundle: WidgetBundle {
    var body: some Widget {
        KnetAITakeoverLiveActivityWidget()
    }
}
