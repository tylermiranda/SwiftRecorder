//
//  RecordingManager.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import CoreMedia
import CoreGraphics
import SwiftData

/// Manager for coordinating screen capture and video writing services
@MainActor
final class RecordingManager {

    // MARK: - Types

    enum RecordingState {
        case idle
        case starting
        case recording
        case paused
        case stopping
        case error(RecordingError)
    }

    enum RecordingError: Error, LocalizedError {
        case notReady
        case alreadyRecording
        case notRecording
        case notPaused
        case invalidConfiguration
        case captureServiceError(Error)
        case writerServiceError(Error)
        case fileCreationFailed(URL, Error)
        case sessionPersistenceFailed(Error)

        var errorDescription: String? {
            switch self {
            case .notReady:
                return "Recording manager is not ready"
            case .alreadyRecording:
                return "A recording is already in progress"
            case .notRecording:
                return "No recording is in progress"
            case .notPaused:
                return "Recording is not paused"
            case .invalidConfiguration:
                return "Invalid recording configuration"
            case .captureServiceError(let error):
                return "Screen capture error: \(error.localizedDescription)"
            case .writerServiceError(let error):
                return "Video writer error: \(error.localizedDescription)"
            case .fileCreationFailed(let url, let error):
                return "Failed to create file at \(url.path): \(error.localizedDescription)"
            case .sessionPersistenceFailed(let error):
                return "Failed to save recording session: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Properties

    private(set) var state: RecordingState = .idle

    /// Screen capture service for capturing screen content
    private let captureService: ScreenCaptureService

    /// Video writer service for encoding and writing video files
    private let writerService: VideoWriterService

    /// Current recording session data
    private var currentSession: SessionData?

    /// Model context for persisting recording sessions
    private var modelContext: ModelContext?

    /// Data for the current recording session
    private struct SessionData {
        let config: RecordingConfig
        let videoSettings: VideoSettings
        let fileURL: URL
        var startTime: Date
        var frameCount: Int
    }

    // MARK: - Callbacks

    /// Called when video sample buffers are received from screen capture
    var onSampleBuffer: ((CMSampleBuffer) -> Void)?

    /// Called when the recording state changes
    var onStateChanged: ((RecordingState) -> Void)?

    /// Called when an error occurs
    var onError: ((Error) -> Void)?

    /// Called when a recording session completes successfully
    var onSessionCompleted: ((RecordingSession) -> Void)?

    // MARK: - Initialization

    /// Create a new recording manager
    /// - Parameters:
    ///   - captureService: The screen capture service to use
    ///   - writerService: The video writer service to use
    init(captureService: ScreenCaptureService, writerService: VideoWriterService) {
        self.captureService = captureService
        self.writerService = writerService

        setupServiceCallbacks()
    }

    /// Convenience initializer that creates default services
    convenience init() {
        let captureService = ScreenCaptureService()
        let writerService = VideoWriterService()
        self.init(captureService: captureService, writerService: writerService)
    }

    // MARK: - Public Methods

    /// Start a new recording session with the specified configuration
    /// - Parameters:
    ///   - config: The recording configuration for capture settings
    ///   - videoSettings: The video encoding settings
    ///   - outputURL: The URL where the output file should be saved. If nil, a default location is used
    /// - Throws: RecordingError if recording cannot be started
    func startRecording(config: RecordingConfig, videoSettings: VideoSettings, outputURL: URL? = nil) async throws {
        // Check if we can start a new recording
        switch state {
        case .starting, .recording, .paused, .stopping:
            throw RecordingError.alreadyRecording
        case .idle, .error:
            // Allow starting from idle or error state
            break
        }

        // Validate configuration
        do {
            try config.validate()
        } catch {
            throw RecordingError.invalidConfiguration
        }

        // Validate video settings
        do {
            try videoSettings.validate()
        } catch {
            throw RecordingError.invalidConfiguration
        }

        updateState(.starting)

        // Generate output URL if not provided
        let fileURL: URL
        if let providedURL = outputURL {
            fileURL = providedURL
        } else {
            fileURL = generateOutputURL()
        }

        // Create output directory if needed
        let directory = fileURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: directory.path) {
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            } catch {
                throw RecordingError.fileCreationFailed(fileURL, error)
            }
        }

        do {
            // Start video writer service
            try await writerService.startWriting(
                to: fileURL,
                settings: videoSettings,
                frameRate: config.frameRate
            )

            // Start screen capture service
            try await captureService.startCapture(with: config)

            // Create session data
            currentSession = SessionData(
                config: config,
                videoSettings: videoSettings,
                fileURL: fileURL,
                startTime: Date(),
                frameCount: 0
            )

            updateState(.recording)
        } catch {
            // Clean up on failure
            currentSession = nil

            let recordingError: RecordingError
            if let writerError = error as? VideoWriterService.WriterError {
                recordingError = .writerServiceError(writerError)
            } else if let captureError = error as? ScreenCaptureService.CaptureError {
                recordingError = .captureServiceError(captureError)
            } else {
                recordingError = .captureServiceError(error)
            }

            updateState(.error(recordingError))
            throw recordingError
        }
    }

