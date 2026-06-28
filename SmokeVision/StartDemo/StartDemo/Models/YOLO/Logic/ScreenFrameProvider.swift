//
//  ScreenFrameProvider.swift
//  SmokeVision
//
//  PoC: (ReplayKit) -> latest CVPixelBuffer
//

import Foundation                               // Imports basic Foundation utilities and types
import ReplayKit                                // Imports ReplayKit for screen recording / screen capture APIs
import CoreMedia                                // Imports CoreMedia for CMSampleBuffer and related media timing/types
import CoreVideo                                // Imports CoreVideo for CVPixelBuffer types and functions

final class ScreenFrameProvider {
    // Final class responsible for capturing screen frames and exposing the latest CVPixelBuffer

    static let shared = ScreenFrameProvider()
    // Singleton instance for global access to the screen frame provider

    private init() {}
    // Private initializer to enforce singleton usage

    private let q = DispatchQueue(label: "screen.frame.provider.queue")
    // Serial queue used to synchronize access to state and avoid data races

    private var latest: CVPixelBuffer?
    // Stores the most recent captured video frame as a pixel buffer

    private var isRunning = false
    // Flag indicating whether screen capture is currently running

    func start() {
        // Starts ReplayKit screen capture and begins storing the latest video frame

        q.async {
            // Executes start logic asynchronously on the internal serial queue

            guard !self.isRunning else { return }
            // Prevents starting capture multiple times if already running

            self.isRunning = true
            // Marks capture as running

            self.latest = nil
            // Clears any previously stored frame

            let recorder = RPScreenRecorder.shared()
            // Retrieves the shared ReplayKit screen recorder instance

            recorder.isMicrophoneEnabled = false
            // Disables microphone capture (video-only capture)

            recorder.startCapture(handler: { [weak self] sampleBuffer, sampleType, error in
                // Starts capturing screen content and receives frames via the handler callback

                guard let self else { return }
                // Safely unwraps self; exits if the object has been deallocated

                if let error {
                    // Checks if ReplayKit produced an error for this callback

                    print("ReplayKit capture error:", error)
                    // Logs the capture error for debugging

                    return
                    // Exits early on error
                }

                guard sampleType == .video else { return }
                // Processes only video sample buffers and ignores audio/other sample types

                guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
                // Extracts CVPixelBuffer from the CMSampleBuffer; exits if extraction fails

                // to remembero only last frame
                // We store only the latest frame (overwrite previous) to keep memory/latency low

                self.q.async {
                    // Writes latest frame on the same serial queue to keep access synchronized

                    self.latest = pb
                    // Updates the stored pixel buffer reference to the newest frame
                }

            }, completionHandler: { error in
                // Completion handler called once startCapture either succeeds or fails

                if let error {
                    // Checks if starting capture failed

                    print("ReplayKit startCapture failed:", error)
                    // Logs the start failure reason
                } else {
                    // Executes when capture successfully starts

                    print("ReplayKit capture started")
                    // Logs success for debugging/telemetry
                }
            })
            // Initiates ReplayKit capture with both the per-sample handler and completion handler
        }
    }

    func stop() {
        // Stops ReplayKit screen capture and clears stored state

        q.async {
            // Executes stop logic asynchronously on the internal serial queue

            guard self.isRunning else { return }
            // Prevents stopping if capture is not running

            self.isRunning = false
            // Marks capture as no longer running

            self.latest = nil
            // Clears the stored pixel buffer so consumers don't read stale frames

            RPScreenRecorder.shared().stopCapture { error in
                // Requests ReplayKit to stop capturing and receives a completion callback

                if let error {
                    // Checks if stopping capture failed

                    print(" ReplayKit stopCapture error:", error)
                    // Logs the stop failure reason (note: leading space in the string is preserved)
                } else {
                    // Executes when capture successfully stops

                    print(" ReplayKit capture stopped")
                    // Logs success (note: leading space in the string is preserved)
                }
            }
        }
    }

    func getLatestPixelBuffer() -> CVPixelBuffer? {
        // Synchronously returns the latest stored pixel buffer (thread-safe via serial queue)

        q.sync { latest }
        // Reads the latest frame on the serial queue to avoid concurrent access issues
    }
}
