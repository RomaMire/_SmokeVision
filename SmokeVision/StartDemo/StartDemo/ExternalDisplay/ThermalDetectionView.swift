//
//  ThermalDetectionView.swift
//  SmokeVision
//
//  Created by Mirek Roman on 21/04/2026.
//

import SwiftUI

/// SwiftUI view combining the thermal video stream with the YOLO detection overlay.
/// The component is reused both in the phone preview and on the external display.
struct ThermalDetectionView: View {

    @ObservedObject var stats: StreamStats
    @Binding var overlayRef: YOLOOverlayView?
    @Binding var selectedModel: YOLOModelID

    let throttleEnabled: Bool
    let limitedInterval: TimeInterval

    let frameHeight: CGFloat?
    let horizontalPadding: CGFloat
    let cornerRadius: CGFloat
    let showsOverlay: Bool
    let fillsAvailableSpace: Bool

    var body: some View {
        ZStack {
            VLCCameraStreamView(stats: stats) { view in

                // Start analysis only after the VLC rendering view
                // has been attached to the window hierarchy.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    guard view.window != nil else {
                        print("YOLO skipped: view has no window")
                        return
                    }

                    print("YOLO START on screen:", view.window?.screen as Any)

                    YOLOStreamController.shared.startAnalyzing(view: view, stats: stats)

                    if let overlayRef, showsOverlay {
                        YOLOStreamController.shared.attachOverlay(overlayRef)
                    }

                    YOLOEngine.shared.setActiveModel(selectedModel)
                    applyCurrentAnalysisMode()
                }
            }
            .applyIfLet(frameHeight) { view, height in
                view.frame(height: height)
            }
            .applyFillIfNeeded(fillsAvailableSpace)
            .cornerRadius(cornerRadius)
            .clipped()
            .padding(.horizontal, horizontalPadding)

            if showsOverlay {
                YOLOOverlayContainer { overlay in

                    // Keep a reference to the UIKit overlay so that
                    // detection results can be rendered outside SwiftUI.
                    self.overlayRef = overlay
                    YOLOStreamController.shared.attachOverlay(overlay)
                }
                .applyIfLet(frameHeight) { view, height in
                    view.frame(height: height)
                }
                .applyFillIfNeeded(fillsAvailableSpace)
                .padding(.horizontal, horizontalPadding)

                // The overlay is visual only and should not intercept
                // touch events intended for underlying controls.
                .allowsHitTesting(false)
            }
        }
        .applyFillIfNeeded(fillsAvailableSpace)
    }

    /// Applies the selected inference scheduling strategy.
    private func applyCurrentAnalysisMode() {
        if throttleEnabled {
            YOLOStreamController.shared.setAnalysisMode(.limited(interval: limitedInterval))
        } else {
            YOLOStreamController.shared.setAnalysisMode(.unlimited)
        }
    }
}

// MARK: - Presets

extension ThermalDetectionView {

    /// Creates a compact stream preview optimized for the phone interface.
    static func phonePreview(
        stats: StreamStats,
        overlayRef: Binding<YOLOOverlayView?>,
        selectedModel: Binding<YOLOModelID>,
        throttleEnabled: Bool,
        limitedInterval: TimeInterval
    ) -> ThermalDetectionView {
        ThermalDetectionView(
            stats: stats,
            overlayRef: overlayRef,
            selectedModel: selectedModel,
            throttleEnabled: throttleEnabled,
            limitedInterval: limitedInterval,
            frameHeight: 350,
            horizontalPadding: 16,
            cornerRadius: 10,
            showsOverlay: true,
            fillsAvailableSpace: false
        )
    }

    /// Creates a full-screen stream view intended for the external display.
    static func externalFullscreen(
        stats: StreamStats,
        overlayRef: Binding<YOLOOverlayView?>,
        selectedModel: Binding<YOLOModelID>,
        throttleEnabled: Bool,
        limitedInterval: TimeInterval
    ) -> ThermalDetectionView {
        ThermalDetectionView(
            stats: stats,
            overlayRef: overlayRef,
            selectedModel: selectedModel,
            throttleEnabled: throttleEnabled,
            limitedInterval: limitedInterval,
            frameHeight: nil,
            horizontalPadding: 0,
            cornerRadius: 0,
            showsOverlay: true,
            fillsAvailableSpace: true
        )
    }
}

// MARK: - Helpers

private extension View {

    /// Applies a view modifier only when an optional value is available.
    @ViewBuilder
    func applyIfLet<T, Content: View>(
        _ value: T?,
        transform: (Self, T) -> Content
    ) -> some View {
        if let value {
            transform(self, value)
        } else {
            self
        }
    }

    /// Expands the view to fill the available space when required
    /// by the selected presentation mode.
    @ViewBuilder
    func applyFillIfNeeded(_ enabled: Bool) -> some View {
        if enabled {
            self.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            self
        }
    }
}