    /// Set the model context for persisting recording sessions
    /// - Parameter context: The SwiftData model context
    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    /// Get the current recording session info
    /// - Returns: Tuple containing file URL, start time, and frame count, or nil if not recording
    var currentSessionInfo: (fileURL: URL, startTime: Date, frameCount: Int)? {
        guard let session = currentSession else {
            return nil
        }
        return (session.fileURL, session.startTime, session.frameCount)
    }

    /// Get the current recording state
    /// - Returns: The current state
    var currentState: RecordingState {
        return state
    }

    /// Stop the current recording session and finalize the output file
    /// - Throws: RecordingError if stopping fails
    func stopRecording() async throws {
        // Check if we're recording or paused
        let isRecording: Bool
        switch state {
        case .recording, .paused:
            isRecording = true
        default:
            isRecording = false
        }

        guard isRecording else {
            throw RecordingError.notRecording
        }

        // Guard current session exists
        guard let session = currentSession else {
            throw RecordingError.notRecording
        }

        updateState(.stopping)

        do {
            // Stop screen capture first (no more frames incoming)
            await captureService.stopCapture()

            // Stop video writer and finalize file
            try await writerService.stopWriting()

            // Calculate final statistics
            let endTime = Date()
            let duration = endTime.timeIntervalSince(session.startTime)

            // Get file size
            let fileSize: Int64
            if FileManager.default.fileExists(atPath: session.fileURL.path) {
                if let attributes = try? FileManager.default.attributesOfItem(atPath: session.fileURL.path),
                   let fileSizeValue = attributes[.size] as? Int64 {
                    fileSize = fileSizeValue
                } else {
                    fileSize = 0
                }
            } else {
                fileSize = 0
            }

            // Get dimensions from video settings or capture config
            let width: Int
            let height: Int
            if let region = session.config.region {
                width = Int(region.width)
                height = Int(region.height)
            } else {
                // Get display bounds
                width = session.videoSettings.width
                height = session.videoSettings.height
            }

            // Create recording session model
            let recordingSession = RecordingSession(
                startTime: session.startTime,
                endTime: endTime,
                duration: duration,
                filePath: session.fileURL.path,
                frameRate: session.config.frameRate,
                width: width,
                height: height,
                fileSize: fileSize
            )

            // Persist to SwiftData if context is available
            if let context = modelContext {
                do {
                    context.insert(recordingSession)
                    try context.save()
                } catch {
                    throw RecordingError.sessionPersistenceFailed(error)
                }
            }

            // Notify observers
            onSessionCompleted?(recordingSession)

            // Clear current session
            currentSession = nil

            updateState(.idle)
        } catch {
            // Clean up on failure
            let recordingError: RecordingError
            if let writerError = error as? VideoWriterService.WriterError {
                recordingError = .writerServiceError(writerError)
            } else if let captureError = error as? ScreenCaptureService.CaptureError {
                recordingError = .captureServiceError(captureError)
            } else if let existingRecordingError = error as? RecordingError {
                recordingError = existingRecordingError
            } else {
                recordingError = .writerServiceError(error)
            }

            // Still clear session on error
            currentSession = nil

            updateState(.error(recordingError))
            throw recordingError
        }
    }

