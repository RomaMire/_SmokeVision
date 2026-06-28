//
//  CameraPreview.swift
//  SmokeVision
//
//  Created by Mirek Roman on 12/12/2025.
//

// MARK: - Camera preview for SwiftUI                 // Section

import SwiftUI                                        // Imports SwiftUI for UIViewRepresentable and view integration
import AVFoundation                                   // Imports AVFoundation for camera capture APIs (AVCaptureSession, devices, preview layer)


struct CameraPreview: UIViewRepresentable {
    // SwiftUI wrapper that embeds a UIKit view displaying a live camera preview
    
    // Create a UIView and attach the camera preview layer to it
    // Factory method that creates the UIKit view and connects the camera preview layer
    func makeUIView(context: Context) -> PreviewView {
        // Required UIViewRepresentable method for creating the underlying UIKit view

        let view = PreviewView()  // our custom UIView subclass
        // Creates an instance of PreviewView, which hosts an AVCaptureVideoPreviewLayer

        context.coordinator.startSession(in: view) // start the camera session
        // Uses the coordinator to configure and start the AVCaptureSession tied to this preview view

        return view
        // Returns the created PreviewView to SwiftUI
    }
    // SwiftUI update hook; used when state changes require updating the UIKit view
    func updateUIView(_ uiView: PreviewView, context: Context) {
   
    }
    
    // Create the Coordinator object that manages the camera logic
    // Coordinator -> helper class that stores the AVCaptureSession
    // Creates the coordinator that owns and manages camera session lifecycle and configuration
    func makeCoordinator() -> Coordinator {
        // Required method to provide a coordinator for UIViewRepresentable

        Coordinator()
        // Instantiates and returns the Coordinator instance
    }
    
    // The Coordinator manages the camera session
    // Coordinator class encapsulating imperative AVFoundation camera setup logic
    class Coordinator {
        // Helper object used by SwiftUI representable to manage the AVCaptureSession
        private let session = AVCaptureSession() // camera session
        // Capture session that coordinates the flow of data from camera input to outputs/preview layer
        // Start the session and connect the preview layer to PreviewView
        // Connects the session to the preview layer and triggers configuration
        func startSession(in previewView: PreviewView) {
            // Binds the AVCaptureSession to the preview view's preview layer

            previewView.videoPreviewLayer.session = session
            // Assigns this session to the preview layer so frames appear in the UI

            configureSession() // configure the camera
            // Configures inputs/settings and starts running the capture session
        }
        // Camera configuration: choose the device and add input
        // Performs camera selection and adds camera input to the capture session
        private func configureSession() {
            // Internal helper that configures session preset and camera input

            session.beginConfiguration() // start configuration
            // Begins a configuration block to batch changes efficiently

            session.sessionPreset = .high // video quality
            // Sets capture quality/preset (resolution + performance tradeoff)
            
            // Use the back camera
            // Attempts to select the device's back wide-angle camera for video capture
            guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                       for: .video,
                                                       position: .back),
                  // video input from the camera
                  // Attempts to wrap the camera device as an AVCaptureDeviceInput and validates it can be added
                  let input = try? AVCaptureDeviceInput(device: camera),
                  session.canAddInput(input) else {
                // Fails if camera device is unavailable, input cannot be created, or session rejects the input

                print("Unable to add camera input")
                // Logs failure reason for debugging

                session.commitConfiguration()
                // Ends the configuration block (even on failure) to keep session consistent

                return
                // Exits because session cannot run without a valid input
            }
            
            // Add the input (camera image) to the session
            // Adds the camera device input to the capture session so frames flow into the session
            session.addInput(input)
            // Registers camera input with the capture session

            session.commitConfiguration() // finish configuration
            // Commits all configuration changes made since beginConfiguration()
            
            // Start the session on a background thread so UI remains responsive
            // Runs session start asynchronously to avoid blocking the main thread/UI
            DispatchQueue.global(qos: .userInitiated).async {
                // Schedules work on a background queue with user-initiated priority

                self.session.startRunning()
                // Starts the capture session; preview layer will begin displaying frames
            }
        }
    }
}

// MARK: - UIView that displays the camera image

final class PreviewView: UIView {
    // Custom UIView whose backing layer is an AVCaptureVideoPreviewLayer for camera display

    override class var layerClass: AnyClass {
        // Overrides the layer class so this view uses AVCaptureVideoPreviewLayer instead of CALayer

        AVCaptureVideoPreviewLayer.self
        // Specifies that the view’s layer should be an AVCaptureVideoPreviewLayer
    }
    
    var videoPreviewLayer: AVCaptureVideoPreviewLayer {
        // Convenience accessor to treat the underlying layer as AVCaptureVideoPreviewLayer

        return layer as! AVCaptureVideoPreviewLayer
        // Force-casts the layer to AVCaptureVideoPreviewLayer (safe because layerClass is overridden)
    }
    
    override init(frame: CGRect) {
        // Programmatic initializer for the view

        super.init(frame: frame)
        // Calls UIView initializer

        videoPreviewLayer.videoGravity = .resizeAspectFill
        // Sets scaling mode so the preview fills the view while maintaining aspect ratio (cropping as needed)
    }
    
    required init?(coder: NSCoder) {
        // Required initializer for storyboard/XIB usage

        super.init(coder: coder)
        // Calls UIView coder initializer

        videoPreviewLayer.videoGravity = .resizeAspectFill
        // Sets scaling mode for storyboard-created instances as well
    }
}
