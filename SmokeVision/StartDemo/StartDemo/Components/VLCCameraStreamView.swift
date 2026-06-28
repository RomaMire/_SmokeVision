//
//  VLCCameraStreamView.swift
//  SmokeVision
//
//  Created by Mirek Roman on 12/12/2025.
//
import SwiftUI
import MobileVLCKit
import UIKit

/// UIView container providing a valid rendering surface for MobileVLCKit.
/// Playback initialization is deferred until the view is attached to the
/// window hierarchy and receives its final layout dimensions.
final class VLCContainerView: UIView {

    var onReady: ((UIView) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        notifyIfReady()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        notifyIfReady()
    }

    /// Ensures that rendering starts only after the view becomes
    /// visible and its rendering area has been fully established.
    private func notifyIfReady() {
        guard window != nil else { return }
        guard bounds.width > 0, bounds.height > 0 else { return }

        DispatchQueue.main.async {
            self.onReady?(self)
        }
    }
}

struct VLCCameraStreamView: UIViewRepresentable {

    @ObservedObject var stats: StreamStats
    var onUIViewReady: ((UIView) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(stats: stats, onUIViewReady: onUIViewReady)
    }

    func makeUIView(context: Context) -> VLCContainerView {
        let view = VLCContainerView()
        view.backgroundColor = .black

        view.onReady = { uiView in
            context.coordinator.attachAndStartIfNeeded(uiView)
        }

        return view
    }

    func updateUIView(_ uiView: VLCContainerView, context: Context) {
        context.coordinator.attachAndStartIfNeeded(uiView)
    }

    /// Coordinates the interaction between the SwiftUI lifecycle
    /// and the MobileVLCKit rendering engine.
    final class Coordinator {

        /// Shared controller responsible for managing
        /// the RTSP connection and playback lifecycle.
        private let controller = VLCStreamController.shared

        private let stats: StreamStats
        private let onUIViewReady: ((UIView) -> Void)?

        /// Keeps a reference to the currently attached rendering view
        /// to prevent redundant renderer reattachment.
        private weak var attachedView: UIView?

        /// Ensures that the RTSP stream is initialized only once.
        private var didStartStream = false

        init(
            stats: StreamStats,
            onUIViewReady: ((UIView) -> Void)?
        ) {
            self.stats = stats
            self.onUIViewReady = onUIViewReady
        }

        func attachAndStartIfNeeded(_ view: UIView) {

            // Rendering can begin only after the view becomes part
            // of the active window hierarchy.
            guard view.window != nil else {
                print("VLC attach skipped: view.window == nil")
                return
            }

            // Wait until Auto Layout provides the final rendering size.
            guard view.bounds.width > 0, view.bounds.height > 0 else {
                print("VLC attach skipped: bounds == \(view.bounds)")
                return
            }

            if attachedView !== view {
                attachedView = view

                print("VLC attaching to ready view")
                print("VLC view window:", view.window as Any)
                print("VLC view screen:", view.window?.screen as Any)
                print("VLC view bounds:", view.bounds)

                // Reattach the renderer only when the rendering surface changes.
                controller.attach(to: view)
            }

            if !didStartStream {
                didStartStream = true

                // Start the RTSP stream during the first successful initialization.
                controller.startStream(stats: stats)

                print("VLC stream started from ready view")
            }

            // A short delay ensures that the renderer is fully initialized
            // before exposing the view to subsequent processing stages.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.onUIViewReady?(view)
            }
        }
    }
}
