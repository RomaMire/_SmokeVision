//
//  StreamStats.swift
//  SmokeVision
//
//  Created by Mirek Roman on 15/12/2025.
//

import Foundation                              // Imports Foundation types such as Date
import Combine                                 // Imports Combine for ObservableObject and @Published

@MainActor                                     // Ensures all property updates happen on the main thread
final class StreamStats: ObservableObject {
    // Observable object used to expose stream and inference statistics to SwiftUI views

    @Published var streamFPS: Double = 0
    // Frames per second of the incoming video stream (e.g. decoder / network stream)

    @Published var yoloFPS: Double = 0
    // Frames per second achieved by the YOLO inference pipeline

    @Published var lastFrameTime: Date? = nil
    // Timestamp of the most recently received frame (nil if no frame yet)
}
