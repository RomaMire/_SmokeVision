//
//  ExternalDisplayManager.swift
//  SmokeVision
//
//  Created by Mirek Roman on 21/04/2026.
//

import SwiftUI
import UIKit

/// Manages the lifecycle of the application window displayed
/// on an external screen connected to the iOS device.
@MainActor
final class ExternalDisplayManager: ObservableObject {

    /// Shared manager responsible for handling
    /// a single external display session.
    static let shared = ExternalDisplayManager()

    /// Dedicated window presented on the external display.
    private var externalWindow: UIWindow?

    private init() {}

    /// Indicates whether an external display
    /// is currently connected to the device.
    var isExternalScreenAvailable: Bool {
        externalWindowScene() != nil
    }

    /// Returns the currently connected external screen.
    func connectedScreen() -> UIScreen? {
        externalWindowScene()?.screen
    }

    /// Creates or updates the external application window
    /// responsible for presenting the thermal stream.
    func showExternalDisplay(
        stats: StreamStats,
        overlayRef: Binding<YOLOOverlayView?>,
        selectedModel: Binding<YOLOModelID>,
        throttleEnabled: Bool,
        limitedInterval: TimeInterval
    ) {
        guard let windowScene = externalWindowScene() else {
            print("ExternalDisplayManager: no external display scene connected")
            hideExternalDisplay()
            return
        }

        let rootView = ExternalDisplayRootView(
            stats: stats,
            overlayRef: overlayRef,
            selectedModel: selectedModel,
            throttleEnabled: throttleEnabled,
            limitedInterval: limitedInterval
        )

        let hostingController = UIHostingController(rootView: rootView)
        hostingController.view.backgroundColor = .black

        let window: UIWindow

        // Reuse the existing window when the same external
        // display remains connected.
        if let existingWindow = externalWindow,
           existingWindow.windowScene === windowScene {

            window = existingWindow
            window.rootViewController = hostingController

        } else {

            // Dispose of the previous window before creating
            // a new one for another external display session.
            externalWindow?.isHidden = true
            externalWindow = nil

            window = UIWindow(windowScene: windowScene)
            window.frame = windowScene.coordinateSpace.bounds
            window.rootViewController = hostingController

            externalWindow = window
        }

        window.isHidden = false

        print("ExternalDisplayManager: external display shown on \(windowScene.screen.bounds)")
    }

    /// Releases the external window and removes
    /// all associated view controllers.
    func hideExternalDisplay() {
        externalWindow?.isHidden = true
        externalWindow?.rootViewController = nil
        externalWindow = nil

        print("ExternalDisplayManager: external display hidden")
    }

    /// Refreshes the external presentation after
    /// configuration changes without recreating the manager.
    func refreshIfNeeded(
        stats: StreamStats,
        overlayRef: Binding<YOLOOverlayView?>,
        selectedModel: Binding<YOLOModelID>,
        throttleEnabled: Bool,
        limitedInterval: TimeInterval
    ) {
        guard externalWindow != nil else { return }

        guard externalWindowScene() != nil else {
            hideExternalDisplay()
            return
        }

        showExternalDisplay(
            stats: stats,
            overlayRef: overlayRef,
            selectedModel: selectedModel,
            throttleEnabled: throttleEnabled,
            limitedInterval: limitedInterval
        )
    }

    /// Returns the UIWindowScene associated with
    /// the external display instead of the primary device screen.
    private func externalWindowScene() -> UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.screen != UIScreen.main }
    }
}
