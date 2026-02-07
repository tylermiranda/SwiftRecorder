//
//  ThumbnailGenerator.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import AppKit
import ImageIO

/// Service responsible for generating thumbnails from screenshots using ImageIO
@MainActor
final class ThumbnailGenerator {
    static let shared = ThumbnailGenerator()

    private let thumbnailWidth: CGFloat = 300
    private let thumbnailDirectory: URL

    private init() {
        // Set up thumbnail directory in app support
        let appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDirectory = appSupportURL.appendingPathComponent("SwiftRecorder", isDirectory: true)
        self.thumbnailDirectory = appDirectory.appendingPathComponent("Thumbnails", isDirectory: true)

        // Create directory if it doesn't exist
        try? FileManager.default.createDirectory(at: thumbnailDirectory, withIntermediateDirectories: true)
    }

    /// Generates a thumbnail from the given image path
    /// - Parameters:
    ///   - imagePath: The path to the source image
    ///   - completion: Completion handler called with the thumbnail path or error
    func generateThumbnail(from imagePath: String) async throws -> String {
        return try await withCheckedThrowingContinuation { continuation in
            let sourceURL = URL(fileURLWithPath: imagePath)

            // Verify source file exists
            guard FileManager.default.fileExists(atPath: sourceURL.path) else {
                continuation.resume(throwing: ThumbnailError.sourceNotFound)
                return
            }

            // Generate unique filename for thumbnail
            let filename = sourceURL.deletingPathExtension().lastPathComponent
            let thumbnailFilename = "\(filename)_thumb.jpg"
            let thumbnailURL = thumbnailDirectory.appendingPathComponent(thumbnailFilename)

            // Check if thumbnail already exists and is up to date
            if FileManager.default.fileExists(atPath: thumbnailURL.path) {
                // Compare modification dates to determine if regeneration is needed
                do {
                    let sourceAttributes = try FileManager.default.attributesOfItem(atPath: sourceURL.path)
                    let thumbnailAttributes = try FileManager.default.attributesOfItem(atPath: thumbnailURL.path)

                    if let sourceModDate = sourceAttributes[.modificationDate] as? Date,
                       let thumbnailModDate = thumbnailAttributes[.modificationDate] as? Date {
                        // If thumbnail is newer than or equal to source, use cached version
                        if thumbnailModDate >= sourceModDate {
                            continuation.resume(returning: thumbnailURL.path)
                            return
                        }
                        // Otherwise, source is newer - continue to regenerate
                    } else {
                        // If we can't get modification dates, use existing thumbnail
                        continuation.resume(returning: thumbnailURL.path)
                        return
                    }
                } catch {
                    // If we can't read attributes, use existing thumbnail
                    continuation.resume(returning: thumbnailURL.path)
                    return
                }
            }

            // Load and process the image on a background thread
            Task.detached(priority: .userInitiated) {
                do {
                    guard let imageSource = CGImageSourceCreateWithURL(sourceURL as CFURL, nil) else {
                        continuation.resume(throwing: ThumbnailError.failedToLoadImage)
                        return
                    }

                    guard let image = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
                        continuation.resume(throwing: ThumbnailError.failedToLoadImage)
                        return
                    }

                    // Calculate thumbnail size maintaining aspect ratio
                    let originalWidth = CGFloat(image.width)
                    let originalHeight = CGFloat(image.height)
                    let aspectRatio = originalHeight / originalWidth
                    let thumbnailHeight = self.thumbnailWidth * aspectRatio

                    // Create thumbnail with desired size
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceShouldCacheImmediately: true,
                        kCGImageSourceThumbnailMaxPixelSize: max(self.thumbnailWidth, thumbnailHeight)
                    ]

                    guard let thumbnailImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
                        continuation.resume(throwing: ThumbnailError.failedToCreateThumbnail)
                        return
                    }

                    // Save thumbnail as JPEG with 0.8 quality
                    let bitmapRep = NSBitmapImageRep(cgImage: thumbnailImage)
                    guard let jpegData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else {
                        continuation.resume(throwing: ThumbnailError.failedToSaveThumbnail)
                        return
                    }

                    try jpegData.write(to: thumbnailURL)
                    continuation.resume(returning: thumbnailURL.path)

                } catch {
                    continuation.resume(throwing: ThumbnailError.failedToSaveThumbnail)
                }
            }
        }
    }

    /// Deletes the thumbnail for the given image path
    /// - Parameter imagePath: The original image path
    func deleteThumbnail(for imagePath: String) {
        let sourceURL = URL(fileURLWithPath: imagePath)
        let filename = sourceURL.deletingPathExtension().lastPathComponent
        let thumbnailFilename = "\(filename)_thumb.jpg"
        let thumbnailURL = thumbnailDirectory.appendingPathComponent(thumbnailFilename)

        try? FileManager.default.removeItem(at: thumbnailURL)
    }
}

enum ThumbnailError: Error, LocalizedError {
    case sourceNotFound
    case failedToLoadImage
    case failedToCreateThumbnail
    case failedToSaveThumbnail

    var errorDescription: String? {
        switch self {
        case .sourceNotFound:
            return "Source image not found"
        case .failedToLoadImage:
            return "Failed to load source image"
        case .failedToCreateThumbnail:
            return "Failed to create thumbnail"
        case .failedToSaveThumbnail:
            return "Failed to save thumbnail"
        }
    }
}
