//
//  StreamDelegate.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import ScreenCaptureKit
import CoreMedia

/// Delegate for handling SCStream events and sample buffers from ScreenCaptureKit
@MainActor
final class StreamDelegate: NSObject, SCStreamDelegate {

    // MARK: - Callbacks

    /// Called when a new video sample buffer is received
    var onSampleBuffer: ((CMSampleBuffer) -> Void)?

    /// Called when the stream stops with an error
    var onError: ((Error) -> Void)?

    /// Called when the stream configuration is updated
    var onConfigurationChanged: (() -> Void)?

    // MARK: - SCStreamDelegate

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            onError?(error)
        }
    }

    nonisolated func stream(_ stream: SCStream, didUpdateOutput: SCStreamOutputType) {
        Task { @MainActor in
            onConfigurationChanged?()
        }
    }
}

/// Handler for processing sample buffers from SCStream
final class StreamOutputHandler: NSObject, SCStreamOutput {

    // MARK: - Callbacks

    /// Called when a new video sample buffer is available
    var onSampleBuffer: ((CMSampleBuffer) -> Void)?

    // MARK: - SCStreamOutput

    nonisolated func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen else { return }

        Task { @MainActor in
            onSampleBuffer?(sampleBuffer)
        }
    }
}

// MARK: - Stream Errors

enum StreamError: Error, LocalizedError {
    case streamStopped(Error)
    case invalidSampleBuffer
    case configurationFailed

    var errorDescription: String? {
        switch self {
        case .streamStopped(let error):
            return "Stream stopped: \(error.localizedDescription)"
        case .invalidSampleBuffer:
            return "Invalid sample buffer received"
        case .configurationFailed:
            return "Failed to configure stream"
        }
    }
}
