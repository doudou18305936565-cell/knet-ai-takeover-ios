import ActivityKit
import SwiftUI
import WidgetKit

private enum NeonColors {
    static let cyan = Color(red: 0.00, green: 0.96, blue: 1.00)
    static let blue = Color(red: 0.24, green: 0.44, blue: 1.00)
    static let violet = Color(red: 0.72, green: 0.26, blue: 1.00)

    static let emerald = Color(red: 0.00, green: 0.98, blue: 0.56)
    static let mint = Color(red: 0.00, green: 0.84, blue: 0.66)

    static let magenta = Color(red: 1.00, green: 0.16, blue: 0.88)
    static let rose = Color(red: 1.00, green: 0.24, blue: 0.50)

    static let gold = Color(red: 1.00, green: 0.82, blue: 0.00)
    static let orange = Color(red: 1.00, green: 0.54, blue: 0.00)

    static let t3Gradient = LinearGradient(colors: [cyan, blue, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let huaweiGradient = LinearGradient(colors: [emerald, mint], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let iphoneGradient = LinearGradient(colors: [magenta, rose, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let dualGradient = LinearGradient(colors: [magenta, rose, emerald], startPoint: .leading, endPoint: .trailing)
    static let goldGradient = LinearGradient(colors: [gold, orange], startPoint: .topLeading, endPoint: .bottomTrailing)
}

private struct PhaseTheme {
    let primary: Color
    let badgeText: String
    let iconName: String
    let subtitle: String
    let pillGradient: LinearGradient
    let barGradient: LinearGradient

    static func resolve(_ state: AITakeoverAttributes.ContentState) -> PhaseTheme {
        if state.phase == "done" {
            return PhaseTheme(
                primary: NeonColors.emerald,
                badgeText: "任务已完成",
                iconName: "checkmark.seal.fill",
                subtitle: "已归还 · 0 残留",
                pillGradient: NeonColors.huaweiGradient,
                barGradient: NeonColors.huaweiGradient
            )
        }
        if state.phase == "waiting" {
            return PhaseTheme(
                primary: NeonColors.gold,
                badgeText: "等你确认拍板",
                iconName: "bell.badge.fill",
                subtitle: "T3 / 飞书审批等待中",
                pillGradient: NeonColors.goldGradient,
                barGradient: NeonColors.goldGradient
            )
        }
        if state.isIPhoneActive && state.isHuaweiActive {
            return PhaseTheme(
                primary: NeonColors.magenta,
                badgeText: "双机同步操控中",
                iconName: "iphone.gen3.radiowaves.left.and.right",
                subtitle: "本机苹果(粉) + 华为(绿)",
                pillGradient: NeonColors.dualGradient,
                barGradient: LinearGradient(
                    colors: [NeonColors.magenta, NeonColors.emerald, NeonColors.cyan],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        }
        if state.isIPhoneActive {
            return PhaseTheme(
                primary: NeonColors.magenta,
                badgeText: "AI 接管本机 iPhone",
                iconName: "hand.tap.fill",
                subtitle: "正在操作您的苹果屏幕",
                pillGradient: NeonColors.iphoneGradient,
                barGradient: NeonColors.iphoneGradient
            )
        }
        if state.isHuaweiActive {
            return PhaseTheme(
                primary: NeonColors.emerald,
                badgeText: "AI 操控华为 P50E",
                iconName: "iphone.radiowaves.left.and.right",
                subtitle: "桌上华为运行中 · 未动苹果",
                pillGradient: NeonColors.huaweiGradient,
                barGradient: NeonColors.huaweiGradient
            )
        }
        let n = state.effectiveT3Count
        return PhaseTheme(
            primary: NeonColors.cyan,
            badgeText: n > 1 ? "T3 执行中 · \(n)线程" : "T3 执行中",
            iconName: "sparkles",
            subtitle: "Mac mini 后台执行中",
            pillGradient: NeonColors.t3Gradient,
            barGradient: NeonColors.t3Gradient
        )
    }
}

private struct ChannelRow: View {
    let tag: String
    let detail: String
    let accent: Color
    let gradient: LinearGradient

    var body: some View {
        HStack(spacing: 7) {
            Text(tag)
                .font(.system(size: 10.5, weight: .black, design: .rounded))
                .foregroundStyle(.black)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(gradient, in: Capsule())
            Text(detail)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4.5)
        .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(accent.opacity(0.42), lineWidth: 0.8)
        )
    }
}

struct KnetAITakeoverLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AITakeoverAttributes.self) { context in
            LockScreenTakeoverView(context: context)
                .activityBackgroundTint(Color(red: 0.04, green: 0.05, blue: 0.11).opacity(0.96))
                .activitySystemActionForegroundColor(PhaseTheme.resolve(context.state).primary)
        } dynamicIsland: { context in
            let s = context.state
            let theme = PhaseTheme.resolve(s)
            let t3N = s.effectiveT3Count

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 7) {
                        ZStack {
                            Circle()
                                .fill(theme.primary.opacity(0.24))
                                .frame(width: 32, height: 32)
                            Circle()
                                .stroke(theme.barGradient, lineWidth: 2.2)
                                .frame(width: 28, height: 28)
                            Image(systemName: theme.iconName)
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 1.5) {
                            Text(theme.badgeText)
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(theme.barGradient)
                                .lineLimit(1)
                            Text(theme.subtitle)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.68))
                                .lineLimit(1)
                        }
                    }
                    .padding(.leading, 4)
                    .padding(.top, 2)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 3) {
                        if s.phase == "done" {
                            Text("已完成")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(NeonColors.huaweiGradient, in: Capsule())
                        } else {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(theme.primary)
                                    .frame(width: 6, height: 6)
                                Text(timerInterval: s.startDate...Date.distantFuture, countsDown: false)
                                    .font(.system(size: 13.5, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(theme.primary)
                                    .monospacedDigit()
                            }
                            .frame(minWidth: 54, alignment: .trailing)
                        }
                        if t3N > 0 {
                            Text("T3 · \(t3N) 并发")
                                .font(.system(size: 9.5, weight: .black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(NeonColors.t3Gradient, in: Capsule())
                        }
                    }
                    .padding(.trailing, 4)
                    .padding(.top, 2)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 5.5) {
                        Capsule()
                            .fill(theme.barGradient)
                            .frame(height: 2.2)

                        if s.isIPhoneActive || s.isHuaweiActive {
                            if s.isIPhoneActive {
                                ChannelRow(
                                    tag: "本机",
                                    detail: s.iphoneTask.isEmpty ? s.taskName : s.iphoneTask,
                                    accent: NeonColors.magenta,
                                    gradient: NeonColors.iphoneGradient
                                )
                            }
                            if s.isHuaweiActive {
                                ChannelRow(
                                    tag: "华为",
                                    detail: s.huaweiTask.isEmpty ? "华为 P50E 自动化运行中" : s.huaweiTask,
                                    accent: NeonColors.emerald,
                                    gradient: NeonColors.huaweiGradient
                                )
                            }
                            if t3N > 0 {
                                ChannelRow(
                                    tag: "T3·\(t3N)",
                                    detail: s.actionDetail,
                                    accent: NeonColors.cyan,
                                    gradient: NeonColors.t3Gradient
                                )
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(s.taskName)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(s.actionDetail)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.82))
                                    .lineLimit(2)
                            }
                        }
                    }
                    .padding(.horizontal, 5)
                    .padding(.top, 2)
                    .padding(.bottom, 2)
                }
            } compactLeading: {
                // 三合一精准分色左侧徽章（绝不用 ProgressView，100% 稳定清晰不裁切）
                if s.phase == "waiting" {
                    HStack(spacing: 3.5) {
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 10, weight: .black))
                            .foregroundStyle(.black)
                        Text("确认")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(NeonColors.goldGradient, in: Capsule())
                    .padding(.leading, 1)
                } else if s.isIPhoneActive && s.isHuaweiActive {
                    // 双机同控：左粉红「本」+ 右翡翠绿「华」双核撞色徽章！
                    HStack(spacing: 2.5) {
                        Text("本")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(NeonColors.iphoneGradient, in: Capsule())
                        Text("华")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(NeonColors.huaweiGradient, in: Capsule())
                    }
                    .padding(.leading, 1)
                } else if s.isIPhoneActive {
                    HStack(spacing: 3.5) {
                        ZStack {
                            Circle()
                                .stroke(.white.opacity(0.95), lineWidth: 1.3)
                                .frame(width: 14, height: 14)
                            Image(systemName: "hand.tap.fill")
                                .font(.system(size: 8, weight: .black))
                                .foregroundStyle(.white)
                        }
                        Text("本机")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(NeonColors.iphoneGradient, in: Capsule())
                    .padding(.leading, 1)
                } else if s.isHuaweiActive {
                    HStack(spacing: 3.5) {
                        ZStack {
                            Circle()
                                .stroke(.black.opacity(0.7), lineWidth: 1.2)
                                .frame(width: 14, height: 14)
                            Image(systemName: "iphone.radiowaves.left.and.right")
                                .font(.system(size: 8, weight: .black))
                                .foregroundStyle(.black)
                        }
                        Text("华为")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(NeonColors.huaweiGradient, in: Capsule())
                    .padding(.leading, 1)
                } else {
                    HStack(spacing: 3.5) {
                        ZStack {
                            Circle()
                                .stroke(.white.opacity(0.95), lineWidth: 1.3)
                                .frame(width: 15, height: 15)
                            Image(systemName: s.phase == "done" ? "checkmark" : "sparkles")
                                .font(.system(size: 8.5, weight: .black))
                                .foregroundStyle(.white)
                        }
                        Text(t3N > 1 ? "T3·\(t3N)" : "T3")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(NeonColors.t3Gradient, in: Capsule())
                    .padding(.leading, 1)
                }
            } compactTrailing: {
                if s.phase == "done" {
                    Text("完成")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(NeonColors.emerald)
                        .padding(.trailing, 3)
                } else if s.phase == "waiting" {
                    Text("待拍板")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(NeonColors.gold)
                        .padding(.trailing, 2)
                } else if (s.isIPhoneActive || s.isHuaweiActive) && t3N > 0 {
                    // 手机被控的同时电脑也有 T3 任务：右侧直接亮出电光青「T3·N」徽章，实现三态同框！
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 8.5, weight: .black))
                            .foregroundStyle(.white)
                        Text(t3N > 1 ? "T3·\(t3N)" : "T3")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(NeonColors.t3Gradient, in: Capsule())
                    .padding(.trailing, 1)
                } else {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(theme.primary)
                            .frame(width: 5.5, height: 5.5)
                        Text(timerInterval: s.startDate...Date.distantFuture, countsDown: false)
                            .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                            .foregroundStyle(theme.primary)
                            .monospacedDigit()
                            .frame(maxWidth: 44, alignment: .trailing)
                    }
                    .padding(.trailing, 2)
                }
            } minimal: {
                ZStack {
                    Circle()
                        .fill(theme.pillGradient)
                        .frame(width: 22, height: 22)
                    Circle()
                        .stroke(.white.opacity(0.9), lineWidth: 1.4)
                        .frame(width: 18, height: 18)
                    Image(systemName: theme.iconName)
                        .font(.system(size: 9.5, weight: .black))
                        .foregroundStyle(s.isIPhoneActive ? .white : .black)
                }
            }
            .keylineTint(theme.primary)
        }
    }
}

