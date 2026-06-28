//
//  ExternalDisplayRootView.swift
//  SmokeVision
//
//  Created by Mirek Roman on 21/04/2026.
//

import SwiftUI

/// Root view presented on the external display.
/// It provides a full-screen thermal stream together with
/// the real-time YOLO detection overlay.
struct ExternalDisplayRootView: View {

    @ObservedObject var stats: StreamStats
    @Binding var overlayRef: YOLOOverlayView?
    @Binding var selectedModel: YOLOModelID

    let throttleEnabled: Bool
    let limitedInterval: TimeInterval

    var body: some View {
        GeometryReader { geometry in
            ZStack {

                // Uniform background prevents unused display areas
                // from exposing the default system appearance.
                Color.black
                    .ignoresSafeArea()

                ThermalDetectionView.externalFullscreen(
                    stats: stats,
                    overlayRef: $overlayRef,
                    selectedModel: $selectedModel,
                    throttleEnabled: throttleEnabled,
                    limitedInterval: limitedInterval
                )

                // Rotate the rendered image to match the physical
                // orientation of the external monitor.
                .rotationEffect(.degrees(-90))

                // Preserve the original stream aspect ratio
                // after rotation.
                .aspectRatio(4.0 / 3.0, contentMode: .fit)

                // Scale the rendered content to maximize
                // the available display area.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(x: 1.8, y: 1.0)
                .clipped()
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height
            )
            .background(Color.black)
        }
        .background(Color.black)
    }
}
