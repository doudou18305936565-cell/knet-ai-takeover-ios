import AVFoundation
import AVKit
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import QuartzCore
import UIKit

/// 原生真 60fps（VSync CADisplayLink + 运行态 CMTimebase + CVPixelBufferPool）极光光圈画中画引擎：
/// 修复 iOS 17+/27 AVSampleBufferDisplayLayer 必须绑定运行态 controlTimebase 并监听 isPictureInPicturePossible 的机制，
/// 点击后必弹 60fps 双层霓虹光圈旋转画中画浮窗，切回微信/T3/桌面后合法浮置最顶层。
@MainActor
final class AuroraPiPController: NSObject, ObservableObject, AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
    @Published var isPiPActive: Bool = false
    @Published var isPiPPossible: Bool = false
    @Published var statusText: String = "60fps 极光光圈画中画待命中"

    let displayLayer = AVSampleBufferDisplayLayer()
    private var pipController: AVPictureInPictureController?
    private var possibleObservation: NSKeyValueObservation?
    private var displayLink: CADisplayLink?
    private var pixelBufferPool: CVPixelBufferPool?
    private var formatDesc: CMVideoFormatDescription?
    private var startTimestamp: CFTimeInterval = 0
    private var frameCount: Int64 = 0
    private var wantPiPOnReady: Bool = false
    private var taskLabel: String = "T3 Code · 极光光圈运行中"

    private let width = 640
    private let height = 220
    private let fps: Int32 = 60
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    override init() {
        super.init()
        displayLayer.videoGravity = .resizeAspect
        setupTimebase()
        setupPixelBufferPool()
        setupAudioAndPiP()
        // 预先启动低负载帧泵，保证 displayLayer 始终有首帧在播，随时一键秒弹 PiP
        startFramePump()
    }

    private func setupTimebase() {
        var tb: CMTimebase?
        if CMTimebaseCreateWithSourceClock(
            allocator: kCFAllocatorDefault,
            sourceClock: CMClockGetHostTimeClock(),
            timebaseOut: &tb
        ) == noErr, let timebase = tb {
            CMTimebaseSetTime(timebase, time: .zero)
            CMTimebaseSetRate(timebase, rate: 1.0)
            displayLayer.controlTimebase = timebase
        }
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

        possibleObservation = ctrl.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] controller, _ in
            let possible = controller.isPictureInPicturePossible
            Task { @MainActor in
                guard let self else { return }
                self.isPiPPossible = possible
                if possible && self.wantPiPOnReady && !controller.isPictureInPictureActive {
                    self.wantPiPOnReady = false
                    controller.startPictureInPicture()
                }
            }
        }
    }

    func startPiP(label: String = "T3 Code · 极光光圈运行中") {
        taskLabel = label
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {}

        if displayLink == nil {
            startFramePump()
        }
        // 立刻喂入一帧并通知 AVKit 刷新 playback 状态
        enqueueAuroraFrame(elapsed: max(0, CACurrentMediaTime() - startTimestamp))
        pipController?.invalidatePlaybackState()

        guard let ctrl = pipController else {
            statusText = "画中画控制器未就绪"
            return
        }
        if ctrl.isPictureInPictureActive {
            statusText = "60fps 极光画中画已浮置顶层"
            return
        }
        if ctrl.isPictureInPicturePossible {
            ctrl.startPictureInPicture()
        } else {
            wantPiPOnReady = true
            statusText = "正在预热 60fps 极光渲染管线..."
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self, let c = self.pipController else { return }
                c.invalidatePlaybackState()
                if !c.isPictureInPictureActive && c.isPictureInPicturePossible {
                    self.wantPiPOnReady = false
                    c.startPictureInPicture()
                }
            }
        }
    }

    func stopPiP() {
        wantPiPOnReady = false
        pipController?.stopPictureInPicture()
        isPiPActive = false
        statusText = "60fps 极光画中画已关闭"
    }

    private func startFramePump() {
        stopFramePump()
        frameCount = 0
        startTimestamp = CACurrentMediaTime()
        if let tb = displayLayer.controlTimebase {
            CMTimebaseSetTime(tb, time: .zero)
            CMTimebaseSetRate(tb, rate: 1.0)
        }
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
        if frameCount == 3 {
            pipController?.invalidatePlaybackState()
        }
    }

    private func enqueueAuroraFrame(elapsed: Double) {
        if displayLayer.status == .failed {
            displayLayer.flush()
            setupTimebase()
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

        let nowTime = displayLayer.controlTimebase.map { CMTimebaseGetTime($0) } ?? CMTime(value: frameCount, timescale: fps)
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: fps),
            presentationTimeStamp: nowTime,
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

        // 1. 深空曜石底 + 双极光漂移光斑
        ctx.setFillColor(UIColor(red: 0.03, green: 0.04, blue: 0.09, alpha: 1.0).cgColor)
        ctx.fill(rect)

        let angle = CGFloat(elapsed * 2.8)
        let gx1 = w * 0.5 + cos(angle) * w * 0.38
        let gy1 = h * 0.5 + sin(angle) * h * 0.36
        if let auraGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                UIColor(red: 0.00, green: 0.96, blue: 1.0, alpha: 0.36).cgColor,
                UIColor(red: 0.72, green: 0.24, blue: 1.0, alpha: 0.16).cgColor,
                UIColor.clear.cgColor
            ] as CFArray,
            locations: [0.0, 0.48, 1.0]
        ) {
            ctx.drawRadialGradient(
                auraGrad,
                startCenter: CGPoint(x: gx1, y: gy1),
                startRadius: 6,
                endCenter: CGPoint(x: gx1, y: gy1),
                endRadius: 260,
                options: []
            )
        }

        // 2. 双层超亮 360° 霓虹极光流光边框
        let borderColors = [
            UIColor(red: 0.00, green: 0.96, blue: 1.0, alpha: 1.0).cgColor,
            UIColor(red: 0.24, green: 0.44, blue: 1.0, alpha: 1.0).cgColor,
            UIColor(red: 0.96, green: 0.22, blue: 0.90, alpha: 1.0).cgColor,
            UIColor(red: 0.00, green: 0.96, blue: 1.0, alpha: 1.0).cgColor
        ] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: borderColors, locations: [0.0, 0.33, 0.68, 1.0]) {
            let p1 = CGPoint(x: w * 0.5 + cos(angle) * w * 0.72, y: h * 0.5 + sin(angle) * h * 1.1)
            let p2 = CGPoint(x: w * 0.5 - cos(angle) * w * 0.72, y: h * 0.5 - sin(angle) * h * 1.1)

            // Bloom 外溢光晕
            ctx.saveGState()
            let outerPath = UIBezierPath(roundedRect: rect.insetBy(dx: 8, dy: 8), cornerRadius: 38).cgPath
            ctx.addPath(outerPath)
            ctx.setLineWidth(18)
            ctx.setAlpha(0.45)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(grad, start: p1, end: p2, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            ctx.restoreGState()

            // 锐利电光主边
            ctx.saveGState()
            ctx.addPath(outerPath)
            ctx.setLineWidth(6.5)
            ctx.setAlpha(1.0)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(grad, start: p1, end: p2, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            ctx.restoreGState()
        }

        // 3. 60fps 双波纹霓虹雷达光圈核心
        let pulse = CGFloat(0.5 + 0.5 * sin(elapsed * 5.2))
        let ripple1 = 22 + pulse * 24
        let ripple2 = 22 + CGFloat(0.5 + 0.5 * sin(elapsed * 5.2 + 2.2)) * 24
        ctx.setStrokeColor(UIColor(red: 0.00, green: 0.96, blue: 1.0, alpha: (1.0 - pulse) * 0.75).cgColor)
        ctx.setLineWidth(3.0)
        ctx.strokeEllipse(in: CGRect(x: 72 - ripple1, y: h * 0.5 - ripple1, width: ripple1 * 2, height: ripple1 * 2))

        ctx.setStrokeColor(UIColor(red: 0.96, green: 0.22, blue: 0.90, alpha: 0.45).cgColor)
        ctx.setLineWidth(2.2)
        ctx.strokeEllipse(in: CGRect(x: 72 - ripple2, y: h * 0.5 - ripple2, width: ripple2 * 2, height: ripple2 * 2))

        ctx.setFillColor(UIColor(red: 0.00, green: 0.96, blue: 1.0, alpha: 0.34 + pulse * 0.22).cgColor)
        ctx.fillEllipse(in: CGRect(x: 44, y: h * 0.5 - 28, width: 56, height: 56))
        ctx.setFillColor(UIColor(red: 0.16, green: 0.98, blue: 1.0, alpha: 1.0).cgColor)
        ctx.fillEllipse(in: CGRect(x: 58, y: h * 0.5 - 14, width: 28, height: 28))

        // 4. 高对比文本
        UIGraphicsPushContext(ctx)
        ctx.translateBy(x: 0, y: h)
        ctx.scaleBy(x: 1.0, y: -1.0)

        let sec = Int(elapsed)
        let mm = sec / 60
        let ss = sec % 60
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 40, weight: .black),
            .foregroundColor: UIColor.white
        ]
        let badgeAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 30, weight: .heavy),
            .foregroundColor: UIColor(red: 0.00, green: 0.96, blue: 1.0, alpha: 1.0)
        ]
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 25, weight: .semibold),
            .foregroundColor: UIColor.white.withAlphaComponent(0.84)
        ]
        ("T3 · AI 运行中" as NSString).draw(at: CGPoint(x: 126, y: 46), withAttributes: titleAttrs)
        (String(format: "%02d:%02d", mm, ss) as NSString).draw(at: CGPoint(x: w - 134, y: 52), withAttributes: badgeAttrs)
        (taskLabel as NSString).draw(at: CGPoint(x: 126, y: 118), withAttributes: subAttrs)
        UIGraphicsPopContext()

        return pb
    }

    // MARK: - AVPictureInPictureControllerDelegate
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            self.isPiPActive = true
            self.statusText = "60fps 极光光圈画中画已浮置顶层（切回 T3 / 微信均可见）"
        }
    }

    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
        Task { @MainActor in
            self.isPiPActive = false
            self.statusText = "画中画启动失败：\(error.localizedDescription)"
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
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
