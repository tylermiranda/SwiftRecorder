//
//  GalleryView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData
import AppKit

struct GalleryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Screenshot.timestamp, order: .reverse) private var screenshots: [Screenshot]
    @State private var selectedScreenshot: Screenshot?
    @State private var detailScreenshot: Screenshot?
    @State private var isCreatingScreenshot = false

    private let columns = [
        GridItem(.adaptive(minimum: 200, maximum: 300), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(screenshots) { screenshot in
                    ThumbnailCell(screenshot: screenshot, isSelected: selectedScreenshot?.timestamp == screenshot.timestamp)
                        .onTapGesture {
                            selectedScreenshot = screenshot
                            detailScreenshot = screenshot
                        }
                }
            }
            .padding(16)
        }
        .sheet(item: $detailScreenshot) { screenshot in
            DetailView(screenshot: screenshot)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                HStack {
                    Button(action: createTestScreenshot) {
                        Label("Create Screenshot", systemImage: "plus")
                    }
                    .disabled(isCreatingScreenshot)

                    Button(action: deleteSelected) {
                        Label("Delete Selected", systemImage: "trash")
                    }
                    .disabled(selectedScreenshot == nil)
                }
            }
        }
    }

    private func createTestScreenshot() {
        isCreatingScreenshot = true

        Task {
            await createScreenshotWithThumbnail()
            await MainActor.run {
                isCreatingScreenshot = false
            }
        }
    }

    @MainActor
    private func createScreenshotWithThumbnail() async {
        // Create a test image (800x600 gradient rectangle)
        let imageSize = NSSize(width: 800, height: 600)
        let image = NSImage(size: imageSize)
        image.lockFocus()

        // Create a gradient background
        let gradient = NSGradient(colors: [.systemBlue, .systemPurple])
        gradient?.draw(in: NSRect(origin: .zero, size: imageSize), angle: 45)

        // Add some text
        let text = "Test Screenshot \(Date().formatted(date: .abbreviated, time: .standard))"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 48, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let textSize = text.size(withAttributes: attrs)
        let textRect = NSRect(
            x: (imageSize.width - textSize.width) / 2,
            y: (imageSize.height - textSize.height) / 2,
            width: textSize.width,
            height: textSize.height
        )
        text.draw(in: textRect, withAttributes: attrs)

        image.unlockFocus()

        // Save image to a file
        let fileManager = FileManager.default
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDirectory = appSupportURL.appendingPathComponent("SwiftRecorder", isDirectory: true)
        let screenshotsDirectory = appDirectory.appendingPathComponent("Screenshots", isDirectory: true)

        // Create directories if they don't exist
        try? fileManager.createDirectory(at: screenshotsDirectory, withIntermediateDirectories: true)

        // Generate unique filename
        let timestamp = Date().timeIntervalSince1970
        let filename = "screenshot_\(timestamp).png"
        let imagePath = screenshotsDirectory.appendingPathComponent(filename)

        // Save the image as PNG
        guard let tiffData = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            return
        }

        do {
            try pngData.write(to: imagePath)

            // Generate thumbnail
            let thumbnailPath: String?
            do {
                thumbnailPath = try await ThumbnailGenerator.shared.generateThumbnail(from: imagePath.path)
            } catch {
                thumbnailPath = nil
            }

            // Create and insert screenshot
            let screenshot = Screenshot(
                timestamp: Date(),
                imagePath: imagePath.path,
                thumbnailPath: thumbnailPath
            )
            modelContext.insert(screenshot)
        } catch {
            // Silently handle errors
        }
    }

    private func deleteSelected() {
        guard let selected = selectedScreenshot else { return }

        withAnimation {
            // Delete thumbnail if it exists
            if let imagePath = selected.imagePath {
                ThumbnailGenerator.shared.deleteThumbnail(for: imagePath)

                // Delete source image file
                try? FileManager.default.removeItem(atPath: imagePath)
            }

            modelContext.delete(selected)
            selectedScreenshot = nil
        }
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Screenshot.self, configurations: config)

    // Add sample screenshots
    let context = container.mainContext
    for i in 1...5 {
        let screenshot = Screenshot(timestamp: Date().addingTimeInterval(Double(-i * 3600)))
        context.insert(screenshot)
    }

    return GalleryView()
        .modelContainer(container)
}
