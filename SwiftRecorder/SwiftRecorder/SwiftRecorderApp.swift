//
//  SwiftRecorderApp.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import SwiftData

@main
struct SwiftRecorderApp: App {
    /// Shared recording view model for app-wide access
    @State private var recordingViewModel: RecordingViewModel = {
        let recordingManager = RecordingManager(
            captureService: ScreenCaptureService(),
            writerService: VideoWriterService()
        )
        return RecordingViewModel(recordingManager: recordingManager)
    }()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
            RecordingSession.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(recordingViewModel)
        }
        .modelContainer(sharedModelContainer)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Start Recording") {
                    Task {
                        await recordingViewModel.startRecording()
                    }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(recordingViewModel.isRecording)

                Button("Stop Recording") {
                    Task {
                        await recordingViewModel.stopRecording()
                    }
                }
                .keyboardShortcut(".", modifiers: [.command])
                .disabled(!recordingViewModel.isRecording && !recordingViewModel.isPaused)

                Divider()

                Button("Pause Recording") {
                    recordingViewModel.pauseRecording()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(!recordingViewModel.isRecording)

                Button("Resume Recording") {
                    recordingViewModel.resumeRecording()
                }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!recordingViewModel.isPaused)
            }
        }
    }
}
