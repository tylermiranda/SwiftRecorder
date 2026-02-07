//
//  VideoSettings.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import AVFoundation
import VideoToolbox

struct VideoSettings {
    /// The video codec type (H.264 or HEVC)
    var codec: VideoCodecType

    /// The average bitrate in bits per second
    var bitrate: Int

    /// Video width in pixels
    var width: Int

    /// Video height in pixels
    var height: Int

    /// The encoder profile level (optional, uses codec default if nil)
    var profileLevel: String?

    init(codec: VideoCodecType = .h264, bitrate: Int = 5_000_000, width: Int = 1920, height: Int = 1080, profileLevel: String? = nil) {
        self.codec = codec
        self.bitrate = bitrate
        self.width = width
        self.height = height
        self.profileLevel = profileLevel
    }

    /// Default settings for 1080p H.264 recording
    static var hd1080: VideoSettings {
        VideoSettings()
    }

    /// Default settings for 4K HEVC recording
    static var uhd4K: VideoSettings {
        VideoSettings(codec: .hevc, bitrate: 20_000_000, width: 3840, height: 2160)
    }

    /// Default settings for 720p H.264 recording
    static var hd720: VideoSettings {
        VideoSettings(codec: .h264, bitrate: 2_500_000, width: 1280, height: 720)
    }

    /// Validate the video settings
    func validate() throws {
        guard width > 0 && height > 0 else {
            throw VideoSettingsError.invalidResolution
        }

        guard width <= 7680 && height <= 4320 else {
            throw VideoSettingsError.resolutionTooHigh
        }

        guard bitrate >= 500_000 && bitrate <= 100_000_000 else {
            throw VideoSettingsError.invalidBitrate
        }
    }

    /// Convert to AVFoundation settings dictionary for AVAssetWriter
    var compressionSettings: [String: Any] {
        var compressionProperties: [String: Any] = [
            AVVideoAverageBitRateKey: bitrate
        ]

        // Only include profile level if explicitly set
        if let profileLevel = profileLevel {
            compressionProperties[AVVideoProfileLevelKey] = profileLevel
        } else {
            // Use default profile level based on codec
            compressionProperties[AVVideoProfileLevelKey] = codec.defaultProfileLevel
        }

        let settings: [String: Any] = [
            AVVideoCodecKey: codec.avCodecType,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: compressionProperties
        ]
        return settings
    }
}

/// Supported video codec types
enum VideoCodecType {
    case h264
    case hevc

    /// AVFoundation codec type string
    var avCodecType: AVVideoCodecType {
        switch self {
        case .h264:
            return .h264
        case .hevc:
            return .hevc
        }
    }

    /// Default profile level for the codec
    var defaultProfileLevel: String {
        switch self {
        case .h264:
            return AVVideoProfileLevelH264HighAutoLevel
        case .hevc:
            // HEVC uses different profile level constants
            return "HEVCMainAutoLevel"
        }
    }
}

enum VideoSettingsError: Error, LocalizedError {
    case invalidResolution
    case resolutionTooHigh
    case invalidBitrate

    var errorDescription: String? {
        switch self {
        case .invalidResolution:
            return "Resolution must be greater than 0"
        case .resolutionTooHigh:
            return "Resolution cannot exceed 7680x4320 (8K)"
        case .invalidBitrate:
            return "Bitrate must be between 500,000 and 100,000,000 bps"
        }
    }
}
