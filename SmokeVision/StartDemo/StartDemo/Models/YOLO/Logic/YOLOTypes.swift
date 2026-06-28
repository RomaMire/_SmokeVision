//
//  YOLOTypes.swift
//  SmokeVision
//
//  Created by Mirek Roman on 25/12/2025.
//

import UIKit                               // Imports UIKit for CGRect used in bounding box definitions

struct YOLODetection {
    // Data structure representing a single YOLO detection result

    let label: String
    // Class label of the detected object (e.g. "person")

    let confidence: Float
    // Confidence score of the detection (range typically 0.0 – 1.0)

    let rect: CGRect
    // Bounding box of the detection (usually normalized 0..1, later scaled to view size)
}


