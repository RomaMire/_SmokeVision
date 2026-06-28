//
//  ContentView.swift
//  StartDemo
//

import SwiftUI

/// Main application view responsible for controlling the thermal stream,
/// YOLO analysis pipeline and presentation on both the device
/// and an external display.
struct ContentView: View {

    @State private var showExternalStream = false
    @StateObject private var stats = StreamStats()

    @State private var overlayRef: YOLOOverlayView? = nil

    /// Default model loaded during application startup.
    @State private var selectedModel: YOLOModelID = .nano

    /// Controls whether inference is executed periodically
    /// or continuously.
    @State private var throttleEnabled = true

    @State private var limitedInterval: TimeInterval = 0.2

    /// Determines whether the processed stream is presented
    /// on the device or an external display.
    @State private var showOnExternalDisplay = false

    /// Cached values refreshed once per second to avoid
    /// unnecessary SwiftUI updates.
    @State private var displayedStreamFPS: Double = 0
    @State private var displayedYOLOFPS: Double = 0
    @State private var displayedModelName: String = YOLOModelID.nano.rawValue
    @State private var displayedModeLabel: String = "Limited (5.0 Hz)"

    /// Periodically refreshes the displayed performance metrics.
    private let uiRefreshTimer =
        Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    var body: some View {

        VStack(spacing: 16) {

            Text("SmokeVision")
                .font(.largeTitle)
                .bold()

            Button(showExternalStream ? "Stop stream" : "Start thermal detection") {

                showExternalStream.toggle()

                if !showExternalStream {

                    // Stop all streaming and inference components
                    // when the session is terminated.
                    ExternalDisplayManager.shared.hideExternalDisplay()

                    VLCStreamController.shared.stopStream()
                    YOLOStreamController.shared.stopAnalyzing()

                    overlayRef?.setDetections([])

                    stats.yoloFPS = 0
                    stats.streamFPS = 0

                    displayedStreamFPS = 0
                    displayedYOLOFPS = 0
                    displayedModelName = selectedModel.rawValue
                    displayedModeLabel = analysisModeLabel

                } else {

                    applyCurrentAnalysisMode()

                    displayedModelName = selectedModel.rawValue
                    displayedModeLabel = analysisModeLabel

                    updateDisplayTarget()
                }
            }
            .padding()
            .background(Color.blue.opacity(0.8))
            .foregroundColor(.white)
            .cornerRadius(12)

            if showExternalStream {

                // Switch between the phone preview
                // and the external display.
                Button {
                    toggleDisplayTarget()
                } label: {
                    Text(displayTargetButtonTitle)
                        .font(.headline)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 22)
                        .background(displayTargetButtonColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }

                Group {

                    if !showOnExternalDisplay {

                        ThermalDetectionView.phonePreview(
                            stats: stats,
                            overlayRef: $overlayRef,
                            selectedModel: $selectedModel,
                            throttleEnabled: throttleEnabled,
                            limitedInterval: limitedInterval
                        )

                    } else {

                        // Placeholder shown while rendering
                        // is redirected to the external monitor.
                        VStack(spacing: 8) {
                            Image(systemName: "display")
                                .font(.system(size: 34))
                                .foregroundColor(.green)

                            Text("External display")
                                .font(.subheadline)
                                .foregroundColor(.gray.opacity(0.9))
                        }
                        .padding(.vertical, 20)
                        .padding(.horizontal, 28)
                        .background(Color.black.opacity(0.75))
                        .cornerRadius(12)
                    }
                }

                // Runtime model selection.
                HStack(spacing: 10) {
                    modelButton(title: "nano", id: .nano)
                    modelButton(title: "small", id: .small)
                    modelButton(title: "medium", id: .medium)
                    modelButton(title: "large", id: .large)
                    modelButton(title: "xlarge", id: .xlarge)
                }

                // Inference scheduling controls.
                VStack(spacing: 12) {

                    Toggle(isOn: $throttleEnabled) {
                        Text("Limited mode")
                            .font(.headline)
                    }
                    .onChange(of: throttleEnabled) { _, _ in
                        applyCurrentAnalysisMode()
                        refreshExternalDisplayIfNeeded()
                    }

                    HStack(spacing: 10) {
                        intervalButton(title: "5 Hz", interval: 0.2)
                        intervalButton(title: "10 Hz", interval: 0.1)
                        maxButton(title: "MAX")
                    }
                }

                // Runtime performance metrics.
                VStack(alignment: .leading, spacing: 6) {
                    Text("Active model: \(displayedModelName)")
                    Text("Active mode: \(displayedModeLabel)")
                    Text("Display target: \(showOnExternalDisplay ? "External display" : "Phone")")
                    Text(String(format: "Stream FPS: %.1f", displayedStreamFPS))
                    Text(String(format: "CNN FPS: %.1f", displayedYOLOFPS))
                }
                .font(.caption)
                .padding(8)
                .background(.black.opacity(0.6))
                .foregroundColor(.white)
                .cornerRadius(8)
            }

            Spacer()
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .top
        )
        .padding(.top, 20)
        .padding(.horizontal)

        // Refresh displayed metrics independently
        // of the inference frequency.
        .onReceive(uiRefreshTimer) { _ in
            refreshDisplayedStats()
        }

        .onAppear {

            // Restore the external presentation
            // if the stream is already active.
            if showExternalStream {
                updateDisplayTarget()
            }
        }
    }

    // MARK: - UI helpers

    /// Creates a model selection button.
    private func modelButton(title: String, id: YOLOModelID) -> some View {
        ...
    }

    /// Creates a button selecting a predefined
    /// inference interval.
    private func intervalButton(title: String, interval: TimeInterval) -> some View {
        ...
    }

    /// Creates a button enabling continuous inference.
    private func maxButton(title: String) -> some View {
        ...
    }

    /// Returns whether the specified inference interval
    /// is currently active.
    private func isSelectedLimitedInterval(_ interval: TimeInterval) -> Bool {
        ...
    }

    /// Generates a readable description of
    /// the current analysis mode.
    private var analysisModeLabel: String {
        ...
    }

    /// Returns the title corresponding
    /// to the current display destination.
    private var displayTargetButtonTitle: String {
        ...
    }

    private var displayTargetButtonColor: Color {
        ...
    }

    /// Switches the output between the device screen
    /// and the external display.
    private func toggleDisplayTarget() {
        ...
    }

    /// Updates the active rendering destination
    /// according to the selected presentation mode.
    private func updateDisplayTarget() {
        ...
    }

    /// Refreshes the external presentation after
    /// configuration changes.
    private func refreshExternalDisplayIfNeeded() {
        ...
    }

    /// Applies the selected inference scheduling mode
    /// to the YOLO analysis controller.
    private func applyCurrentAnalysisMode() {
        ...
    }

    /// Switches the active YOLO model and refreshes
    /// the external presentation when required.
    private func switchModel(to id: YOLOModelID) {
        ...
    }

    /// Updates the values presented by the user interface.
    private func refreshDisplayedStats() {
        ...
    }
}
