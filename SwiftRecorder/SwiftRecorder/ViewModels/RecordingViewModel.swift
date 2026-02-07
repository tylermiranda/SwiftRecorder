//
//  RecordingViewModel.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import SwiftUI
import SwiftData

/// ViewModel for managing screen recording state and operations
@Observable
@MainActor
final class RecordingViewModel {

    // MARK: - Types

    enum ViewModelState {
        case idle
        case starting
        case recording
        case paused
        case stopping
        case error(String)
    }

    // MARK: - Properties

    /// Current recording state
    private(set) var state: ViewModelState = .idle

    /// Whether a recording is currently active
    var isRecording: Bool {
        if case .recording = state {
            return true
        }
        return false
    }

    /// Whether recording is currently paused
    var isPaused: Bool {
        if case .paused = state {
            return true
        }
        return false
    }

    /// The current recording configuration
    private(set) var config: RecordingConfig = .fullscreen

    /// The current video settings
    private(set) var videoSettings: VideoSettings = .hd1080

    /// Recording manager for coordinating capture and writing services
    private let recordingManager: RecordingManager

    /// Model context for persisting recording sessions
    private var modelContext: ModelContext?

    // MARK: - Initialization

    /// Create a new recording view model
    /// - Parameter recordingManager: The recording manager to use
    init(recordingManager: RecordingManager) {
        self.recordingManager = recordingManager
        setupManagerCallbacks()
    }

    /// Create a new recording view model with a default recording manager
    convenience init() {
        let captureService = ScreenCaptureService()
        let writerService = VideoWriterService()
        let manager = RecordingManager(captureService: captureService, writerService: writerService)
        self.init(recordingManager: manager)
    }

    /// Set the model context for persisting recording sessions
    /// - Parameter context: The SwiftData model context
    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
        recordingManager.setModelContext(context)
    }

    // MARK: - Public Methods

    /// Start a new recording session
    /// - Parameters:
    ///   - config: The recording configuration (uses default if nil)
    ///   - videoSettings: The video encoding settings (uses default if nil)
    func startRecording(config: RecordingConfig? = nil, videoSettings: VideoSettings? = nil) async {
        // Update config if provided
        if let newConfig = config {
            self.config = newConfig
        }

        // Update video settings if provided
        if let newSettings = videoSettings {
            self.videoSettings = newSettings
        }

        updateState(.starting)

        do {
            try await recordingManager.startRecording(
                config: self.config,
                videoSettings: self.videoSettings
            )
        } catch {
            let errorMessage = error.localizedDescription
            updateState(.error(errorMessage))
        }
    }

    /// Stop the current recording session
    func stopRecording() async {
        guard isRecording || isPaused else {
            return
        }

        updateState(.stopping)

        do {
            try await recordingManager.stopRecording()
        } catch {
            let errorMessage = error.localizedDescription
            updateState(.error(errorMessage))
        }
    }

    /// Pause the current recording session
    func pauseRecording() {
        guard isRecording else {
            return
        }

        do {
            try recordingManager.pauseRecording()
        } catch {
            let errorMessage = error.localizedDescription
            updateState(.error(errorMessage))
        }
    }

    /// Resume a paused recording session
    func resumeRecording() {
        guard isPaused else {
            return
        }

        do {
            try recordingManager.resumeRecording()
        } catch {
            let errorMessage = error.localizedDescription
            updateState(.error(errorMessage))
        }
    }

    /// Reset the view model to idle state
    func reset() {
        updateState(.idle)
    }

    /// Update the recording configuration
    /// - Parameter config: The new recording configuration
    func updateConfig(_ config: RecordingConfig) {
        self.config = config
    }

    // MARK: - Private Methods

    /// Setup callbacks for the recording manager
    private func setupManagerCallbacks() {
        // Handle state changes from recording manager
        recordingManager.onStateChanged = { [weak self] managerState in
            Task { @MainActor in
                self?.handleManagerStateChanged(managerState)
            }
        }

        // Handle errors from recording manager
        recordingManager.onError = { [weak self] error in
            Task { @MainActor in
                self?.handleManagerError(error)
            }
        }
    }

    /// Handle state changes from the recording manager
    private func handleManagerStateChanged(_ managerState: RecordingManager.RecordingState) {
        switch managerState {
        case .idle:
            state = .idle
        case .starting:
            state = .starting
        case .recording:
            state = .recording
        case .paused:
            state = .paused
        case .stopping:
            state = .stopping
        case .error(let error):
            state = .error(error.localizedDescription)
        }
    }

    /// Handle errors from the recording manager
    private func handleManagerError(_ error: Error) {
        updateState(.error(error.localizedDescription))
    }

    /// Update state and notify observers
    private func updateState(_ newState: ViewModelState) {
        state = newState
    }
}
