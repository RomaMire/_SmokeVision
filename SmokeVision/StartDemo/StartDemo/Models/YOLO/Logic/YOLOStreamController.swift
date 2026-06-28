//
//  YOLOStreamController.swift
//  SmokeVision
//
//  Created by Mirek Roman on 21/04/2026.
//

import Foundation
import UIKit

/// Main controller responsible for coordinating real-time YOLO analysis
/// on frames captured from the active video rendering view.
@MainActor
final class YOLOStreamController {

    /// Shared instance ensuring a single analysis pipeline
    /// throughout the application lifecycle.
    static let shared = YOLOStreamController()
    private init() {}

    /// Defines whether inference is executed at a fixed interval
    /// or continuously as soon as the previous prediction completes.
    enum AnalysisMode: Equatable {
        case limited(interval: TimeInterval)
        case unlimited
    }

    private var timer: Timer?
    private weak var targetView: UIView?
    private weak var stats: StreamStats?
    private weak var overlay: YOLOOverlayView?

    /// Captures frames from the currently displayed stream
    /// and converts them into pixel buffers accepted by the YOLO engine.
    private let captureSource = YOLOViewCaptureSource()

    /// Prevents overlapping inference tasks.
    private var isBusy = false

    /// Temporarily blocks analysis during model replacement.
    private var isSwitchingModel = false

    /// Stores the current state of the analysis pipeline.
    private var isAnalyzing = false

    private var lastFpsLog: CFAbsoluteTime = 0
    private var lastInferenceEnd: CFAbsoluteTime = 0

    /// Default throttled mode reduces computational load
    /// on the mobile device.
    private(set) var analysisMode: AnalysisMode = .limited(interval: 0.2)

    // MARK: - Overlay

    /// Connects the detection overlay used to visualize
    /// bounding boxes returned by the YOLO model.
    func attachOverlay(_ overlay: YOLOOverlayView) {
        self.overlay = overlay
        print("YOLO overlay attached")
    }

    // MARK: - Start / Stop

    func startAnalyzing(view: UIView, stats: StreamStats) {
        print("YOLO startAnalyzing()")

        let isSameView = (targetView === view)

        self.targetView = view
        self.stats = stats

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            print("YOLO targetView window:", view.window as Any)
            print("YOLO targetView screen:", view.window?.screen as Any)
            print("YOLO targetView bounds:", view.bounds)
        }

        if isSameView && isAnalyzing {
            print("YOLO startAnalyzing(): same view already active")
            return
        }

        // Reset runtime state when a new analysis session starts.
        self.isBusy = false
        self.isSwitchingModel = false
        self.lastFpsLog = 0
        self.lastInferenceEnd = 0
        stats.yoloFPS = 0
        overlay?.setDetections([])

        if isAnalyzing {
            print("YOLO startAnalyzing(): switching target view while running")
            return
        }

