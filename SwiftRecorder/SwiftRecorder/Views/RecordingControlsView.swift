//
//  RecordingControlsView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI

struct RecordingControlsView: View {
    @State private var viewModel: RecordingViewModel

    init(viewModel: RecordingViewModel) {
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 20) {
            // Recording indicator
            recordingIndicator

            // Control buttons
            controlButtons
        }
        .padding()
    }

    private var recordingIndicator: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(viewModel.isRecording ? Color.red : Color.gray)
                .frame(width: 12, height: 12)
                .scaleEffect(viewModel.isRecording ? 1.2 : 1.0)
                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: viewModel.isRecording)

            Text(statusText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var controlButtons: some View {
        HStack(spacing: 16) {
            if viewModel.isRecording || viewModel.isPaused {
                // Stop button
                Button(action: {
                    Task {
                        await viewModel.stopRecording()
                    }
                }) {
                    Label("Stop", systemImage: "stop.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.red)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)

                // Pause/Resume button
                Button(action: {
                    if viewModel.isPaused {
                        viewModel.resumeRecording()
                    } else {
                        viewModel.pauseRecording()
                    }
                }) {
                    Label(
                        viewModel.isPaused ? "Resume" : "Pause",
                        systemImage: viewModel.isPaused ? "play.circle.fill" : "pause.circle.fill"
                    )
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.orange)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            } else {
                // Start button
                Button(action: {
                    Task {
                        await viewModel.startRecording()
                    }
                }) {
                    Label("Start Recording", systemImage: "record.circle")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(isStarting ? Color.gray : Color.green)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .disabled(isStarting || isStopping)
            }

            // Reset button (shown when in error state)
            if case .error = viewModel.state {
                Button(action: {
                    viewModel.reset()
                }) {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.blue)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var isStarting: Bool {
        if case .starting = viewModel.state {
            return true
        }
        return false
    }

    private var isStopping: Bool {
        if case .stopping = viewModel.state {
            return true
        }
        return false
    }

    private var statusText: String {
        switch viewModel.state {
        case .idle:
            return "Ready to record"
        case .starting:
            return "Starting..."
        case .recording:
            return "Recording"
        case .paused:
            return "Paused"
        case .stopping:
            return "Stopping..."
        case .error(let message):
            return "Error: \(message)"
        }
    }
}

#Preview {
    RecordingControlsView(viewModel: RecordingViewModel())
}
