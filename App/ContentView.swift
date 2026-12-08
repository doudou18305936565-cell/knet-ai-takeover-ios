import AVFoundation
import SwiftUI
import UIKit

struct PiPLayerHostView: UIViewRepresentable {
    let layer: AVSampleBufferDisplayLayer

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .clear
        layer.frame = v.bounds
        v.layer.addSublayer(layer)
        return v
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.frame = uiView.bounds
        CATransaction.commit()
    }
}

struct ContentView: View {
    @ObservedObject private var manager = TakeoverManager.shared
    @StateObject private var pip = AuroraPiPController()

    private let aurora = LinearGradient(
        colors: [
            Color(red: 0.00, green: 0.96, blue: 1.00),
            Color(red: 0.24, green: 0.44, blue: 1.00),
            Color(red: 0.96, green: 0.22, blue: 0.90)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.04, blue: 0.09).ignoresSafeArea()

            Circle()
                .fill(Color(red: 0.00, green: 0.96, blue: 1.0).opacity(0.22))
                .frame(width: 340, height: 340)
                .blur(radius: 85)
                .offset(x: -110, y: -260)

            Circle()
                .fill(Color(red: 0.96, green: 0.22, blue: 0.90).opacity(0.22))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: 130, y: 240)

            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .stroke(aurora, lineWidth: 3)
                                .frame(width: 58, height: 58)
                                .shadow(color: Color(red: 0.00, green: 0.96, blue: 1.0).opacity(0.7), radius: 10)
                            Image(systemName: "sparkles")
                                .font(.system(size: 28, weight: .black))
                                .foregroundStyle(aurora)
                        }
                        Text("AI 极光灵动岛 v2.2")
                            .font(.system(size: 25, weight: .heavy))
                            .foregroundStyle(.white)
                        Text("三合一并发 · 本机(粉) + 华为(绿) + T3(青)")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color(red: 0.00, green: 0.96, blue: 1.0).opacity(0.85))
                    }
                    .padding(.top, 20)

                    // 60fps 极光画中画实时渲染预览宿主层
                    PiPLayerHostView(layer: pip.displayLayer)
                        .frame(height: 112)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(aurora, lineWidth: 1.6)
                        )
                        .shadow(color: Color(red: 0.00, green: 0.96, blue: 1.0).opacity(0.35), radius: 12)

                    // 推送联动状态卡片
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Mac mini 隔空联动状态", systemImage: "antenna.radiowaves.left.and.right")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(Color(red: 0.00, green: 0.96, blue: 1.0))
                            Spacer()
                            Text(pip.isPiPPossible ? "PiP 就绪" : "预热中")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    pip.isPiPPossible
                                    ? Color(red: 0.00, green: 0.94, blue: 0.56)
                                    : Color.orange,
                                    in: Capsule()
                                )
                        }
                        Text(manager.syncStatus)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.9))
                        Text(pip.statusText)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.65))
                        if !manager.pushToStartTokenHex.isEmpty {
                            Text("Token: \(manager.pushToStartTokenHex.prefix(24))...")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(15)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(.white.opacity(0.14), lineWidth: 1)
                    )

                    // 测试三种光圈 + 画中画按钮
                    VStack(spacing: 11) {
                        Button {
                            manager.startLocalPreview(
                                taskName: "三线全开演示",
                                actionDetail: "并行中：长期分工规则 · 抖音运营 · 视频号运营",
                                phase: "dual",
                                activeCount: 5,
                                iphoneTask: "视频号主页装修",
                                huaweiTask: "抖音晚高峰发布第2条",
                                t3Count: 5
                            )
                        } label: {
                            HStack {
                                Image(systemName: "sparkles")
                                Text("测试三线全开：本机(粉)+华为(绿)+T3(青)")
                            }
                            .font(.system(size: 14.5, weight: .heavy))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13.5)
                            .background(aurora, in: RoundedRectangle(cornerRadius: 14))
                        }

                        HStack(spacing: 10) {
                            Button {
                                manager.startLocalPreview(
                                    taskName: "华为 P50E · 抖音发布中",
                                    actionDetail: "AI 正在操控桌上华为机（翡翠绿光圈）",
                                    phase: "huawei",
                                    activeCount: 1
                                )
                            } label: {
                                Text("测试华为翡翠绿")
                                    .font(.system(size: 13.5, weight: .heavy))
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(
                                        LinearGradient(
                                            colors: [Color(red: 0.0, green: 0.98, blue: 0.56), Color(red: 0.0, green: 0.84, blue: 0.64)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        in: RoundedRectangle(cornerRadius: 12)
                                    )
                            }

                            Button {
                                manager.startLocalPreview(
                                    taskName: "本机 iPhone · 核查中",
                                    actionDetail: "AI 正在操控您的苹果屏幕（极光粉红光圈）",
                                    phase: "takeover",
                                    activeCount: 1
                                )
                            } label: {
                                Text("测试本机粉红光圈")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(
                                        LinearGradient(
                                            colors: [Color(red: 1.0, green: 0.16, blue: 0.88), Color(red: 0.68, green: 0.20, blue: 1.0)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        in: RoundedRectangle(cornerRadius: 12)
                                    )
                            }
                        }

                        Button {
                            manager.startLocalPreview(
                                taskName: "等待 boss 确认方案",
                                actionDetail: "有一条 T3 对话正在等你回复（琥珀金光圈）",
                                phase: "waiting",
                                activeCount: 1
                            )
                        } label: {
                            Text("测试待确认琥珀金光圈")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10.5)
                                .background(
                                    LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.84, blue: 0.0), Color(red: 1.0, green: 0.56, blue: 0.0)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    in: RoundedRectangle(cornerRadius: 12)
                                )
                        }

                        Button {
                            if pip.isPiPActive {
                                pip.stopPiP()
                            } else {
                                pip.startPiP(label: "T3 Code · 60fps 极光浮窗")
                            }
                        } label: {
                            HStack {
                                Image(systemName: pip.isPiPActive ? "pip.exit" : "pip.enter")
                                Text(pip.isPiPActive ? "关闭 60fps 极光画中画浮窗" : "开启 60fps 极光光圈画中画（跨 App 可见）")
                            }
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(aurora, lineWidth: 1.2)
                            )
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task { await manager.syncTokensToMac() }
                            } label: {
                                Text("重新同步 Mac")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                            }

                            Button {
                                manager.stopAllActivities()
                                pip.stopPiP()
                            } label: {
                                Text("一键熄灭全部光圈")
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.48))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
        .onOpenURL { url in
            guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
            let host = comps.host ?? ""
            let q = Dictionary(uniqueKeysWithValues: (comps.queryItems ?? []).compactMap { item in
                item.value.map { (item.name, $0) }
            })
            if host == "start" {
                manager.startLocalPreview(
                    taskName: q["task"] ?? "T3 任务运行中",
                    actionDetail: q["detail"] ?? "knet-mac-mini 正在执行",
                    phase: q["phase"] ?? "running",
                    activeCount: Int(q["count"] ?? "1") ?? 1
                )
            } else if host == "stop" {
                manager.stopAllActivities()
                pip.stopPiP()
            } else if host == "pip" {
                pip.startPiP(label: q["task"] ?? "T3 Code · AI 运行中")
            }
        }
    }
}
