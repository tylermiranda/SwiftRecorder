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
import AppKit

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
        case noDisplaysFound
        case displayNotFound(CGDirectDisplayID)
        case shareableContentUnavailable
        case invalidRegion(CGRect)
        case regionOutOfBounds(CGRect, CGRect)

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
            case .noDisplaysFound:
                return "No displays were found for screen capture"
            case .displayNotFound(let displayID):
                return "Display with ID \(displayID) was not found"
            case .shareableContentUnavailable:
                return "Screen capture content is unavailable. Please check screen recording permissions."
            case .invalidRegion(let region):
                return "Invalid capture region: \(region). Region must have positive width and height."
            case .regionOutOfBounds(let region, let bounds):
                return "Capture region \(region) is outside display bounds \(bounds)."
            }
        }
    }

    /// Information about a discoverable display
    struct DisplayInfo {
        let displayID: CGDirectDisplayID
        let name: String
        let width: Int
        let height: Int
        let isMain: Bool

        var description: String {
            "\(name) (\(width)x\(height))\(isMain ? " - Main" : "")"
        }
    }

    /// Information about a discoverable window
    struct WindowInfo {
        let windowID: CGWindowID
        let applicationName: String
        let windowTitle: String?
        let frame: CGRect

        var description: String {
            if let title = windowTitle, !title.isEmpty {
                return "\(applicationName) - \(title)"
            }
            return applicationName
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

    /// Discover all available displays for screen capture
    /// - Returns: Array of DisplayInfo containing display metadata
    /// - Throws: CaptureError if no displays are found or shareable content is unavailable
    func discoverDisplays() async throws -> [DisplayInfo] {
        let shareableContent = try await getShareableContent()
        let displays = shareableContent.displays

        guard !displays.isEmpty else {
            throw CaptureError.noDisplaysFound
        }

        let mainDisplayID = CGMainDisplayID()

        return displays.map { display in
            DisplayInfo(
                displayID: display.displayID,
                name: displayName(for: display),
                width: display.width,
                height: display.height,
                isMain: display.displayID == mainDisplayID
            )
        }
    }

    /// Discover all available windows for screen capture
    /// - Returns: Array of WindowInfo containing window metadata
    /// - Throws: CaptureError if shareable content is unavailable
    func discoverWindows() async throws -> [WindowInfo] {
        let shareableContent = try await getShareableContent()
        let windows = shareableContent.windows

        var windowInfos: [WindowInfo] = []

        for window in windows {
            // Get the owning application if available
            if let owningApplication = window.owningApplication {
                let windowInfo = WindowInfo(
                    windowID: window.windowID,
                    applicationName: owningApplication.applicationName,
                    windowTitle: window.title,
                    frame: window.frame
                )
                windowInfos.append(windowInfo)
            } else {
                // Fallback for windows without an application
                let windowInfo = WindowInfo(
                    windowID: window.windowID,
                    applicationName: "Unknown",
                    windowTitle: window.title,
                    frame: window.frame
                )
                windowInfos.append(windowInfo)
            }
        }

        return windowInfos.sorted { $0.applicationName < $1.applicationName }
    }

    /// Get information about a specific display
    /// - Parameter displayID: The display ID to query (0 for main display)
    /// - Returns: DisplayInfo for the specified display
    /// - Throws: CaptureError if the display is not found
    func getDisplayInfo(displayID: CGDirectDisplayID = 0) async throws -> DisplayInfo {
        let targetDisplayID = displayID == 0 ? CGMainDisplayID() : displayID

        let displays = try await discoverDisplays()

        guard let displayInfo = displays.first(where: { $0.displayID == targetDisplayID }) else {
            throw CaptureError.displayNotFound(targetDisplayID)
        }

        return displayInfo
    }

    /// Validate a capture region for the specified display
    /// - Parameters:
    ///   - region: The region to validate
    ///   - displayID: The display ID to validate against (0 for main display)
    ///   - clampToBounds: If true, returns a clamped region; if false, throws error for out-of-bounds regions
    /// - Returns: A valid capture region
    /// - Throws: CaptureError if the region is invalid
    func validateCaptureRegion(_ region: CGRect, for displayID: CGDirectDisplayID = 0, clampToBounds: Bool = false) async throws -> CGRect {
        return try await getValidatedRegion(region, for: displayID, clampToBounds: clampToBounds)
    }

    /// Get display bounds for the specified display
    /// - Parameter displayID: The display ID (0 for main display)
    /// - Returns: The CGRect bounds of the display
    /// - Throws: CaptureError if the display is not found
    func getDisplayBounds(for displayID: CGDirectDisplayID = 0) async throws -> CGRect {
        let targetDisplayID = displayID == 0 ? CGMainDisplayID() : displayID

        return try await fetchDisplayBounds(for: targetDisplayID)
    }

    /// Create a region with normalized coordinates
    /// - Parameters:
    ///   - x: X coordinate (can be relative to screen width)
    ///   - y: Y coordinate (can be relative to screen height)
    ///   - width: Width (can be relative to screen width)
    ///   - height: Height (can be relative to screen height)
    ///   - displayID: The display ID (0 for main display)
    ///   - relative: If true, coordinates are treated as relative (0.0-1.0)
    /// - Returns: A CGRect with absolute coordinates
    /// - Throws: CaptureError if the display is not found or region is invalid
    func createRegion(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, for displayID: CGDirectDisplayID = 0, relative: Bool = false) async throws -> CGRect {
        let bounds = try await getDisplayBounds(for: displayID)

        if relative {
            // Convert relative coordinates (0.0-1.0) to absolute
            return CGRect(
                x: bounds.origin.x + x * bounds.width,
                y: bounds.origin.y + y * bounds.height,
                width: width * bounds.width,
                height: height * bounds.height
            )
        } else {
            // Use absolute coordinates directly
            return CGRect(x: x, y: y, width: width, height: height)
        }
    }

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
            // Validate the region
            guard region.width > 0 && region.height > 0 else {
                throw CaptureError.invalidRegion(region)
            }

            // Set source and destination rectangles for the region
            // sourceRect defines which portion of the screen to capture
            // destinationRect defines where that portion appears in the output buffer
            streamConfig.sourceRect = region
            streamConfig.destinationRect = CGRect(x: 0, y: 0, width: region.width, height: region.height)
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

    /// Get the bounds for a display (internal helper without default parameter)
    /// - Parameter displayID: The display ID
    /// - Returns: The CGRect bounds of the display
    /// - Throws: CaptureError if the display is not found
    private func fetchDisplayBounds(for displayID: CGDirectDisplayID) async throws -> CGRect {
        // Verify the display exists
        let displayInfo = try await getDisplayInfo(displayID: displayID)

        return CGDisplayBounds(displayID)
    }

    /// Validate that a region is valid (positive width and height)
    /// - Parameter region: The region to validate
    /// - Throws: CaptureError.invalidRegion if the region is invalid
    private func validateRegion(_ region: CGRect) throws {
        guard region.width > 0 && region.height > 0 else {
            throw CaptureError.invalidRegion(region)
        }
    }

    /// Validate that a region is within display bounds
    /// - Parameters:
    ///   - region: The region to validate
    ///   - bounds: The display bounds
    /// - Throws: CaptureError.regionOutOfBounds if the region extends beyond bounds
    private func validateRegionBounds(_ region: CGRect, within bounds: CGRect) throws {
        let normalizedRegion = CGRect(
            x: region.origin.x,
            y: region.origin.y,
            width: region.width,
            height: region.height
        )

        guard bounds.contains(normalizedRegion) else {
            throw CaptureError.regionOutOfBounds(region, bounds)
        }
    }

    /// Clamp a region to fit within display bounds
    /// - Parameters:
    ///   - region: The region to clamp
    ///   - bounds: The display bounds
    /// - Returns: A new CGRect that is clamped to fit within bounds
    private func clampRegion(_ region: CGRect, to bounds: CGRect) -> CGRect {
        var clamped = region

        // Clamp x position
        if clamped.minX < bounds.minX {
            clamped.origin.x = bounds.minX
        } else if clamped.maxX > bounds.maxX {
            clamped.origin.x = bounds.maxX - clamped.width
        }

        // Clamp y position
        if clamped.minY < bounds.minY {
            clamped.origin.y = bounds.minY
        } else if clamped.maxY > bounds.maxY {
            clamped.origin.y = bounds.maxY - clamped.height
        }

        // Clamp width if it exceeds bounds
        if clamped.width > bounds.width {
            clamped.size.width = bounds.width
        }

        // Clamp height if it exceeds bounds
        if clamped.height > bounds.height {
            clamped.size.height = bounds.height
        }

        return clamped
    }

    /// Get a normalized region for capture, ensuring it's valid and within bounds
    /// - Parameters:
    ///   - region: The desired capture region
    ///   - displayID: The display ID
    ///   - clampToBounds: If true, clamp region to bounds; if false, throw error for out-of-bounds regions
    /// - Returns: A validated and optionally clamped CGRect
    /// - Throws: CaptureError if the region is invalid or out of bounds
    private func getValidatedRegion(_ region: CGRect, for displayID: CGDirectDisplayID, clampToBounds: Bool = false) async throws -> CGRect {
        // Validate basic region properties
        try validateRegion(region)

        // Get display bounds
        let targetDisplayID = displayID == 0 ? CGMainDisplayID() : displayID
        let bounds = try await fetchDisplayBounds(for: targetDisplayID)

        // Check bounds
        if clampToBounds {
            return clampRegion(region, to: bounds)
        } else {
            try validateRegionBounds(region, within: bounds)
            return region
        }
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
        let shareableContent = try await getShareableContent()
        let availableDisplays = shareableContent.displays

        guard !availableDisplays.isEmpty else {
            throw CaptureError.noDisplaysFound
        }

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

    /// Get shareable content with error handling
    private func getShareableContent() async throws -> SCShareableContent {
        do {
            return try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        } catch {
            throw CaptureError.shareableContentUnavailable
        }
    }

    /// Get a human-readable name for a display
    private func displayName(for display: SCDisplay) -> String {
        // Get the display's width and height
        let width = display.width
        let height = display.height

        // Get the display's screen size (e.g., 27" for 2560x1440)
        let diagonal = sqrt(Double(width * width + height * height))
        let sizeInInches = Int(diagonal / 163.6) // Approximate DPI conversion

        // Try to get the NSScreen for this display to check for Retina
        let screens = NSScreen.screens
        let isRetina = screens.contains { screen in
            guard let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return false
            }
            return screenNumber.uint32Value == display.displayID && screen.backingScaleFactor > 1.5
        }

        if isRetina {
            return "Retina Display \(width)x\(height)"
        } else if sizeInInches > 0 {
            return "Display \(width)x\(height) (\(sizeInInches)\")"
        } else {
            return "Display \(width)x\(height)"
        }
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