private struct LockScreenTakeoverView: View {
    let context: ActivityViewContext<AITakeoverAttributes>

    var body: some View {
        let s = context.state
        let theme = PhaseTheme.resolve(s)
        let t3N = s.effectiveT3Count

        VStack(alignment: .leading, spacing: 9) {
            Capsule()
                .fill(theme.barGradient)
                .frame(height: 3)

            HStack(alignment: .center) {
                HStack(spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(theme.primary.opacity(0.24))
                            .frame(width: 34, height: 34)
                        Circle()
                            .stroke(theme.barGradient, lineWidth: 2.2)
                            .frame(width: 30, height: 30)
                        Image(systemName: theme.iconName)
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(theme.badgeText)
                            .font(.system(size: 14.5, weight: .heavy))
                            .foregroundStyle(theme.barGradient)
                        Text(theme.subtitle)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }
                Spacer()
                if s.phase != "done" {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(theme.primary)
                            .frame(width: 6.5, height: 6.5)
                        Text(timerInterval: s.startDate...Date.distantFuture, countsDown: false)
                            .font(.system(size: 15, weight: .heavy, design: .monospaced))
                            .foregroundStyle(theme.primary)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(theme.primary.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(theme.primary.opacity(0.75), lineWidth: 1.1))
                }
            }

            if s.isIPhoneActive || s.isHuaweiActive {
                VStack(spacing: 5) {
                    if s.isIPhoneActive {
                        ChannelRow(tag: "本机", detail: s.iphoneTask.isEmpty ? s.taskName : s.iphoneTask, accent: NeonColors.magenta, gradient: NeonColors.iphoneGradient)
                    }
                    if s.isHuaweiActive {
                        ChannelRow(tag: "华为", detail: s.huaweiTask.isEmpty ? "华为 P50E 自动化运行中" : s.huaweiTask, accent: NeonColors.emerald, gradient: NeonColors.huaweiGradient)
                    }
                    if t3N > 0 {
                        ChannelRow(tag: "T3·\(t3N)", detail: s.actionDetail, accent: NeonColors.cyan, gradient: NeonColors.t3Gradient)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text(s.taskName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(s.actionDetail)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.80))
                        .lineLimit(2)
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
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
