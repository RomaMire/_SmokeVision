//
//  Untitled.swift
//  SmokeVision
//
//  Created by Mirek Roman on 28/12/2025.
//
//
//  PixelBufferConverter.swift
//
//
//  Konwersja CVPixelBuffer -> 32BGRA (reqred by CoreML)
//
//
//  PixelBufferConverter.swift
//  SmokeVision
//
//  Resize + convertion 32BGRA - CoreML ( YOLO 640x640)
//

import Foundation                          // Imports basic Foundation types and utilities
import CoreVideo                           // Imports CoreVideo for working with CVPixelBuffer
import CoreImage                           // Imports CoreImage for CIImage and CIContext rendering

enum PixelBufferConverter {
    // Namespace-style enum used to group static pixel-buffer conversion utilities

    private static let ciContext = CIContext(options: nil)
    // Shared Core Image context used to render CIImage into a CVPixelBuffer (reused for performance)

    /// Resize + BGRA
    // Documentation comment: this function resizes and outputs a BGRA pixel buffer

    static func resizeToBGRA(_ src: CVPixelBuffer, width: Int, height: Int) -> CVPixelBuffer? {
        // Resizes the source pixel buffer to the given dimensions and returns a BGRA CVPixelBuffer (or nil on failure)

        var dst: CVPixelBuffer?
        // Destination pixel buffer pointer that will be created and filled

        let attrs: [String: Any] = [
            // Pixel buffer attributes required for compatibility with CoreGraphics / CoreImage rendering

            kCVPixelBufferCGImageCompatibilityKey as String: true,
            // Ensures the pixel buffer can be used to create a CGImage

            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            // Ensures the pixel buffer can be used with a CGBitmapContext

            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
            // Required on iOS to allow IOSurface-backed pixel buffers (often needed for performance/compatibility)
        ]

        let status = CVPixelBufferCreate(
            // Creates a new CVPixelBuffer with the specified format and dimensions

            kCFAllocatorDefault,
            // Uses the default Core Foundation allocator

            width,
            // Destination pixel buffer width in pixels

            height,
            // Destination pixel buffer height in pixels

            kCVPixelFormatType_32BGRA,
            // Forces destination pixel format to 32-bit BGRA (common for CoreML / Vision pipelines)

            attrs as CFDictionary,
            // Passes attributes as a Core Foundation dictionary

            &dst
            // Output parameter that will receive the created pixel buffer
        )

        guard status == kCVReturnSuccess, let dst else { return nil }
        // Ensures pixel buffer creation succeeded and the destination buffer exists, otherwise returns nil

        let srcW = CGFloat(CVPixelBufferGetWidth(src))
        // Reads the source pixel buffer width and converts it to CGFloat for math operations

        let srcH = CGFloat(CVPixelBufferGetHeight(src))
        // Reads the source pixel buffer height and converts it to CGFloat for math operations

        let scaleX = CGFloat(width) / srcW
        // Computes horizontal scale factor needed to reach the target width

        let scaleY = CGFloat(height) / srcH
        // Computes vertical scale factor needed to reach the target height

      

        let ciImage = CIImage(cvPixelBuffer: src).transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        // Wraps the source pixel buffer in a CIImage and applies an affine transform to scale it to the target size

        CVPixelBufferLockBaseAddress(dst, [])
        // Locks the destination buffer memory so it can be safely written to during rendering

        ciContext.render(ciImage, to: dst)
        // Renders the scaled CIImage into the destination CVPixelBuffer using the shared CIContext

        CVPixelBufferUnlockBaseAddress(dst, [])
        // Unlocks the destination buffer after rendering is complete

        return dst
        // Returns the resized BGRA destination pixel buffer
    }
}
