//
//  YOLOEngine.swift
//  SmokeVision
//
//  Created by Mirek Roman on 26/04/2026.
//

import Foundation
import CoreML
import CoreVideo
import UIKit

/// Core inference engine responsible for managing YOLO CoreML models,
/// model switching, detection thresholds and output post-processing.
final class YOLOEngine {

    /// Shared engine instance used by the real-time analysis pipeline.
    static let shared = YOLOEngine()
    private init() {}

    // MARK: - Debug
    private let debugLogs = true

    // MARK: - Labels

    /// Class order must match the class order used during model training.
    /// 0 = person, 1 = gas_cylinder
    private let classNames: [String] = ["person", "gas_cylinder"]

    // MARK: - Active model selection

    /// Currently selected YOLO model variant.
    private(set) var activeModelID: YOLOModelID = .nano

    // MARK: - Typed model cache (lazy)

    /// Shared CoreML configuration used for all model variants.
    /// The default compute unit selection allows CoreML to choose
    /// the most suitable available accelerator.
    private let config: MLModelConfiguration = {
        let c = MLModelConfiguration()
        // Dla real-time na iPhonie:
        // c.computeUnits = .all
        return c
    }()

    /// Lazy initialization prevents loading all models into memory
    /// before they are actually needed.
    private lazy var modelNano: nano = { try! nano(configuration: config) }()
    private lazy var modelSmall: small = { try! small(configuration: config) }()
    private lazy var modelMedium: medium = { try! medium(configuration: config) }()
    private lazy var modelLarge: large = { try! large(configuration: config) }()
    private lazy var modelXlarge: xlarge = { try! xlarge(configuration: config) }()

    // MARK: - Thresholds

    /// IoU threshold used by the model output stage.
    private var iou: Double = 0.75

    /// Per-class confidence thresholds allow different sensitivity
    /// settings for each detected object category.
    /// 0 = person, 1 = gas_cylinder
    private var confThrByClass: [Double] = [0.40, 0.65]

    // MARK: - Public API

    /// Loads all model variants in advance to reduce latency
    /// during runtime model switching.
    func prewarmAllModels() {
        _ = modelNano
        _ = modelSmall
        _ = modelMedium
        _ = modelLarge
        _ = modelXlarge

        if debugLogs {
            print("YOLOEngine prewarmAllModels() done")
        }
    }

    /// Selects the active model variant and applies
    /// its default detection thresholds.
    func setActiveModel(_ id: YOLOModelID) {
        activeModelID = id
        applyDefaultThresholds(for: id)

        if debugLogs {
            print("YOLOEngine active model set to:", id.rawValue,
                  "iou=\(iou) confByClass=\(confThrByClass)")
        }
    }

    /// Updates the IoU threshold used during prediction.
    func setThresholds(iou: Double) {
        self.iou = iou
        if debugLogs { print(" YOLOEngine IoU set: \(iou)") }
    }

    /// Sets independent confidence thresholds for both supported classes.
    func setConfidenceThresholds(person: Double, gasCylinder: Double) {
        confThrByClass = [person, gasCylinder]
        if debugLogs { print("🛠️ YOLOEngine conf thresholds set: person=\(person) gas=\(gasCylinder)") }
    }

    /// Updates the confidence threshold for a selected class.
    /// The threshold array is extended if a new class index is provided.
    func setConfidenceThreshold(for classId: Int, value: Double) {
        guard classId >= 0 else { return }
        if classId >= confThrByClass.count {
            confThrByClass += Array(repeating: confThrByClass.last ?? 0.5, count: classId - confThrByClass.count + 1)
        }
        confThrByClass[classId] = value
        if debugLogs { print(" YOLOEngine conf threshold set: classId=\(classId) value=\(value)") }
    }

