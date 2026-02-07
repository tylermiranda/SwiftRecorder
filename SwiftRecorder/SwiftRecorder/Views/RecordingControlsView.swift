//
//  RecordingControlsView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI

struct RecordingControlsView: View {
    @State private var viewModel: RecordingViewModel
    @State private var showRegionSelection: Bool = false

    init(viewModel: RecordingViewModel) {
        self._viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: 20) {
            // Recording indicator
            recordingIndicator

            // Recording mode and configuration
            configurationSection

            // Control buttons
            controlButtons
        }
        .padding()
        .sheet(isPresented: $showRegionSelection) {
            RegionSelectionView(config: bindingConfig)
                .frame(width: 500, height: 500)
        }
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

    private var configurationSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Recording Mode:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Picker("", selection: Binding(
                    get: { viewModel.config.region },
                    set: { newRegion in
                        var updatedConfig = viewModel.config
                        updatedConfig.region = newRegion
                        viewModel.updateConfig(updatedConfig)
                    }
                )) {
                    Text("Fullscreen").tag(nil as CGRect?)
                    Text("Custom Region").tag(CGRect.zero as CGRect?)
                }
                .pickerStyle(.segmented)
                .frame(width: 200)

                if viewModel.config.region != nil {
                    Button(action: { showRegionSelection = true }) {
                        Label("Configure Region", systemImage: "slider.horizontal.3")
                            .font(.caption)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.blue.opacity(0.1))
                            .foregroundStyle(.blue)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Current region info
            if let region = viewModel.config.region, region.width > 0 {
                HStack {
                    Image(systemName: "rectangle.on.rectangle")
                        .foregroundStyle(.secondary)
                    Text("Custom Region: \(Int(region.width))×\(Int(region.height)) at (\(Int(region.origin.x)), \(Int(region.origin.y)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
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

    // Binding helper for RegionSelectionView
    private var bindingConfig: Binding<RecordingConfig> {
        Binding(
            get: { viewModel.config },
            set: { newConfig in
                viewModel.updateConfig(newConfig)
            }
        )
    }
}

#Preview {
    RecordingControlsView(viewModel: RecordingViewModel())
}
