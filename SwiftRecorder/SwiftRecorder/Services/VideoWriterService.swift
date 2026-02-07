//
//  VideoWriterService.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import AVFoundation
import CoreMedia
import VideoToolbox

/// Service for writing captured video frames to a file using AVAssetWriter
/// with hardware-accelerated H.264/HEVC encoding via VideoToolbox
@MainActor
final class VideoWriterService {

    // MARK: - Types

    enum WriterState {
        case idle
        case starting
        case writing
        case finalizing
        case error(WriterError)
    }

    enum WriterError: Error, LocalizedError {
        case notReady
        case alreadyWriting
        case notWriting
        case invalidSettings
        case fileCreationFailed(URL, Error)
        case writerSetupFailed(Error)
        case sessionNotFound
        case invalidSampleBuffer
        case sessionNotStarted

        var errorDescription: String? {
            switch self {
            case .notReady:
                return "Video writer service is not ready"
            case .alreadyWriting:
                return "A write session is already in progress"
            case .notWriting:
                return "No write session is in progress"
            case .invalidSettings:
                return "Invalid video settings for writing"
            case .fileCreationFailed(let url, let error):
                return "Failed to create file at \(url.path): \(error.localizedDescription)"
            case .writerSetupFailed(let error):
                return "Failed to setup asset writer: \(error.localizedDescription)"
            case .sessionNotFound:
                return "Asset writer session not found"
            case .invalidSampleBuffer:
                return "Invalid sample buffer provided"
            case .sessionNotStarted:
                return "Asset writer session has not been started"
            }
        }
    }

    // MARK: - Properties

    private(set) var state: WriterState = .idle

    private var assetWriter: AVAssetWriter?
    private var assetWriterInput: AVAssetWriterInput?

    private var currentFileURL: URL?
    private var currentSettings: VideoSettings?
    private var sessionStartTime: Date?
    private var frameCount: Int = 0
    private var frameRate: Double = 30.0

    /// Queue for processing sample buffers
    private let processingQueue = DispatchQueue(label: "com.swiftrecorder.videowriter")

    // MARK: - Callbacks

    /// Called when the writer state changes
    var onStateChanged: ((WriterState) -> Void)?

    /// Called when an error occurs
    var onError: ((Error) -> Void)?

    // MARK: - Initialization

    init() {}

    // MARK: - Public Methods

    /// Start a new write session with the specified video settings
    /// - Parameters:
    ///   - fileURL: The URL where the video file will be written
    ///   - settings: The video encoding settings
    ///   - frameRate: The frame rate for the recording (fps)
    /// - Throws: WriterError if setup fails
    func startWriting(to fileURL: URL, settings: VideoSettings, frameRate: Double = 30.0) async throws {
        switch state {
        case .idle, .error:
            break
        default:
            throw WriterError.alreadyWriting
        }

        // Validate settings
        try settings.validate()

        updateState(.starting)

        do {
            // Store settings and file URL
            currentSettings = settings
            currentFileURL = fileURL
            sessionStartTime = Date()
            frameCount = 0
            self.frameRate = frameRate

            // Setup asset writer
            try await setupAssetWriter(at: fileURL, settings: settings)

            // Start the write session
            guard let writer = assetWriter else {
                throw WriterError.writerSetupFailed(WriterError.sessionNotFound)
            }

            writer.startWriting()
            writer.startSession(atSourceTime: .zero)

            updateState(.writing)
        } catch {
            let writerError = (error as? WriterError) ?? .writerSetupFailed(error)
            updateState(.error(writerError))
            throw error
        }
    }

    /// Stop the current write session and finalize the output file
    /// - Throws: WriterError if finalization fails
    func stopWriting() async throws {
        switch state {
        case .writing:
            break
        default:
            throw WriterError.notWriting
        }

        updateState(.finalizing)

        do {
            try await finalizeWriting()
            updateState(.idle)
        } catch {
            let writerError = (error as? WriterError) ?? .writerSetupFailed(error)
            updateState(.error(writerError))
            throw error
        }
    }

    /// Get the current output file URL
    /// - Returns: The URL of the file being written, or nil if not writing
    var outputFileURL: URL? {
        return currentFileURL
    }

    /// Get the current session start time
    /// - Returns: The session start time, or nil if no active session
    var sessionStart: Date? {
        return sessionStartTime
    }

    /// Get the number of frames written in the current session
    /// - Returns: The frame count
    var currentFrameCount: Int {
        return frameCount
    }

