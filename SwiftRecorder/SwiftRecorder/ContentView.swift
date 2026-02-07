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
    @Environment(RecordingViewModel.self) private var viewModel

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
    let recordingManager = RecordingManager(
        captureService: ScreenCaptureService(),
        writerService: VideoWriterService()
    )
    let viewModel = RecordingViewModel(recordingManager: recordingManager)

    return ContentView()
        .environment(viewModel)
        .modelContainer(for: RecordingSession.self, inMemory: true)
}
