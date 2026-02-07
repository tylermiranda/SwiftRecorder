//
//  ThumbnailCell.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData

struct ThumbnailCell: View {
    let screenshot: Screenshot
    var isSelected: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Thumbnail image
            if let thumbnailPath = screenshot.thumbnailPath {
                let imageURL = URL(fileURLWithPath: thumbnailPath)
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .empty:
                        placeholderView
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: .infinity)
                            .frame(height: 200)
                            .cornerRadius(8)
                    case .failure:
                        placeholderView
                    @unknown default:
                        placeholderView
                    }
                }
            } else {
                placeholderView
            }

            // Timestamp label
            Text(screenshot.timestamp, format: Date.FormatStyle(date: .abbreviated, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
        )
    }

    private var placeholderView: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color(nsColor: .separatorColor))
            .frame(height: 200)
            .overlay(
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
            )
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Screenshot.self, configurations: config)

    // Create a sample screenshot
    let screenshot = Screenshot(timestamp: Date())

    return ThumbnailCell(screenshot: screenshot, isSelected: false)
        .modelContainer(container)
        .frame(width: 250, height: 300)
}
