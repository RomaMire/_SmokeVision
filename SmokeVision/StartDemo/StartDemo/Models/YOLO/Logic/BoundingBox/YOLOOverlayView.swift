//
//  YOLOOverlayView.swift
//  SmokeVision
//
//  Created by Mirek Roman on 28/12/2025.
//
import UIKit

final class YOLOOverlayView: UIView {

    private var detections: [YOLODetection] = []

    override init(frame: CGRect) {
        super.init(frame: frame)

        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setDetections(_ dets: [YOLODetection]) {
        self.detections = dets
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }

        ctx.clear(rect)

        // Detect if rendering on external display
        let isExternalDisplay = window?.screen != UIScreen.main

        for detection in detections {

            var x = detection.rect.origin.x
            var y = detection.rect.origin.y
            var w = detection.rect.size.width
            var h = detection.rect.size.height

            // Apply coordinate transform ONLY for external display
            // This matches rotationEffect(.degrees(-90))
            if isExternalDisplay {
                if isExternalDisplay {
                    let rotatedX = y
                    let rotatedY = 1.0 - x - w
                    let rotatedW = h
                    let rotatedH = w

                    // FIX: mirror correction
                    let fixedX = 1.0 - rotatedX - rotatedW

                    x = fixedX
                    y = rotatedY
                    w = rotatedW
                    h = rotatedH
                }
            }

            let drawRect = CGRect(
                x: x * bounds.width,
                y: y * bounds.height,
                width: w * bounds.width,
                height: h * bounds.height
            )

            // Draw bounding box
            ctx.setLineWidth(4.0)
            ctx.setStrokeColor(UIColor.systemGreen.cgColor)
            ctx.stroke(drawRect)

            // Draw label
            let text = "\(detection.label) \(String(format: "%.2f", detection.confidence))"

            let font = UIFont.systemFont(ofSize: 16, weight: .bold)

            let textAttributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.black
            ]

            let textSize = text.size(withAttributes: textAttributes)

            let labelRect = CGRect(
                x: drawRect.minX,
                y: max(0, drawRect.minY - textSize.height - 4),
                width: textSize.width + 8,
                height: textSize.height + 4
            )

            ctx.setFillColor(UIColor.systemGreen.cgColor)
            ctx.fill(labelRect)

            text.draw(
                in: CGRect(
                    x: labelRect.minX + 4,
                    y: labelRect.minY + 2,
                    width: textSize.width,
                    height: textSize.height
                ),
                withAttributes: textAttributes
            )
        }
    }
}