    /// Pause the current recording session
    /// - Throws: RecordingError if pausing fails
    func pauseRecording() throws {
        guard case .recording = state else {
            throw RecordingError.notRecording
        }

        updateState(.paused)
    }

    /// Resume a paused recording session
    /// - Throws: RecordingError if resuming fails
    func resumeRecording() throws {
        guard case .paused = state else {
            throw RecordingError.notPaused
        }

        updateState(.recording)
    }

    // MARK: - Private Methods

    /// Generate a default output URL for the recording file
    /// - Returns: A URL in the user's Movies directory with a timestamped filename
    private func generateOutputURL() -> URL {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = dateFormatter.string(from: Date())

        let filename = "Screen_Recording_\(timestamp).mp4"

        // Use user's Movies directory
        if let moviesURL = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first {
            let recordingsURL = moviesURL.appendingPathComponent("SwiftRecorder", isDirectory: true)
            return recordingsURL.appendingPathComponent(filename)
        }

        // Fallback to Documents directory
        if let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let recordingsURL = documentsURL.appendingPathComponent("SwiftRecorder", isDirectory: true)
            return recordingsURL.appendingPathComponent(filename)
        }

        // Last resort: temporary directory
        let tempURL = FileManager.default.temporaryDirectory
        return tempURL.appendingPathComponent(filename)
    }

    /// Setup callbacks for the capture and writer services
    private func setupServiceCallbacks() {
        // Handle sample buffers from capture service
        captureService.onSampleBuffer = { [weak self] sampleBuffer in
            self?.handleSampleBuffer(sampleBuffer)
        }

        // Handle capture service state changes
        captureService.onStateChanged = { [weak self] captureState in
            self?.handleCaptureStateChanged(captureState)
        }

        // Handle capture service errors
        captureService.onError = { [weak self] error in
            self?.handleCaptureServiceError(error)
        }

        // Handle writer service state changes
        writerService.onStateChanged = { [weak self] writerState in
            self?.handleWriterStateChanged(writerState)
        }

        // Handle writer service errors
        writerService.onError = { [weak self] error in
            self?.handleWriterServiceError(error)
        }
    }

    /// Handle incoming sample buffers from screen capture
    private func handleSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        // Notify observers
        onSampleBuffer?(sampleBuffer)

        // Forward to writer service if recording (not paused)
        if case .recording = state {
            do {
                try writerService.writeSampleBuffer(sampleBuffer)

                // Update frame count
                currentSession?.frameCount += 1
            } catch {
                let recordingError = RecordingError.writerServiceError(error)
                handleError(recordingError)
            }
        }
        // When paused, we still receive frames from capture but don't write them
    }

    /// Handle state changes from the capture service
    private func handleCaptureStateChanged(_ captureState: ScreenCaptureService.CaptureState) {
        switch captureState {
        case .idle:
            break // Capture stopped normally
        case .starting:
            break // Capture is starting
        case .recording:
            break // Capture is active
        case .stopping:
            break // Capture is stopping
        case .error(let error):
            let recordingError = RecordingError.captureServiceError(error)
            handleError(recordingError)
        }
    }

    /// Handle errors from the capture service
    private func handleCaptureServiceError(_ error: Error) {
        let recordingError = RecordingError.captureServiceError(error)
        handleError(recordingError)
    }

    /// Handle state changes from the writer service
    private func handleWriterStateChanged(_ writerState: VideoWriterService.WriterState) {
        switch writerState {
        case .idle:
            break // Writer stopped normally
        case .starting:
            break // Writer is starting
        case .writing:
            break // Writer is active
        case .finalizing:
            break // Writer is finalizing
        case .error(let error):
            let recordingError = RecordingError.writerServiceError(error)
            handleError(recordingError)
        }
    }

    /// Handle errors from the writer service
    private func handleWriterServiceError(_ error: Error) {
        let recordingError = RecordingError.writerServiceError(error)
        handleError(recordingError)
    }

    /// Handle errors and update state
    private func handleError(_ error: RecordingError) {
        updateState(.error(error))
        onError?(error)
    }

    /// Update state and notify observers
    private func updateState(_ newState: RecordingState) {
        state = newState
        onStateChanged?(newState)
    }
}
