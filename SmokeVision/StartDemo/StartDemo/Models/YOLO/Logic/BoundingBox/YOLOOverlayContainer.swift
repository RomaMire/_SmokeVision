//
//  YOLOOverlayContainer.swift
//  SmokeVision
//
//  Created by Mirek Roman on 28/12/2025.
//
//
//  YOLOOverlayContainer.swift
//  SmokeVision
//
import SwiftUI                     // Imports SwiftUI framework for declarative UI integration
import UIKit                       // Imports UIKit to work with UIView-based components

struct YOLOOverlayContainer: UIViewRepresentable {
    // Defines a SwiftUI wrapper that allows a UIKit UIView
    // to be embedded inside a SwiftUI view hierarchy

    let onReady: (YOLOOverlayView) -> Void
    // Closure called when the YOLOOverlayView instance is created
    // Used to expose the view instance to external controllers

    func makeUIView(context: Context) -> YOLOOverlayView {
        // Required UIViewRepresentable method
        // Responsible for creating the UIKit view

        let v = YOLOOverlayView()
        // Instantiates the custom overlay view
        // This view is typically used for drawing YOLO bounding boxes

        DispatchQueue.main.async {
            // Ensures execution on the main UI thread
            // UIKit operations must always run on the main thread

            onReady(v)
            // Notifies the parent that the view is ready
            // Allows storing a reference or performing configuration
        }

        return v
        // Returns the created UIView to SwiftUI
    }

    func updateUIView(_ uiView: YOLOOverlayView, context: Context) { }
    // Called whenever SwiftUI updates the view state
    // Intentionally left empty because the overlay does not depend on SwiftUI state
}
