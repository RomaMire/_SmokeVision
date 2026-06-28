//
//  VLCStreamController.swift
//  SmokeVision
//
//  Created by Mirek Roman on 12/12/2025.
//

import Foundation
import UIKit
import MobileVLCKit

/// Central controller responsible for managing the VLC playback lifecycle.
/// The controller encapsulates stream initialization, rendering attachment
/// and runtime statistics collection.
final class VLCStreamController: NSObject {

    /// Shared instance ensuring that only one VLC player
    /// is used throughout the application.
    static let shared = VLCStreamController()

    /// MobileVLCKit player responsible for decoding
    /// and rendering the incoming video stream.
    private let mediaPlayer = VLCMediaPlayer()

    /// Prevents repeated media configuration.
    private var isConfigured = false

    /// Tracks the current playback state.
    private var isPlaying = false

    /// Periodically collects playback statistics
    /// reported by the VLC engine.
    private var statsTimer: Timer?

    private var lastDisplayedFrames: Int = 0
    private weak var stats: StreamStats?

    /// Stores the currently attached rendering surface.
    private weak var attachedView: UIView?

    /// UDP endpoint providing the incoming thermal video stream.
    private let streamURL = URL(string: "udp://@:1234")!

    /// Prints the VLC runtime version only once
    /// during the application lifecycle.
    private var didPrintVersion = false

    private override init() {
        super.init()
    }

    // MARK: - Attach

    func attach(to view: UIView) {

        let isSameView = attachedView === view

        print("VLC attach(to:) called")
        print("VLC new view:", ObjectIdentifier(view))

        guard !isSameView else {
            print("VLC attach skipped: same view")
            return
        }

        // Restart playback before attaching a new rendering surface
        // to avoid stale rendering references inside MobileVLCKit.
        mediaPlayer.stop()
        isPlaying = false

        attachedView = view
        mediaPlayer.drawable = view

        configureIfNeeded()

        // Delay playback slightly to ensure the rendering
        // surface has been fully initialized.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.mediaPlayer.play()
            self.isPlaying = true
            print("VLC PLAY (forced after attach)")
        }
    }

    /// Configures the media source only once,
    /// regardless of rendering view changes.
    private func configureIfNeeded() {
        guard !isConfigured else { return }

        mediaPlayer.media = VLCMedia(url: streamURL)
        isConfigured = true
    }

    // MARK: - Public API

    func startStream(stats: StreamStats) {
        self.stats = stats
        lastDisplayedFrames = 0

        print("VLC startStream()")

        if !didPrintVersion {
            didPrintVersion = true

            // Print the runtime VLC version once
            // for diagnostic purposes.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                print("libVLC version:", VLCMediaPlayer.version())
            }
        }

        // Explicit playback request guarantees stream
        // initialization independently of the internal state.
        mediaPlayer.play()
        isPlaying = true

        startStatsTimer()
    }

    func stopStream() {
        stopStatsTimer()

        mediaPlayer.stop()
        isPlaying = false

        DispatchQueue.main.async {
            self.stats?.streamFPS = 0
        }
    }

    /// Releases the current rendering surface while
    /// keeping the controller instance available.
    func detachCurrentView() {
        mediaPlayer.stop()
        mediaPlayer.drawable = nil
        attachedView = nil
        isPlaying = false
    }

    // MARK: - FPS

    /// Periodically estimates the displayed frame rate
    /// using playback statistics provided by MobileVLCKit.
    private func startStatsTimer() {
        statsTimer?.invalidate()

        statsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self, let media = self.mediaPlayer.media else { return }

            let displayed = Int(media.statistics.displayedPictures)
            let fps = Double(displayed - self.lastDisplayedFrames)

            self.lastDisplayedFrames = displayed

            DispatchQueue.main.async {
                self.stats?.streamFPS = max(0, fps)
            }
        }
    }

    /// Stops runtime statistics collection
    /// and resets the FPS counter.
    private func stopStatsTimer() {
        statsTimer?.invalidate()
        statsTimer = nil
        lastDisplayedFrames = 0
    }
}
