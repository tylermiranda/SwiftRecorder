//
//  RegionSelectionView.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import SwiftUI
import CoreGraphics

struct RegionSelectionView: View {
    @Binding var config: RecordingConfig
    @State private var selectedDisplayIndex: Int = 0
    @State private var availableDisplays: [ScreenCaptureService.DisplayInfo] = []
    @State private var isLoadingDisplays: Bool = false
    @State private var customRegionX: String = ""
    @State private var customRegionY: String = ""
    @State private var customRegionWidth: String = ""
    @State private var customRegionHeight: String = ""
    @State private var showCustomRegionInput: Bool = false

    private let captureService = ScreenCaptureService()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            Text("Recording Area")
                .font(.headline)
                .padding(.bottom, 8)

            // Recording mode selection
            Picker("Mode", selection: $config.region) {
                Text("Fullscreen").tag(nil as CGRect?)
                Text("Custom Region").tag(CGRect.zero as CGRect?)
            }
            .pickerStyle(.segmented)

            // Fullscreen info
            if config.region == nil {
                fullscreenInfoView
            }

            // Custom region controls
            if config.region != nil {
                customRegionView
            }
        }
        .padding()
        .onAppear {
            Task {
                await loadDisplays()
            }
        }
        .onChange(of: config.region) { oldValue, newValue in
            if newValue != nil && newValue?.width == 0 {
                // User switched to custom mode, initialize with default
                showCustomRegionInput = true
            }
        }
    }

    private var fullscreenInfoView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "rectangle.on.rectangle")
                    .foregroundStyle(.secondary)
                Text("Recording will capture the entire main display")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if !availableDisplays.isEmpty {
                Text("Available: \(availableDisplays.first?.description ?? "Unknown display")")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 8)
    }

    private var customRegionView: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Display selection
            if isLoadingDisplays {
                HStack {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Loading displays...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if availableDisplays.isEmpty {
                Text("No displays available")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            } else {
                Picker("Display", selection: $selectedDisplayIndex) {
                    ForEach(availableDisplays.indices, id: \.self) { index in
                        Text(availableDisplays[index].description).tag(index)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: selectedDisplayIndex) { _, _ in
                    updateDisplayID()
                }

                // Region info
                regionInfoView

                // Preset regions
                presetRegionsView

                // Custom region input
                customRegionInputView
            }
        }
        .padding(.vertical, 8)
    }

    private var regionInfoView: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let region = config.region {
                Text("Current Region:")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("X: \(Int(region.origin.x)), Y: \(Int(region.origin.y))")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("Width: \(Int(region.width)), Height: \(Int(region.height))")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var presetRegionsView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Presets")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                presetButton("1080p", width: 1920, height: 1080)
                presetButton("720p", width: 1280, height: 720)
                presetButton("Half Screen", relativeWidth: 0.5, relativeHeight: 1.0)
                presetButton("Quarter", relativeWidth: 0.5, relativeHeight: 0.5)
            }
        }
    }

    private func presetButton(_ title: String, width: Int, height: Int) -> some View {
        Button(action: {
            applyPreset(width: CGFloat(width), height: CGFloat(height), relative: false)
        }) {
            Text(title)
                .font(.caption)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(0.1))
                .foregroundStyle(.blue)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    private func presetButton(_ title: String, relativeWidth: Double, relativeHeight: Double) -> some View {
        Button(action: {
            applyPreset(relativeWidth: relativeWidth, relativeHeight: relativeHeight)
        }) {
            Text(title)
                .font(.caption)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(0.1))
                .foregroundStyle(.blue)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    private var customRegionInputView: some View {
        DisclosureGroup("Custom Region") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TextField("X", text: $customRegionX)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)

                    TextField("Y", text: $customRegionY)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)

                    Text("position")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 50)
                }

                HStack {
                    TextField("W", text: $customRegionWidth)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)

                    TextField("H", text: $customRegionHeight)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)

                    Text("size")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 50)
                }

                Button(action: applyCustomRegion) {
                    Text("Apply")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background(Color.green)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Helper Methods

    private func loadDisplays() async {
        isLoadingDisplays = true
        do {
            let displays = try await captureService.discoverDisplays()
            await MainActor.run {
                availableDisplays = displays
                selectedDisplayIndex = displays.firstIndex(where: { $0.isMain }) ?? 0
                updateDisplayID()

                // Initialize custom region fields with current region
                if let region = config.region, region.width > 0 {
                    customRegionX = String(Int(region.origin.x))
                    customRegionY = String(Int(region.origin.y))
                    customRegionWidth = String(Int(region.width))
                    customRegionHeight = String(Int(region.height))
                }
                isLoadingDisplays = false
            }
        } catch {
            await MainActor.run {
                isLoadingDisplays = false
            }
        }
    }

    private func updateDisplayID() {
        guard selectedDisplayIndex < availableDisplays.count else { return }
        let displayInfo = availableDisplays[selectedDisplayIndex]
        config = RecordingConfig(
            region: config.region,
            frameRate: config.frameRate,
            showsCursor: config.showsCursor,
            displayID: displayInfo.displayID
        )
    }

    private func applyPreset(width: CGFloat, height: CGFloat, relative: Bool) {
        Task {
            do {
                let displayID: CGDirectDisplayID
                if selectedDisplayIndex < availableDisplays.count {
                    displayID = availableDisplays[selectedDisplayIndex].displayID
                } else {
                    displayID = 0
                }

                let region: CGRect
                if relative {
                    region = try await captureService.createRegion(
                        x: 0,
                        y: 0,
                        width: width,
                        height: height,
                        for: displayID,
                        relative: true
                    )
                } else {
                    region = try await captureService.createRegion(
                        x: 0,
                        y: 0,
                        width: width,
                        height: height,
                        for: displayID,
                        relative: false
                    )
                }

                await MainActor.run {
                    config = RecordingConfig(
                        region: region,
                        frameRate: config.frameRate,
                        showsCursor: config.showsCursor,
                        displayID: displayID
                    )

                    // Update input fields
                    customRegionX = String(Int(region.origin.x))
                    customRegionY = String(Int(region.origin.y))
                    customRegionWidth = String(Int(region.width))
                    customRegionHeight = String(Int(region.height))
                }
            } catch {
                // Handle error silently for now
            }
        }
    }

    private func applyPreset(relativeWidth: Double, relativeHeight: Double) {
        Task {
            do {
                let displayID: CGDirectDisplayID
                if selectedDisplayIndex < availableDisplays.count {
                    displayID = availableDisplays[selectedDisplayIndex].displayID
                } else {
                    displayID = 0
                }

                let region = try await captureService.createRegion(
                    x: 0,
                    y: 0,
                    width: relativeWidth,
                    height: relativeHeight,
                    for: displayID,
                    relative: true
                )

                await MainActor.run {
                    config = RecordingConfig(
                        region: region,
                        frameRate: config.frameRate,
                        showsCursor: config.showsCursor,
                        displayID: displayID
                    )

                    // Update input fields
                    customRegionX = String(Int(region.origin.x))
                    customRegionY = String(Int(region.origin.y))
                    customRegionWidth = String(Int(region.width))
                    customRegionHeight = String(Int(region.height))
                }
            } catch {
                // Handle error silently for now
            }
        }
    }

    private func applyCustomRegion() {
        guard let x = Double(customRegionX),
              let y = Double(customRegionY),
              let width = Double(customRegionWidth),
              let height = Double(customRegionHeight),
              width > 0, height > 0 else {
            return
        }

        let displayID: CGDirectDisplayID
        if selectedDisplayIndex < availableDisplays.count {
            displayID = availableDisplays[selectedDisplayIndex].displayID
        } else {
            displayID = 0
        }

        let region = CGRect(x: x, y: y, width: width, height: height)

        Task {
            do {
                // Validate and potentially clamp the region
                let validatedRegion = try await captureService.validateCaptureRegion(
                    region,
                    for: displayID,
                    clampToBounds: true
                )

                await MainActor.run {
                    config = RecordingConfig(
                        region: validatedRegion,
                        frameRate: config.frameRate,
                        showsCursor: config.showsCursor,
                        displayID: displayID
                    )
                }
            } catch {
                // If validation fails, still apply the region
                // The service will handle the error during recording
                await MainActor.run {
                    config = RecordingConfig(
                        region: region,
                        frameRate: config.frameRate,
                        showsCursor: config.showsCursor,
                        displayID: displayID
                    )
                }
            }
        }
    }
}

#Preview {
    RegionSelectionView(config: .constant(RecordingConfig.fullscreen))
        .frame(width: 400, height: 400)
}
