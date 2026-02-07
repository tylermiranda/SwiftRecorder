//
//  RecordingConfig.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import CoreGraphics

struct RecordingConfig {
    /// The capture region. If nil, captures the entire screen
    var region: CGRect?

    /// Frame rate for recording (frames per second)
    var frameRate: Double

    /// Whether to show the mouse cursor in the recording
    var showsCursor: Bool

    /// Display ID to capture (0 for main display)
    var displayID: CGDirectDisplayID

    init(region: CGRect? = nil, frameRate: Double = 30.0, showsCursor: Bool = true, displayID: CGDirectDisplayID = 0) {
        self.region = region
        self.frameRate = frameRate
        self.showsCursor = showsCursor
        self.displayID = displayID
    }

    /// Default configuration for fullscreen recording
    static var fullscreen: RecordingConfig {
        RecordingConfig()
    }

    /// Validate the configuration settings
    func validate() throws {
        guard frameRate > 0 && frameRate <= 240 else {
            throw RecordingConfigError.invalidFrameRate
        }
    }
}

enum RecordingConfigError: Error, LocalizedError {
    case invalidFrameRate

    var errorDescription: String? {
        switch self {
        case .invalidFrameRate:
            return "Frame rate must be between 1 and 240 fps"
        }
    }
}