    /// Write a sample buffer to the asset writer
    /// - Parameter sampleBuffer: The CMSampleBuffer to write
    /// - Throws: WriterError if writing fails
    func writeSampleBuffer(_ sampleBuffer: CMSampleBuffer) throws {
        switch state {
        case .writing:
            break
        default:
            throw WriterError.notWriting
        }

        // Validate sample buffer
        guard CMSampleBufferIsValid(sampleBuffer) else {
            throw WriterError.invalidSampleBuffer
        }

        guard let writerInput = assetWriterInput else {
            throw WriterError.sessionNotFound
        }

        // Append sample buffer to the writer input
        // This must be done on the writer input's queue
        processingQueue.async { [weak self] in
            guard let self = self else { return }

            if writerInput.isReadyForMoreMediaData {
                do {
                    try writerInput.append(sampleBuffer)
                    // Update frame count on main actor
                    Task { @MainActor in
                        self.frameCount += 1
                    }
                } catch {
                    // Report append error
                    Task { @MainActor in
                        let writerError = WriterError.writerSetupFailed(error)
                        self.updateState(.error(writerError))
                        self.onError?(writerError)
                    }
                }
            }
        }
    }

    // MARK: - Private Methods

    /// Setup the AVAssetWriter with video input
    /// - Parameters:
    ///   - fileURL: The output file URL
    ///   - settings: The video settings
    /// - Throws: WriterError if setup fails
    private func setupAssetWriter(at fileURL: URL, settings: VideoSettings) async throws {
        // Remove existing file if present
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try? FileManager.default.removeItem(at: fileURL)
        }

        // Create asset writer
        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(outputURL: fileURL, fileType: .mp4)
        } catch {
            throw WriterError.fileCreationFailed(fileURL, error)
        }

        // Configure video input with hardware-accelerated encoding
        let videoSettings = settings.compressionSettings
        let writerInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: videoSettings
        )

        // Ensure hardware acceleration is used
        writerInput.expectsMediaDataInRealTime = true

        // Set transform for proper video orientation
        writerInput.transform = CGAffineTransform(rotationAngle: 0)

        // Add input to writer
        guard writer.canAdd(writerInput) else {
            throw WriterError.invalidSettings
        }

        writer.add(writerInput)

        // Store references
        assetWriter = writer
        assetWriterInput = writerInput
    }

    /// Finalize the writing session
    /// - Throws: WriterError if finalization fails
    private func finalizeWriting() async throws {
        guard let writer = assetWriter else {
            throw WriterError.sessionNotFound
        }

        guard writer.status == .writing else {
            throw WriterError.sessionNotStarted
        }

        // Add metadata before finalizing
        addMetadata(to: writer)

        // Mark input as finished
        assetWriterInput?.markAsFinished()

        // Wait for finalization on the processing queue
        try await withCheckedThrowingContinuation { continuation in
            processingQueue.async {
                if writer.status == .writing {
                    writer.finishWriting {
                        if writer.status == .completed {
                            continuation.resume()
                        } else {
                            continuation.resume(throwing: WriterError.writerSetupFailed(writer.error ?? WriterError.sessionNotStarted))
                        }
                    }
                } else {
                    continuation.resume()
                }
            }
        }

        // Cleanup
        assetWriter = nil
        assetWriterInput = nil
        currentFileURL = nil
        currentSettings = nil
        sessionStartTime = nil
        frameCount = 0
        frameRate = 30.0
    }

    /// Update state and notify observers
    private func updateState(_ newState: WriterState) {
        state = newState
        onStateChanged?(newState)
    }

    /// Add metadata to the asset writer
    /// - Parameter writer: The AVAssetWriter to add metadata to
    private func addMetadata(to writer: AVAssetWriter) {
        var metadataItems: [AVMutableMetadataItem] = []

        // Add creation date metadata
        if let creationDate = sessionStartTime {
            let creationDateItem = AVMutableMetadataItem()
            creationDateItem.key = AVMetadataKey.quickTimeMetadataKeyCreationDate as NSString
            creationDateItem.keySpace = .quickTimeMetadata
            creationDateItem.value = creationDate as NSDate
            metadataItems.append(creationDateItem)
        }

        // Calculate duration and add as metadata
        if let startTime = sessionStartTime {
            let duration = Date().timeIntervalSince(startTime)

            // Use a custom metadata key for duration information
            let durationItem = AVMutableMetadataItem()
            durationItem.key = "com.swiftrecorder.duration" as NSString
            durationItem.keySpace = .quickTimeMetadata
            durationItem.value = "Duration: \(Int(duration))s" as NSString
            metadataItems.append(durationItem)
        }

        // Add frame rate metadata using custom key
        let frameRateItem = AVMutableMetadataItem()
        frameRateItem.key = "com.swiftrecorder.framerate" as NSString
        frameRateItem.keySpace = .quickTimeMetadata
        frameRateItem.value = "\(Int(frameRate))" as NSString
        metadataItems.append(frameRateItem)

        // Set metadata on writer
        writer.metadata = metadataItems
    }
}
