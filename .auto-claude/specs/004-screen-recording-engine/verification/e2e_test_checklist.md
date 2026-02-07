# End-to-End Verification Checklist: Fullscreen Recording

This checklist guides you through the complete verification of fullscreen recording functionality.

## Prerequisites

- [ ] macOS 12.3 or later installed
- [ ] Xcode 14.0 or later installed
- [ ] Project builds successfully (run: `xcodebuild -project SwiftRecorder/SwiftRecorder.xcodeproj -scheme SwiftRecorder build`)
- [ ] Screen recording permission will be granted when prompted

## Verification Steps

### 1. Launch Application

- [ ] Open `SwiftRecorder/SwiftRecorder.xcodeproj` in Xcode
- [ ] Click the "Run" button (or press Cmd+R) to launch the app
- [ ] Verify the app window opens with the recording controls visible
- [ ] If prompted for screen recording permission, click "Open System Settings" and grant permission
- [ ] Restart the app after granting permission

### 2. Verify UI Elements

- [ ] Confirm "Start Recording" button is visible and enabled (green)
- [ ] Confirm "Stop Recording" button is visible but disabled (red)
- [ ] Confirm status text shows "Ready"
- [ ] Confirm recording indicator (red dot) is not visible

### 3. Start Fullscreen Recording

- [ ] Click "Start Recording" button
- [ ] Verify status changes to "Starting..."
- [ ] Within 1-2 seconds, verify status changes to "Recording"
- [ ] Verify "Start Recording" button becomes disabled
- [ ] Verify "Stop Recording" button becomes enabled
- [ ] Verify recording indicator (red dot) appears and pulses

### 4. Perform Visible Actions

- [ ] Open a new window or application (e.g., Safari, TextEdit)
- [ ] Move windows around on screen
- [ ] Type some text in a text editor
- [ ] Open and scroll through a document
- [ ] Make sure actions are clearly visible on screen

### 5. Stop Recording

- [ ] Click "Stop Recording" button
- [ ] Verify status changes to "Stopping..."
- [ ] Within 1-3 seconds, verify status changes to "Ready"
- [ ] Verify "Start Recording" button becomes enabled again
- [ ] Verify "Stop Recording" button becomes disabled
- [ ] Verify recording indicator disappears

### 6. Verify Output File

- [ ] Open Finder and navigate to `~/Movies/SwiftRecorder/`
- [ ] Verify a new MP4 file exists with timestamp in the filename
- [ ] Note the filename for verification

#### 6a. Automated MP4 Verification

Run the verification script:
```bash
cd .auto-claude/specs/004-screen-recording-engine/verification
chmod +x verify_mp4.sh
./verify_mp4.sh ~/Movies/SwiftRecorder/<recording_file.mp4>
```

- [ ] Verify script passes all checks:
  - [ ] File has .mp4 extension
  - [ ] File size is reasonable (> 1KB)
  - [ ] File is valid MP4 format
  - [ ] Video codec is H.264 or HEVC
  - [ ] Video has valid resolution
  - [ ] Video has frame rate information

#### 6b. Manual Playback Verification

- [ ] Double-click the MP4 file to open in QuickTime Player or VLC
- [ ] Verify video plays smoothly
- [ ] Verify the actions you performed are visible in the recording
- [ ] Verify audio (if any) is present
- [ ] Verify video quality is acceptable

### 7. Verify Export Performance

For a meaningful performance test, record for at least 2-3 minutes:

- [ ] Start a new recording
- [ ] Let it run for 2-3 minutes
- [ ] Click "Stop Recording"
- [ ] Start a timer when you click "Stop"
- [ ] Stop the timer when the file appears in Finder
- [ ] Export should complete in under 5 seconds for a 2-3 minute recording

**Performance Formula:**
- Target: Under 30 seconds for 10-minute recording
- Proportional: Under 3 seconds for 1-minute recording
- With hardware acceleration, export should be nearly instantaneous

Run the performance test helper:
```bash
cd .auto-claude/specs/004-screen-recording-engine/verification
chmod +x test_export_performance.sh
./test_export_performance.sh
```

### 8. Verify Keyboard Shortcuts (Optional but Recommended)

- [ ] Press `Cmd+Shift+R` to start recording
- [ ] Verify recording starts
- [ ] Press `Cmd+.` (period) to stop recording
- [ ] Verify recording stops
- [ ] Press `Cmd+Shift+P` to pause recording (if implemented)
- [ ] Press `Cmd+Option+P` to resume recording (if implemented)

### 9. Verify Metadata Storage

- [ ] Check that recording session metadata was saved
- [ ] Use the metadata verification script (if available)

### 10. Error Recovery (Optional)

- [ ] Try starting a recording while already recording (should fail gracefully)
- [ ] Try stopping when not recording (should fail gracefully)
- [ ] Force quit the app during recording and verify no file corruption

## Known Issues and Troubleshooting

### Permission Denied
- **Issue**: App doesn't have screen recording permission
- **Fix**: Open System Settings > Privacy & Security > Screen Recording > Enable SwiftRecorder

### No Output File
- **Issue**: Recording completes but no file appears
- **Fix**: Check Console.app for error messages, verify ~/Movies/SwiftRecorder/ directory exists

### Export Takes Too Long
- **Issue**: Export takes more than 30 seconds for 10-minute recording
- **Fix**: Verify hardware acceleration is enabled, check Activity Monitor for high CPU usage

### Video Quality Issues
- **Issue**: Video is blurry or pixelated
- **Fix**: Check VideoSettings configuration, verify bitrate settings are adequate

## Sign-off

- [ ] All critical checks passed
- [ ] Output file is valid MP4 with correct content
- [ ] Export performance meets requirements (< 30s for 10-min recording)
- [ ] No critical errors or crashes observed

**Tester**: ________________
**Date**: ________________
**Build Version**: ________________
**Notes**: ________________
