//
//  GalleryView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData

struct GalleryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Screenshot.timestamp, order: .reverse) private var screenshots: [Screenshot]
    @State private var selectedScreenshot: Screenshot?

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
                        }
                }
            }
            .padding(16)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: deleteSelected) {
                    Label("Delete Selected", systemImage: "trash")
                }
                .disabled(selectedScreenshot == nil)
            }
        }
    }

    private func deleteSelected() {
        guard let selected = selectedScreenshot else { return }

        withAnimation {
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
