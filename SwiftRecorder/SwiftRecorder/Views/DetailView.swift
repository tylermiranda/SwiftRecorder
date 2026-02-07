//
//  DetailView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData

struct DetailView: View {
    let screenshot: Screenshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Screenshot Details")
                    .font(.headline)
                Spacer()
                Button("Close") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            // Image display
            ScrollView([.horizontal, .vertical]) {
                if let imagePath = screenshot.imagePath {
                    let imageURL = URL(fileURLWithPath: imagePath)
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .empty:
                            ProgressView("Loading image...")
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        case .failure:
                            VStack(spacing: 16) {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.system(size: 48))
                                    .foregroundStyle(.secondary)
                                Text("Failed to load screenshot")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding()
                        @unknown default:
                            ProgressView("Loading image...")
                        }
                    }
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "photo")
                            .font(.system(size: 48))
                            .foregroundStyle(.secondary)
                        Text("No image available")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
                }
            }

            Divider()

            // Footer with metadata
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Created:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(screenshot.timestamp, format: Date.FormatStyle(date: .long, time: .standard))
                        .font(.body)
                }

                Spacer()

                if let imagePath = screenshot.imagePath {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Location:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text((imagePath as NSString).lastPathComponent)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))
        }
        .frame(minWidth: 600, minHeight: 400)
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Screenshot.self, configurations: config)

    let screenshot = Screenshot(
        timestamp: Date(),
        imagePath: "/tmp/test.png",
        thumbnailPath: "/tmp/test_thumb.jpg"
    )

    return DetailView(screenshot: screenshot)
        .modelContainer(container)
}
