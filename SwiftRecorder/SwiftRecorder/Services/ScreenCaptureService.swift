//
//  ScreenCaptureService.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import ScreenCaptureKit
import CoreMedia
import CoreGraphics

/// Service for managing screen capture using ScreenCaptureKit
@MainActor
final class ScreenCaptureService: NSObject {

    // MARK: - Types

    enum CaptureState {
        case idle
        case starting
        case recording
        case stopping
        case error(CaptureError)
    }

    enum CaptureError: Error, LocalizedError {
        case notReady
        case alreadyRecording
        case notRecording
        case permissionDenied
        case invalidConfiguration
        case streamSetupFailed(Error)

        var errorDescription: String? {
            switch self {
            case .notReady:
                return "Screen capture service is not ready"
            case .alreadyRecording:
                return "A recording is already in progress"
            case .notRecording:
                return "No recording is in progress"
            case .permissionDenied:
                return "Screen recording permission was denied"
            case .invalidConfiguration:
                return "Invalid recording configuration"
            case .streamSetupFailed(let error):
                return "Failed to setup stream: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Properties

    private(set) var state: CaptureState = .idle

    private var stream: SCStream?
    private var streamDelegate: StreamDelegate?
    private var outputHandler: StreamOutputHandler?

    private var currentConfig: SCStreamConfiguration?

    // MARK: - Callbacks

    /// Called when video sample buffers are received during capture
    var onSampleBuffer: ((CMSampleBuffer) -> Void)?

    /// Called when the capture state changes
    var onStateChanged: ((CaptureState) -> Void)?

    /// Called when an error occurs
    var onError: ((Error) -> Void)?

    // MARK: - Initialization

    override init() {
        super.init()
    }

    // MARK: - Public Methods

    /// Start screen capture with the given configuration
    /// - Parameter config: Recording configuration including region, frame rate, and display
    func startCapture(with config: RecordingConfig) async throws {
        switch state {
        case .idle, .error:
            break
        default:
            throw CaptureError.alreadyRecording
        }

        // Validate configuration
        try config.validate()

        updateState(.starting)

        do {
            // Check for screen recording permission
            let canRecord = checkRecordingPermission()
            guard canRecord else {
                throw CaptureError.permissionDenied
            }

            // Setup stream configuration
            let streamConfig = try createStreamConfiguration(from: config)
            currentConfig = streamConfig

            // Create and configure stream
            try await setupStream(with: streamConfig, config: config)

            updateState(.recording)
        } catch {
            let captureError = (error as? CaptureError) ?? .streamSetupFailed(error)
            updateState(.error(captureError))
            throw error
        }
    }

    /// Stop the current screen capture
    func stopCapture() async {
        switch state {
        case .recording:
            break
        default:
            return
        }

        updateState(.stopping)
        await stopStream()
        updateState(.idle)
    }

    // MARK: - Private Methods

    /// Check if the app has screen recording permission
    private func checkRecordingPermission() -> Bool {
        return CGPreflightScreenCaptureAccess()
    }

    /// Create SCStreamConfiguration from RecordingConfig
    private func createStreamConfiguration(from config: RecordingConfig) throws -> SCStreamConfiguration {
        let streamConfig = SCStreamConfiguration()

        // Set capture region and dimensions
        if let region = config.region {
            streamConfig.sourceRect = region
            streamConfig.destinationRect = region
            streamConfig.width = Int(region.width)
            streamConfig.height = Int(region.height)
            streamConfig.scalesToFit = false
        } else {
            // Capture full display
            if let displayID = getDisplay(for: config.displayID) {
                let displayBounds = CGDisplayBounds(displayID)
                streamConfig.sourceRect = displayBounds
                streamConfig.destinationRect = displayBounds
                streamConfig.width = Int(displayBounds.width)
                streamConfig.height = Int(displayBounds.height)
                streamConfig.scalesToFit = false
            } else {
                throw CaptureError.invalidConfiguration
            }
        }

        // Set cursor visibility
        streamConfig.showsCursor = config.showsCursor

        // Set pixel format for video encoding
        streamConfig.pixelFormat = kCVPixelFormatType_32BGRA

        // Set frame rate using minimumFrameInterval
        let frameRate = config.frameRate
        streamConfig.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(frameRate))

        // Set queue depth for smooth capture (5 frames)
        streamConfig.queueDepth = 5

        return streamConfig
    }

    /// Get display for given display ID
    private func getDisplay(for displayID: CGDirectDisplayID) -> CGDirectDisplayID? {
        if displayID == 0 {
            // Return main display
            return CGMainDisplayID()
        }
        return displayID
    }

    /// Setup the SCStream with delegate and output handler
    private func setupStream(with streamConfig: SCStreamConfiguration, config: RecordingConfig) async throws {
        // Create delegate and output handler
        let delegate = StreamDelegate()
        let outputHandler = StreamOutputHandler()

        self.streamDelegate = delegate
        self.outputHandler = outputHandler

        // Setup callbacks
        delegate.onSampleBuffer = { [weak self] sampleBuffer in
            self?.handleSampleBuffer(sampleBuffer)
        }

        delegate.onError = { [weak self] error in
            self?.handleError(error)
        }

        // Note: onConfigurationChanged callback intentionally left empty
        // This can be used to handle stream configuration changes if needed

        outputHandler.onSampleBuffer = { [weak self] sampleBuffer in
            self?.handleSampleBuffer(sampleBuffer)
        }

        // Create content filter for display
        let contentFilter = try await createContentFilter(for: config.displayID)

        // Create stream with filter first, then configuration
        let stream = SCStream(
            filter: contentFilter,
            configuration: streamConfig,
            delegate: delegate
        )

        self.stream = stream

        // Add stream output for screen content
        try stream.addStreamOutput(
            outputHandler,
            type: .screen,
            sampleHandlerQueue: DispatchQueue(label: "com.swiftrecorder.samplehandler")
        )

        // Start stream
        try await stream.startCapture()
    }

    /// Create content filter for capturing displays
    private func createContentFilter(for displayID: CGDirectDisplayID) async throws -> SCContentFilter {
        // Get available displays
        let availableDisplays = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            .displays

        // Find the target display
        let targetDisplay: SCDisplay
        if displayID == 0 {
            // Use main display
            let mainDisplayID = CGMainDisplayID()
            targetDisplay = availableDisplays.first { $0.displayID == mainDisplayID } ?? availableDisplays.first!
        } else {
            targetDisplay = availableDisplays.first { $0.displayID == displayID } ?? availableDisplays.first!
        }

        // Create filter that captures the display excluding windows
        return SCContentFilter(display: targetDisplay, excludingWindows: [])
    }

    /// Stop the active stream
    private func stopStream() async {
        guard let stream = stream else {
            return
        }

        // Remove output handler
        if let outputHandler = outputHandler {
            try? stream.removeStreamOutput(outputHandler, type: .screen)
        }

        // Stop stream - ignore errors during cleanup
        try? await stream.stopCapture()

        // Cleanup
        self.stream = nil
        self.streamDelegate = nil
        self.outputHandler = nil
        self.currentConfig = nil
    }

    /// Handle incoming sample buffers
    private func handleSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        onSampleBuffer?(sampleBuffer)
    }

    /// Handle errors from the stream
    private func handleError(_ error: Error) {
        onError?(error)
        let captureError = (error as? CaptureError) ?? .streamSetupFailed(error)
        updateState(.error(captureError))
    }

    /// Update state and notify observers
    private func updateState(_ newState: CaptureState) {
        state = newState
        onStateChanged?(newState)
    }
}