    /// Runs prediction using the currently selected YOLO model variant.
    func predict(pixelBuffer: CVPixelBuffer) throws -> [YOLODetection] {

        if debugLogs {
            print("YOLOEngine.predict() using model:", activeModelID.rawValue)
        }

        switch activeModelID {

        case .nano:
            let out = try modelNano.prediction(
                image: pixelBuffer,
                iouThreshold: iou,
                confidenceThreshold: min(confThrByClass[0], confThrByClass[1])
            )
            return parse(outConfidence: out.confidence, outCoordinates: out.coordinates)

        case .small:
            let out = try modelSmall.prediction(
                image: pixelBuffer,
                iouThreshold: iou,
                confidenceThreshold: min(confThrByClass[0], confThrByClass[1])
            )
            return parse(outConfidence: out.confidence, outCoordinates: out.coordinates)

        case .medium:
            let out = try modelMedium.prediction(
                image: pixelBuffer,
                iouThreshold: iou,
                confidenceThreshold: min(confThrByClass[0], confThrByClass[1])
            )
            return parse(outConfidence: out.confidence, outCoordinates: out.coordinates)

        case .large:
            let out = try modelLarge.prediction(
                image: pixelBuffer,
                iouThreshold: iou,
                confidenceThreshold: min(confThrByClass[0], confThrByClass[1])
            )
            return parse(outConfidence: out.confidence, outCoordinates: out.coordinates)

        case .xlarge:
            let out = try modelXlarge.prediction(
                image: pixelBuffer,
                iouThreshold: iou,
                confidenceThreshold: min(confThrByClass[0], confThrByClass[1])
            )
            return parse(outConfidence: out.confidence, outCoordinates: out.coordinates)

        default:
            return []
        }
    }

    // MARK: - Defaults per model

    /// Applies empirically selected threshold values for each model variant.
    /// Separate thresholds compensate for differences in confidence distribution
    /// between individual YOLO model sizes.
    private func applyDefaultThresholds(for id: YOLOModelID) {
        switch id {
        case .nano:
            iou = 0.75
            confThrByClass = [0.42, 0.32]//0.47 //-5 for all

        case .small:
            iou = 0.75
            confThrByClass = [0.57, 0.47]//0.62

        case .medium:
            iou = 0.75
            confThrByClass = [0.52, 0.42]//0.57

        case .large:
            iou = 0.75
            confThrByClass = [0.62, 0.52]//0.67

        case .xlarge:
            iou = 0.75
            confThrByClass = [0.69, 0.59]//0.59

        default:
            iou = 0.75
            confThrByClass = [0.40, 0.25]
        }
    }

    // MARK: - Output parsing (Boxes × Class confidence)

    /// Converts raw CoreML model outputs into application-level detections.
    /// The method selects the most probable class for each candidate box,
    /// applies per-class confidence filtering and returns the strongest results.
    private func parse(outConfidence conf: MLMultiArray,
                       outCoordinates coords: MLMultiArray) -> [YOLODetection] {

        // Expected output layout:
        // confidence:  (N, C)
        // coordinates: (N, 4)
        let n = conf.shape[0].intValue
        if n == 0 { return [] }

        let c = (conf.shape.count > 1) ? conf.shape[1].intValue : 1

        var results: [YOLODetection] = []
        results.reserveCapacity(n)

        for i in 0..<n {

            // Select the class with the highest confidence score.
            var bestScore: Float = -Float.greatestFiniteMagnitude
            var bestClass: Int = 0

            if c == 1 {
                bestScore = conf[[i, 0] as [NSNumber]].floatValue
                bestClass = 0
            } else {
                for cls in 0..<c {
                    let s = conf[[i, cls] as [NSNumber]].floatValue
                    if s > bestScore {
                        bestScore = s
                        bestClass = cls
                    }
                }
            }

            // Apply class-specific filtering after argmax selection.
            let thr: Double = {
                if bestClass >= 0, bestClass < confThrByClass.count { return confThrByClass[bestClass] }
                return confThrByClass.first ?? 0.5
            }()

            guard Double(bestScore) >= thr else { continue }

            let x = coords[[i, 0] as [NSNumber]].floatValue
            let y = coords[[i, 1] as [NSNumber]].floatValue
            let w = coords[[i, 2] as [NSNumber]].floatValue
            let h = coords[[i, 3] as [NSNumber]].floatValue

            // Convert center-based YOLO coordinates into CGRect format.
            let rect = CGRect(
                x: CGFloat(x - w / 2),
                y: CGFloat(y - h / 2),
                width: CGFloat(w),
                height: CGFloat(h)
            )

            let label = (bestClass >= 0 && bestClass < classNames.count)
                ? classNames[bestClass]
                : "class_\(bestClass)"

            results.append(YOLODetection(label: label, confidence: bestScore, rect: rect))
        }

        // Keep the highest-confidence detections first.
        results.sort { $0.confidence > $1.confidence }

        // Limit the number of displayed detections to reduce overlay clutter.
        if results.count > 10 { results = Array(results.prefix(10)) }

        if debugLogs {
            let top = results.first?.confidence ?? 0
            print("parse(per-class) -> dets=\(results.count) topConf=\(String(format: "%.2f", top)) thr=\(confThrByClass)")
            if let first = results.first { print("top label=\(first.label)") }
        }

        return results
    }
}
