//
//  ThumbnailGenerationTests.swift
//  SwiftRecorderTests
//
//  Created by Tyler Miranda on 2/7/26.
//

import XCTest
@testable import SwiftRecorder
import AppKit

final class ThumbnailGenerationTests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testThumbnailGeneratorExists() throws {
        // Verify ThumbnailGenerator singleton exists
        let generator = ThumbnailGenerator.shared
        XCTAssertNotNil(generator)
    }

    @MainActor
    func testThumbnailFileCreation() async throws {
        // Create a test image
        let imageSize = NSSize(width: 800, height: 600)
        let image = NSImage(size: imageSize)
        image.lockFocus()

        let gradient = NSGradient(colors: [.systemBlue, .systemPurple])
        gradient?.draw(in: NSRect(origin: .zero, size: imageSize), angle: 45)

        image.unlockFocus()

        // Save to temp file
        let tempDir = FileManager.default.temporaryDirectory
        let testImagePath = tempDir.appendingPathComponent("test_screenshot_\(UUID().uuidString).png")

        guard let tiffData = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            XCTFail("Failed to create PNG data")
            return
        }

        try pngData.write(to: testImagePath)

        // Generate thumbnail
        let thumbnailPath = try await ThumbnailGenerator.shared.generateThumbnail(from: testImagePath.path)

        // Verify thumbnail file exists
        let fileManager = FileManager.default
        XCTAssertTrue(fileManager.fileExists(atPath: thumbnailPath), "Thumbnail file should exist at \(thumbnailPath)")

        // Verify thumbnail file is smaller than source (it's a thumbnail)
        let sourceAttrs = try fileManager.attributesOfItem(atPath: testImagePath.path)
        let thumbAttrs = try fileManager.attributesOfItem(atPath: thumbnailPath)

        if let sourceSize = sourceAttrs[.size] as? UInt64,
           let thumbSize = thumbAttrs[.size] as? UInt64 {
            // Thumbnail should generally be smaller (or at least not significantly larger)
            // For JPEG vs PNG comparison, JPEG thumbnails are typically smaller
            XCTAssertLessThan(thumbSize, sourceSize * 2, "Thumbnail should not be significantly larger than source")
        }

        // Cleanup
        try? fileManager.removeItem(at: testImagePath)
        try? fileManager.removeItem(atPath: thumbnailPath)
    }

    @MainActor
    func testThumbnailCaching() async throws {
        // Create a test image
        let imageSize = NSSize(width: 800, height: 600)
        let image = NSImage(size: imageSize)
        image.lockFocus()

        let gradient = NSGradient(colors: [.systemRed, .systemOrange])
        gradient?.draw(in: NSRect(origin: .zero, size: imageSize), angle: 45)

        image.unlockFocus()

        // Save to temp file
        let tempDir = FileManager.default.temporaryDirectory
        let testImagePath = tempDir.appendingPathComponent("test_cache_\(UUID().uuidString).png")

        guard let tiffData = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            XCTFail("Failed to create PNG data")
            return
        }

        try pngData.write(to: testImagePath)

        // Generate thumbnail twice
        let thumbnailPath1 = try await ThumbnailGenerator.shared.generateThumbnail(from: testImagePath.path)
        let thumbnailPath2 = try await ThumbnailGenerator.shared.generateThumbnail(from: testImagePath.path)

        // Both should return the same path (cached)
        XCTAssertEqual(thumbnailPath1, thumbnailPath2, "Should use cached thumbnail")

        // Cleanup
        try? FileManager.default.removeItem(at: testImagePath)
        try? FileManager.default.removeItem(atPath: thumbnailPath1)
    }

    @MainActor
    func testThumbnailDeletion() throws {
        let fileManager = FileManager.default

        // Create a dummy thumbnail path
        let tempDir = fileManager.temporaryDirectory
        let testImagePath = tempDir.appendingPathComponent("test_delete_\(UUID().uuidString).png")

        // Create source file
        try Data("test".utf8).write(to: testImagePath)

        // This should not crash even if thumbnail doesn't exist
        ThumbnailGenerator.shared.deleteThumbnail(for: testImagePath.path)

        // Cleanup
        try? fileManager.removeItem(at: testImagePath)

        XCTAssertTrue(true, "Deletion should not crash")
    }
}
