import AVFoundation
import AVKit
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import QuartzCore
import UIKit

/// 原生真 60fps（VSync CADisplayLink + CVPixelBufferPool 零拷贝）极光画中画悬浮窗引擎：
/// 在内存中以 60fps 实时渲染 Retina 高清 360° 旋转青蓝紫极光辉光边框 + 液态呼吸指示灯「AI 接管中」浮窗，
/// 切到微信/小红书/抖音后合法浮置所有 App 最顶层，零卡顿、零内存抖动。
@MainActor
final class AuroraPiPController: NSObject, ObservableObject, AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
    @Published var isPiPActive: Bool = false
    @Published var statusText: String = "60fps 极光画中画浮窗待命中"

    let displayLayer = AVSampleBufferDisplayLayer()
    private var pipController: AVPictureInPictureController?
    private var displayLink: CADisplayLink?
    private var pixelBufferPool: CVPixelBufferPool?
    private var formatDesc: CMVideoFormatDescription?
    private var startTimestamp: CFTimeInterval = 0
    private var frameCount: Int64 = 0
    private var taskLabel: String = "knet-mac-mini 加密运行中"

    private let width = 640
    private let height = 210
    private let fps: Int32 = 60
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    override init() {
        super.init()
        displayLayer.videoGravity = .resizeAspect
        setupPixelBufferPool()
        setupAudioAndPiP()
    }

    private func setupPixelBufferPool() {
        let poolAttrs: [CFString: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey: 4
        ]
        let pbAttrs: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey: width,
            kCVPixelBufferHeightKey: height,
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        CVPixelBufferPoolCreate(
            kCFAllocatorDefault,
            poolAttrs as CFDictionary,
            pbAttrs as CFDictionary,
            &pixelBufferPool
        )
    }

    private func setupAudioAndPiP() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            statusText = "音频会话初始化警告：\(error.localizedDescription)"
        }

        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            statusText = "当前设备不支持画中画"
            return
        }
        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer,
            playbackDelegate: self
        )
        let ctrl = AVPictureInPictureController(contentSource: source)
        ctrl.delegate = self
        ctrl.canStartPictureInPictureAutomaticallyFromInline = true
        self.pipController = ctrl
    }

    func startPiP(label: String = "knet-mac-mini 加密运行中") {
        taskLabel = label
        startFramePump()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, let ctrl = self.pipController else { return }
            if !ctrl.isPictureInPictureActive {
                ctrl.startPictureInPicture()
            }
        }
    }

    func stopPiP() {
        pipController?.stopPictureInPicture()
        stopFramePump()
        isPiPActive = false
        statusText = "60fps 极光画中画已关闭"
    }

    private func startFramePump() {
        stopFramePump()
        frameCount = 0
        startTimestamp = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(onVSync(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopFramePump() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func onVSync(_ link: CADisplayLink) {
        let elapsed = max(0, link.timestamp - startTimestamp)
        enqueueAuroraFrame(elapsed: elapsed)
    }

    private func enqueueAuroraFrame(elapsed: Double) {
        if displayLayer.status == .failed {
            displayLayer.flush()
        }
        guard displayLayer.isReadyForMoreMediaData else { return }
        guard let pb = renderPixelBuffer(elapsed: elapsed) else { return }

        if formatDesc == nil {
            var fd: CMVideoFormatDescription?
            if CMVideoFormatDescriptionCreateForImageBuffer(
                allocator: kCFAllocatorDefault,
                imageBuffer: pb,
                formatDescriptionOut: &fd
            ) == noErr {
                formatDesc = fd
            }
        }
        guard let fd = formatDesc else { return }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: fps),
            presentationTimeStamp: CMTime(value: frameCount, timescale: fps),
            decodeTimeStamp: .invalid
        )
        var sampleBuffer: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pb,
            formatDescription: fd,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBuffer
        ) == noErr, let sb = sampleBuffer else { return }

        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sb, createIfNecessary: true) {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(
                dict,
                Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                Unmanaged.passUnretained(kCFBooleanTrue).toOpaque()
            )
        }
        displayLayer.enqueue(sb)
        frameCount += 1
    }

    private func renderPixelBuffer(elapsed: Double) -> CVPixelBuffer? {
        var pixelBuffer: CVPixelBuffer?
        guard let pool = pixelBufferPool,
              CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess,
              let pb = pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }

        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        guard let ctx = CGContext(
            data: base,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
            space: colorSpace,
            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        ) else { return nil }

        let w = CGFloat(width)
        let h = CGFloat(height)
        let rect = CGRect(x: 0, y: 0, width: w, height: h)

        // 1. 深空曜石暗场底色 + 缓慢漂移的极光环境反射光晕
        ctx.setFillColor(UIColor(red: 0.035, green: 0.045, blue: 0.09, alpha: 1.0).cgColor)
        ctx.fill(rect)

        let angle = CGFloat(elapsed * 2.1)
        let gx = w * 0.5 + cos(angle) * w * 0.34
        let gy = h * 0.5 + sin(angle) * h * 0.34
        if let auraGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                UIColor(red: 0.16, green: 0.90, blue: 1.0, alpha: 0.24).cgColor,
                UIColor(red: 0.56, green: 0.28, blue: 1.0, alpha: 0.12).cgColor,
                UIColor.clear.cgColor
            ] as CFArray,
            locations: [0.0, 0.45, 1.0]
        ) {
            ctx.drawRadialGradient(
                auraGrad,
                startCenter: CGPoint(x: gx, y: gy),
                startRadius: 8,
                endCenter: CGPoint(x: gx, y: gy),
                endRadius: 240,
                options: []
            )
        }

        // 2. 双层 360° 旋转极光流光边框（底层柔和外溢 Bloom + 顶层锐利高光环）
        let borderColors = [
            UIColor(red: 0.16, green: 0.92, blue: 1.0, alpha: 1.0).cgColor,
            UIColor(red: 0.25, green: 0.48, blue: 1.0, alpha: 1.0).cgColor,
            UIColor(red: 0.72, green: 0.28, blue: 1.0, alpha: 1.0).cgColor,
            UIColor(red: 0.16, green: 0.92, blue: 1.0, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: borderColors, locations: [0.0, 0.35, 0.7, 1.0]) {
            let p1 = CGPoint(x: w * 0.5 + cos(angle) * w * 0.65, y: h * 0.5 + sin(angle) * h * 0.95)
            let p2 = CGPoint(x: w * 0.5 - cos(angle) * w * 0.65, y: h * 0.5 - sin(angle) * h * 0.95)

            // Bloom 外溢光晕层
            ctx.saveGState()
            let outerPath = UIBezierPath(roundedRect: rect.insetBy(dx: 7, dy: 7), cornerRadius: 34).cgPath
            ctx.addPath(outerPath)
            ctx.setLineWidth(14)
            ctx.setAlpha(0.32)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(grad, start: p1, end: p2, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            ctx.restoreGState()

            // 锐利极光主边界
            ctx.saveGState()
            ctx.addPath(outerPath)
            ctx.setLineWidth(5.5)
            ctx.setAlpha(0.98)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(grad, start: p1, end: p2, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            ctx.restoreGState()
        }

        // 3. 60fps 液态呼吸极光脉动核心灯 + 扩散波纹
        let pulse = CGFloat(0.5 + 0.5 * sin(elapsed * 4.8))
        let rippleRadius = 18 + pulse * 20
        ctx.setStrokeColor(UIColor(red: 0.16, green: 0.92, blue: 1.0, alpha: (1.0 - pulse) * 0.55).cgColor)
        ctx.setLineWidth(2.5)
        ctx.strokeEllipse(in: CGRect(x: 68 - rippleRadius, y: h * 0.5 - rippleRadius, width: rippleRadius * 2, height: rippleRadius * 2))

        ctx.setFillColor(UIColor(red: 0.16, green: 0.92, blue: 1.0, alpha: 0.26 + pulse * 0.18).cgColor)
        ctx.fillEllipse(in: CGRect(x: 42, y: h * 0.5 - 26, width: 52, height: 52))
        ctx.setFillColor(UIColor(red: 0.20, green: 0.94, blue: 1.0, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: 56, y: h * 0.5 - 12, width: 24, height: 24))

        // 4. 清晰高对比排版（翻转坐标系适应 UIKit 文本绘制）
        UIGraphicsPushContext(ctx)
        ctx.translateBy(x: 0, y: h)
        ctx.scaleBy(x: 1.0, y: -1.0)

        let sec = Int(elapsed)
        let mm = sec / 60
        let ss = sec % 60
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 38, weight: .bold),
            .foregroundColor: UIColor.white
        ]
        let badgeAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .bold),
            .foregroundColor: UIColor(red: 0.24, green: 0.94, blue: 1.0, alpha: 1.0)
        ]
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 24, weight: .medium),
            .foregroundColor: UIColor.white.withAlphaComponent(0.76)
        ]
        ("AI 接管中" as NSString).draw(at: CGPoint(x: 118, y: 46), withAttributes: titleAttrs)
        (String(format: "%02d:%02d", mm, ss) as NSString).draw(at: CGPoint(x: w - 126, y: 52), withAttributes: badgeAttrs)
        (taskLabel as NSString).draw(at: CGPoint(x: 118, y: 114), withAttributes: subAttrs)
        UIGraphicsPopContext()

        return pb
    }

    // MARK: - AVPictureInPictureControllerDelegate
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            self.isPiPActive = true
            self.statusText = "60fps 极光画中画已浮置顶层（可切回小红书/微信查看）"
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            self.stopFramePump()
            self.isPiPActive = false
            self.statusText = "60fps 极光画中画已关闭"
        }
    }

    // MARK: - AVPictureInPictureSampleBufferPlaybackDelegate
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) {}
    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
    }
    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool { false }
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}
