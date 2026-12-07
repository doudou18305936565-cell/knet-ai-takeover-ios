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
    @StateObject private var manager = TakeoverManager()
    @StateObject private var pip = AuroraPiPController()

    private let aurora = LinearGradient(
        colors: [
            Color(red: 0.16, green: 0.90, blue: 1.00),
            Color(red: 0.25, green: 0.46, blue: 1.00),
            Color(red: 0.68, green: 0.29, blue: 1.00)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.05, blue: 0.10).ignoresSafeArea()

            Circle()
                .fill(Color(red: 0.16, green: 0.90, blue: 1.0).opacity(0.18))
                .frame(width: 320, height: 320)
                .blur(radius: 80)
                .offset(x: -110, y: -260)

            Circle()
                .fill(Color(red: 0.68, green: 0.29, blue: 1.0).opacity(0.20))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: 130, y: 240)

            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(aurora)
                        Text("AI 接管灵动岛")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(.white)
                        Text("iPhone 16 Pro Max · knet-mac-mini 专属")
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.top, 24)

                    // 极光画中画渲染宿主层（极小嵌入预览）
                    PiPLayerHostView(layer: pip.displayLayer)
                        .frame(height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(aurora.opacity(0.55), lineWidth: 1.2)
                        )

                    // 状态卡片
                    VStack(alignment: .leading, spacing: 10) {
                        Label("隔空推送状态", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color(red: 0.16, green: 0.90, blue: 1.0))
                        Text(manager.syncStatus)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.85))
                        if !manager.pushToStartTokenHex.isEmpty {
                            Text("Push-to-Start Token: \(manager.pushToStartTokenHex.prefix(20))...")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(.white.opacity(0.12), lineWidth: 1)
                    )

                    // 操作按钮
                    VStack(spacing: 12) {
                        Button {
                            manager.startLocalPreview()
                        } label: {
                            HStack {
                                Image(systemName: "sparkles")
                                Text("立刻点亮真·极光灵动岛")
                            }
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(aurora, in: RoundedRectangle(cornerRadius: 14))
                        }

                        Button {
                            if pip.isPiPActive {
                                pip.stopPiP()
                            } else {
                                pip.startPiP(label: "Mac 远程运行中")
                            }
                        } label: {
                            HStack {
                                Image(systemName: pip.isPiPActive ? "pip.exit" : "pip.enter")
                                Text(pip.isPiPActive ? "关闭极光画中画浮窗" : "开启极光画中画悬浮窗（跨 App 可见）")
                            }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(aurora.opacity(0.65), lineWidth: 1)
                            )
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task { await manager.syncTokensToMac() }
                            } label: {
                                Text("重新同步 Mac")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                            }

                            Button {
                                UIPasteboard.general.string = manager.pushToStartTokenHex
                                manager.syncStatus = "已复制 Push-to-Start Token 到剪贴板"
                            } label: {
                                Text("复制推送令牌")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }

                        if manager.isLocalActivityRunning {
                            Button {
                                manager.stopAllActivities()
                            } label: {
                                Text("熄灭当前灵动岛")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.45))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
        }
        .preferredColorScheme(.dark)
        .onOpenURL { url in
            // 支持通过 URL Scheme (knettakeover://start?task=... 或 stop 或 pip) 远程拉起
            guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
            let host = comps.host ?? ""
            let q = Dictionary(uniqueKeysWithValues: (comps.queryItems ?? []).compactMap { item in
                item.value.map { (item.name, $0) }
            })
            if host == "start" {
                manager.startLocalPreview(
                    taskName: q["task"] ?? "AI 接管中",
                    actionDetail: q["detail"] ?? "正在由 knet-mac-mini 操控"
                )
            } else if host == "stop" {
                manager.stopAllActivities()
                pip.stopPiP()
            } else if host == "pip" {
                pip.startPiP(label: q["task"] ?? "AI 接管中")
            }
        }
    }
}
