//
//  ContentView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        GalleryView()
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

    return ContentView()
        .modelContainer(container)
}
