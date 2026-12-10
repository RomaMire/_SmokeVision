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

    // default start model
    @State private var selectedModel: YOLOModelID = .nano

    // YOLO analysis mode UI
    @State private var throttleEnabled = true
    @State private var limitedInterval: TimeInterval = 0.2   // default 5 Hz

    // choose where thermal view + bbox should be displayed
    @State private var showOnExternalDisplay = false

    /// Cached values refreshed once per second to avoid
       /// unnecessary SwiftUI updates.
    @State private var displayedStreamFPS: Double = 0
    @State private var displayedYOLOFPS: Double = 0
    @State private var displayedModelName: String = YOLOModelID.nano.rawValue
    @State private var displayedModeLabel: String = "Limited (5.0 Hz)"

    /// Periodically refreshes the displayed performance metrics.
    private let uiRefreshTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    var body: some View {

        VStack(spacing: 16) {

            // TITLE
            Text("SmokeVision")
                .font(.largeTitle)
                .bold()

            // START / STOP
            Button(showExternalStream ? "Stop stream" : "Start thermal detection") {
                showExternalStream.toggle()

                if !showExternalStream {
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

                // EXTERNAL DISPLAY BUTTON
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

                // THERMAL VIEW / PLACEHOLDER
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

                // MODEL BUTTONS
                HStack(spacing: 10) {
                    modelButton(title: "nano", id: .nano)
                    modelButton(title: "small", id: .small)
                    modelButton(title: "medium", id: .medium)
                    modelButton(title: "large", id: .large)
                    modelButton(title: "xlarge", id: .xlarge)
                }

                // ANALYSIS MODE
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

                // STATS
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
        .onReceive(uiRefreshTimer) { _ in
            refreshDisplayedStats()
        }
        .onAppear {
            if showExternalStream {
                updateDisplayTarget()
            }
        }
    }

    // MARK: - UI helpers
    /// Creates a model selection button.
    private func modelButton(title: String, id: YOLOModelID) -> some View {
        Button(title) {
            switchModel(to: id)
        }
        .font(.caption)
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(selectedModel == id ? Color.green.opacity(0.8) : Color.gray.opacity(0.6))
        .foregroundColor(.white)
        .cornerRadius(10)
    }
    /// Creates a button selecting a predefined
    /// inference interval.
    private func intervalButton(title: String, interval: TimeInterval) -> some View {
        Button(title) {
            throttleEnabled = true
            limitedInterval = interval
            applyCurrentAnalysisMode()
            refreshExternalDisplayIfNeeded()
        }
        .font(.caption)
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(isSelectedLimitedInterval(interval) ? Color.orange.opacity(0.85) : Color.gray.opacity(0.6))
        .foregroundColor(.white)
        .cornerRadius(10)
    }
    /// Creates a button enabling continuous inference.
    private func maxButton(title: String) -> some View {
        Button(title) {
            throttleEnabled = false
            applyCurrentAnalysisMode()
            refreshExternalDisplayIfNeeded()
        }
        .font(.caption)
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(!throttleEnabled ? Color.red.opacity(0.85) : Color.gray.opacity(0.6))
        .foregroundColor(.white)
        .cornerRadius(10)
    }
    /// Returns whether the specified inference interval
    /// is currently active.
    private func isSelectedLimitedInterval(_ interval: TimeInterval) -> Bool {
        throttleEnabled && abs(limitedInterval - interval) < 0.0001
    }
    /// Generates a readable description of
     /// the current analysis mode.
    private var analysisModeLabel: String {
        if throttleEnabled {
            let hz = limitedInterval > 0 ? 1.0 / limitedInterval : 0
            return String(format: "Limited (%.1f Hz)", hz)
        } else {
            return "Unlimited"
        }
    }
    /// Returns the title corresponding
    /// to the current display destination.
    private var displayTargetButtonTitle: String {
        if showOnExternalDisplay {
            return "Phone display"
        } else {
            return "External display"
        }
    }

    private var displayTargetButtonColor: Color {
        showOnExternalDisplay ? .green : .blue
    }
    /// Switches the output between the device screen
     /// and the external display.
    private func toggleDisplayTarget() {
        if showOnExternalDisplay {
            showOnExternalDisplay = false
            ExternalDisplayManager.shared.hideExternalDisplay()
            overlayRef?.setDetections([])
            stats.yoloFPS = 0
        } else {
            guard ExternalDisplayManager.shared.isExternalScreenAvailable else {
                print("External display is not connected")
                return
            }

            showOnExternalDisplay = true
            overlayRef?.setDetections([])
            stats.yoloFPS = 0
        }

        updateDisplayTarget()
    }
    /// Updates the active rendering destination
      /// according to the selected presentation mode.
    private func updateDisplayTarget() {
        guard showExternalStream else {
            ExternalDisplayManager.shared.hideExternalDisplay()
            return
        }

        if showOnExternalDisplay {
            guard ExternalDisplayManager.shared.isExternalScreenAvailable else {
                print("External display is not connected")
                showOnExternalDisplay = false
                ExternalDisplayManager.shared.hideExternalDisplay()
                return
            }

            ExternalDisplayManager.shared.showExternalDisplay(
                stats: stats,
                overlayRef: $overlayRef,
                selectedModel: $selectedModel,
                throttleEnabled: throttleEnabled,
                limitedInterval: limitedInterval
            )
        } else {
            ExternalDisplayManager.shared.hideExternalDisplay()
        }
    }
    /// Refreshes the external presentation after
    /// configuration changes.
    private func refreshExternalDisplayIfNeeded() {
        guard showOnExternalDisplay else { return }

        ExternalDisplayManager.shared.refreshIfNeeded(
            stats: stats,
            overlayRef: $overlayRef,
            selectedModel: $selectedModel,
            throttleEnabled: throttleEnabled,
            limitedInterval: limitedInterval
        )
    }
    /// Applies the selected inference scheduling mode
       /// to the YOLO analysis controller.
    private func applyCurrentAnalysisMode() {
        if throttleEnabled {
            YOLOStreamController.shared.setAnalysisMode(.limited(interval: limitedInterval))
        } else {
            YOLOStreamController.shared.setAnalysisMode(.unlimited)
        }

        displayedModeLabel = analysisModeLabel
        stats.yoloFPS = 0
        overlayRef?.setDetections([])
    }
    /// Switches the active YOLO model and refreshes
      /// the external presentation when required.
    private func switchModel(to id: YOLOModelID) {
        selectedModel = id
        displayedModelName = id.rawValue

        overlayRef?.setDetections([])
        stats.yoloFPS = 0

        YOLOStreamController.shared.switchModel(id)

        refreshExternalDisplayIfNeeded()

        print("Switched model to:", id.rawValue)
    }
    /// Updates the values presented by the user interface.
    private func refreshDisplayedStats() {
        displayedStreamFPS = stats.streamFPS
        displayedYOLOFPS = stats.yoloFPS
        displayedModelName = selectedModel.rawValue
        displayedModeLabel = analysisModeLabel
    }
}
