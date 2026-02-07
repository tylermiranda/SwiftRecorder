//
//  ContentView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: RecordingViewModel

    init() {
        let recordingManager = RecordingManager(
            captureService: ScreenCaptureService(),
            writerService: VideoWriterService()
        )
        _viewModel = State(initialValue: RecordingViewModel(recordingManager: recordingManager))
    }

    var body: some View {
        VStack {
            RecordingControlsView(viewModel: viewModel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            viewModel.setModelContext(modelContext)
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: RecordingSession.self, inMemory: true)
}
