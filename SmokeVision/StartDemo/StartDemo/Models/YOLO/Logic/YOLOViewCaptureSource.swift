//
//  YOLOViewCaptureSource.swift
//  SmokeVision
//
//  Created by Mirek Roman on 21/04/2026.
//

import UIKit
import CoreVideo
import CoreImage

/// Captures the current visual content of a selected UIView and converts it
/// into a CVPixelBuffer compatible with the YOLO inference pipeline.
final class YOLOViewCaptureSource {

    /// Shared Core Image context kept for possible image processing operations
    /// without recreating the context for every captured frame.
    private let ciContext = CIContext()

    /// Captures the active window, crops the region corresponding to the given view,
    /// resizes it to the model input size and converts it into a BGRA pixel buffer.
    func capturePixelBufferFromWindowCroppingToView(
        _ view: UIView,
        targetSize: CGSize
    ) -> CVPixelBuffer? {

        guard let window = view.window else {
            print("capture: view.window == nil")
            return nil
        }

        let rectInWindow = view.convert(view.bounds, to: window)

        let windowImage = renderWindow(window)

        guard let cg = windowImage.cgImage else {
            print("capture: windowImage.cgImage == nil")
            return nil
        }

        let scale = windowImage.scale

        // Convert UIKit point-based coordinates into pixel-based coordinates
        // required by CGImage cropping.
        var cropRect = CGRect(
            x: rectInWindow.origin.x * scale,
            y: rectInWindow.origin.y * scale,
            width: rectInWindow.size.width * scale,
            height: rectInWindow.size.height * scale
        ).integral

        let imageBounds = CGRect(
            x: 0,
            y: 0,
            width: cg.width,
            height: cg.height
        )

        // Restrict the crop area to the actual rendered window image
        // to avoid invalid crop requests.
        cropRect = cropRect.intersection(imageBounds)

        guard !cropRect.isNull,
              cropRect.width > 1,
              cropRect.height > 1 else {
            print("capture: invalid cropRect=\(cropRect), imageBounds=\(imageBounds)")
            return nil
        }

        guard let croppedCG = cg.cropping(to: cropRect) else {
            print("capture: cg.cropping(to:) failed rect=\(cropRect)")
            return nil
        }

        let cropped = UIImage(
            cgImage: croppedCG,
            scale: scale,
            orientation: .up
        )

        let resized = resizeUIImage(cropped, to: targetSize)

        guard let resizedCG = resized.cgImage else {
            print("capture: resized.cgImage == nil")
            return nil
        }

        return makePixelBufferBGRA(from: resizedCG, size: targetSize)
    }

    /// Renders the complete UIWindow content into a UIImage.
    /// This is required because the stream is displayed by an external renderer,
    /// not by a standard image source.
    private func renderWindow(_ window: UIWindow) -> UIImage {
        let format = UIGraphicsImageRendererFormat()

        // For external displays, the scale must match the screen
        // that owns the window, not necessarily UIScreen.main.
        format.scale = window.screen.scale
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(
            size: window.bounds.size,
            format: format
        )

        return renderer.image { _ in
            window.drawHierarchy(
                in: window.bounds,
                afterScreenUpdates: true
            )
        }
    }

    /// Resizes the cropped view image to the fixed input resolution
    /// expected by the YOLO model.
    private func resizeUIImage(_ image: UIImage, to size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()

        // The output scale is set to 1.0 so that the resulting pixel dimensions
        // match the requested model input size exactly.
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(
            size: size,
            format: format
        )

        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Converts a CGImage into a BGRA CVPixelBuffer.
    /// The BGRA format is commonly used by CoreML and Vision pipelines
    /// and avoids unnecessary color format conversions.
    private func makePixelBufferBGRA(
        from cgImage: CGImage,
        size: CGSize
    ) -> CVPixelBuffer? {

        let width = Int(size.width)
        let height = Int(size.height)

        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]

        var pb: CVPixelBuffer?

        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pb
        )

        guard status == kCVReturnSuccess, let pixelBuffer = pb else {
            print("CVPixelBufferCreate failed status=\(status)")
            return nil
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            print("CVPixelBufferGetBaseAddress failed")
            return nil
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        let bitmapInfo =
            CGImageAlphaInfo.premultipliedFirst.rawValue |
            CGBitmapInfo.byteOrder32Little.rawValue

        guard let ctx = CGContext(
            data: base,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            print("CGContext create failed")
            return nil
        }

        // Draw the resized image directly into the pixel buffer memory
        // to provide YOLOEngine with a ready-to-use input frame.
        ctx.draw(
            cgImage,
            in: CGRect(x: 0, y: 0, width: width, height: height)
        )

        return pixelBuffer
    }
}