        self.isAnalyzing = true
        startCurrentMode()
    }

    func stopAnalyzing() {
        print("YOLO stopAnalyzing()")

        isAnalyzing = false

        timer?.invalidate()
        timer = nil

        targetView = nil

        stats?.yoloFPS = 0
        stats = nil

        overlay?.setDetections([])
        overlay = nil

        isBusy = false
        isSwitchingModel = false
        lastFpsLog = 0
        lastInferenceEnd = 0
    }

    // MARK: - Analysis mode

    /// Updates inference scheduling mode and restarts
    /// the active scheduler if analysis is already running.
    func setAnalysisMode(_ mode: AnalysisMode) {
        guard analysisMode != mode else { return }

        analysisMode = mode
        print("YOLO analysis mode changed to: \(modeDescription(mode))")

        guard isAnalyzing else { return }
        startCurrentMode()
    }

    /// Convenience API used to switch between throttled
    /// and continuous inference execution.
    func setThrottleEnabled(_ enabled: Bool, interval: TimeInterval = 0.2) {
        if enabled {
            setAnalysisMode(.limited(interval: interval))
        } else {
            setAnalysisMode(.unlimited)
        }
    }

    // MARK: - Model switching

    /// Switches the active YOLO model and prevents inference
    /// from running during the replacement process.
    func switchModel(_ id: YOLOModelID) {
        guard !isSwitchingModel else { return }

        isSwitchingModel = true
        isBusy = true

        stats?.yoloFPS = 0
        overlay?.setDetections([])

        YOLOEngine.shared.setActiveModel(id)
        print("YOLO model switched to:", id.rawValue)

        lastInferenceEnd = 0

        isBusy = false
        isSwitchingModel = false

        if isAnalyzing, case .unlimited = analysisMode {
            tick()
        }
    }

    // MARK: - Mode control

    /// Starts the scheduler matching the currently selected
    /// analysis mode.
    private func startCurrentMode() {
        timer?.invalidate()
        timer = nil

        guard isAnalyzing else { return }

        switch analysisMode {
        case .limited(let interval):
            print("YOLO limited mode started, interval = \(interval)s")

            timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                guard let self else { return }
                Task { @MainActor in
                    self.tick()
                }
            }

        case .unlimited:
            print("YOLO unlimited mode started")
            tick()
        }
    }

    // MARK: - Tick

    /// Executes one analysis cycle: captures the current frame,
    /// runs YOLO inference and updates the overlay with detections.
    private func tick() {
        guard isAnalyzing else { return }
        guard !isSwitchingModel else { return }
        guard !isBusy else { return }
        guard let view = targetView else { return }
        guard let stats else { return }

        guard view.window != nil else {
            stats.yoloFPS = 0
            overlay?.setDetections([])
            print("YOLO tick skipped: targetView.window == nil")
            return
        }

        guard let pb = captureSource.capturePixelBufferFromWindowCroppingToView(
            view,
            targetSize: CGSize(width: 640, height: 640)
        ) else {
            stats.yoloFPS = 0
            overlay?.setDetections([])
            print("capturePixelBufferFromWindowCroppingToView = nil")
            return
        }

        isBusy = true
        let t0 = CFAbsoluteTimeGetCurrent()

        // Inference is executed outside the main actor to avoid blocking
        // the user interface while keeping UI updates on the main thread.
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }

            do {
                let dets = try YOLOEngine.shared.predict(pixelBuffer: pb)

                let tEnd = CFAbsoluteTimeGetCurrent()
                let dt = tEnd - t0
                let inferenceMs = dt * 1000.0

                await MainActor.run {
                    let effectiveFPS: Double
                    if self.lastInferenceEnd > 0 {
                        effectiveFPS = 1.0 / max(0.0001, (tEnd - self.lastInferenceEnd))
                    } else {
                        effectiveFPS = 0
                    }

                    self.lastInferenceEnd = tEnd

                    stats.yoloFPS = effectiveFPS
                    self.overlay?.setDetections(dets)

                    let now = tEnd
                    if now - self.lastFpsLog > 1.0 {
                        print(
                            "YOLO mode=\(self.modeDescription(self.analysisMode)) | " +
                            "effective FPS ~ \(String(format: "%.1f", effectiveFPS)) | " +
                            "infer \(String(format: "%.1f", inferenceMs)) ms | dets=\(dets.count)"
                        )

                        if let first = dets.first {
                            print(
                                "YOLO first det: label=\(first.label) " +
                                "conf=\(String(format: "%.2f", first.confidence)) " +
                                "rect=\(first.rect)"
                            )
                        } else {
                            print("YOLO: 0 dets")
                        }

                        self.lastFpsLog = now
                    }

                    self.isBusy = false

                    // In unlimited mode, the next cycle starts immediately
                    // after the previous inference has completed.
                    if self.isAnalyzing,
                       !self.isSwitchingModel,
                       case .unlimited = self.analysisMode {
                        self.tick()
                    }
                }

            } catch {
                await MainActor.run {
                    stats.yoloFPS = 0
                    self.overlay?.setDetections([])
                    self.isBusy = false

                    print("YOLO error:", error)

                    if self.isAnalyzing,
                       !self.isSwitchingModel,
                       case .unlimited = self.analysisMode {
                        self.tick()
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    /// Provides a readable description of the current
    /// analysis scheduling mode for diagnostic logs.
    private func modeDescription(_ mode: AnalysisMode) -> String {
        switch mode {
        case .limited(let interval):
            let hz = interval > 0 ? 1.0 / interval : 0
            return "limited (\(String(format: "%.2f", interval)) s / \(String(format: "%.1f", hz)) Hz)"
        case .unlimited:
            return "unlimited"
        }
    }
}
