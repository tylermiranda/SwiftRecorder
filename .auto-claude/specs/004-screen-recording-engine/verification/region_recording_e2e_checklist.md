# End-to-End Verification Checklist: Region Recording

This checklist guides you through the complete verification of region recording functionality, including custom area selection and verification that only the selected region is captured.

## Prerequisites

- [ ] macOS 12.3 or later installed
- [ ] Xcode 14.0 or later installed
- [ ] Project builds successfully (run: `xcodebuild -project SwiftRecorder/SwiftRecorder.xcodeproj -scheme SwiftRecorder build`)
- [ ] Screen recording permission will be granted when prompted
- [ ] Completed fullscreen recording verification (e2e_test_checklist.md)

## Verification Steps

### 1. Launch Application and Grant Permissions

- [ ] Open `SwiftRecorder/SwiftRecorder.xcodeproj` in Xcode
- [ ] Click the "Run" button (or press Cmd+R) to launch the app
- [ ] Verify the app window opens with the recording controls visible
- [ ] Verify "Recording Mode" picker is visible with "Fullscreen" and "Custom Region" options
- [ ] If prompted for screen recording permission, click "Open System Settings" and grant permission
- [ ] Restart the app after granting permission

### 2. Switch to Region Recording Mode

- [ ] Locate the "Recording Mode" segmented picker at the top of the controls
- [ ] Click "Custom Region" segment
- [ ] Verify a "Configure Region" button appears next to the picker
- [ ] Verify current region info is displayed (e.g., "Custom Region: 0×0 at (0, 0)")
- [ ] Verify "Start Recording" button is still visible and enabled (green)

### 3. Open Region Configuration Sheet

- [ ] Click "Configure Region" button
- [ ] Verify a sheet/modal window opens with region selection controls
- [ ] Verify the sheet title is "Recording Area"
- [ ] Verify display picker shows available displays
- [ ] Verify "Quick Presets" section is visible

### 4. Test Preset Region - 1080p

- [ ] In the region configuration sheet, click "1080p" preset button
- [ ] Verify region info updates to show "1920" width and "1080" height
- [ ] Verify position shows "X: 0, Y: 0"
- [ ] Click "Apply" button in custom region section (if needed)
- [ ] Close the region configuration sheet
- [ ] Verify main window shows updated region info: "Custom Region: 1920×1080 at (0, 0)"

### 5. Test Preset Region - 720p

- [ ] Reopen region configuration sheet by clicking "Configure Region"
- [ ] Click "720p" preset button
- [ ] Verify region info updates to show "1280" width and "720" height
- [ ] Verify position shows "X: 0, Y: 0"
- [ ] Close the sheet
- [ ] Verify main window shows updated region: "Custom Region: 1280×720 at (0, 0)"

### 6. Test Relative Preset - Half Screen

- [ ] Reopen region configuration sheet
- [ ] Click "Half Screen" preset button
- [ ] Verify region info shows dimensions that are 50% of display width
- [ ] Verify position shows "X: 0, Y: 0"
- [ ] Note the actual dimensions displayed
- [ ] Close the sheet
- [ ] Verify main window reflects the half-screen dimensions

### 7. Test Custom Region Input

- [ ] Reopen region configuration sheet
- [ ] Expand "Custom Region" disclosure group
- [ ] Enter custom values:
  - X: `100`
  - Y: `100`
  - W: `800`
  - H: `600`
- [ ] Click "Apply" button
- [ ] Verify region info updates to show the custom values
- [ ] Verify the values are accepted (no error message)
- [ ] Close the sheet
- [ ] Verify main window shows: "Custom Region: 800×600 at (100, 100)"

### 8. Start Region Recording

- [ ] Click "Start Recording" button
- [ ] Verify status changes to "Starting..."
- [ ] Within 1-2 seconds, verify status changes to "Recording"
- [ ] Verify "Start Recording" button becomes disabled
- [ ] Verify "Stop Recording" button becomes enabled
- [ ] Verify recording indicator (red dot) appears and pulses

### 9. Verify Region Capture - Visual Test

- [ ] Open a text editor (TextEdit, VS Code, etc.)
- [ ] Position the text editor window so it overlaps the recorded region
- [ ] Type some text in a location that is:
  - **Inside** the recorded region (should appear in output)
  - **Outside** the recorded region (should NOT appear in output)
- [ ] For example, if recording 800×600 at (100, 100):
  - Position text at coordinates (200, 200) - inside region
  - Position text at coordinates (50, 50) - outside region
- [ ] Open a web browser and navigate to a colorful website
- [ ] Position the browser window partially inside and partially outside the recorded region
- [ ] Scroll the page to create movement

### 10. Stop Recording

- [ ] Click "Stop Recording" button
- [ ] Verify status changes to "Stopping..."
- [ ] Within 1-3 seconds, verify status changes to "Ready"
- [ ] Verify "Start Recording" button becomes enabled again
- [ ] Verify "Stop Recording" button becomes disabled
- [ ] Verify recording indicator disappears

### 11. Verify Output File - Region Boundaries

- [ ] Open Finder and navigate to `~/Movies/SwiftRecorder/`
- [ ] Verify a new MP4 file exists with timestamp in the filename
- [ ] Note the filename for verification

#### 11a. Automated MP4 Verification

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
  - [ ] Video has expected resolution (should match custom region, e.g., 800×600)
  - [ ] Video has frame rate information

#### 11b. Manual Playback Verification - Region Boundaries

- [ ] Double-click the MP4 file to open in QuickTime Player or VLC
- [ ] Verify video plays smoothly
- [ ] **CRITICAL CHECK**: Verify the video dimensions match your selected region
  - If you recorded 800×600, the video should show exactly that resolution
  - Use QuickTime Player > Window > Show Movie Inspector to check dimensions
- [ ] Verify content inside the region is visible
- [ ] Verify content outside the region is NOT visible (black or cropped)
- [ ] Verify the position is correct (top-left corner matches your X, Y coordinates)

### 12. Test Multiple Region Configurations

Repeat steps 3-11 with different region configurations:

#### 12a. Small Region (Top-Left Corner)

- [ ] Configure region: X=0, Y=0, W=400, H=300
- [ ] Record for 10-15 seconds
- [ ] Verify output video is exactly 400×300
- [ ] Verify only top-left corner is captured

#### 12b. Small Region (Offset from Origin)

- [ ] Configure region: X=500, Y=300, W=640, H=480
- [ ] Record for 10-15 seconds
- [ ] Verify output video is exactly 640×480
- [ ] Verify only the offset area is captured
- [ ] Verify video starts at correct screen position

#### 12c. Large Region (Near Full Display)

- [ ] Configure region to be slightly smaller than full display
- [ ] Record for 10-15 seconds
- [ ] Verify output video dimensions match configuration
- [ ] Verify edges are correctly cropped

### 13. Test Region Validation

#### 13a. Test Oversized Region

- [ ] Try entering a region larger than display (e.g., W=10000, H=10000)
- [ ] Verify region is either rejected or clamped to display bounds
- [ ] If clamped, verify the clamped values are displayed

#### 13b. Test Negative Coordinates

- [ ] Try entering negative X or Y values
- [ ] Verify region is either rejected or adjusted
- [ ] Verify no crash or unexpected behavior

#### 13c. Test Invalid Dimensions

- [ ] Try entering zero or negative width/height
- [ ] Verify values are rejected or the apply button has no effect
- [ ] Verify no crash or unexpected behavior

### 14. Test Display Selection (Multi-Monitor Setup)

**Skip this step if you only have one display**

- [ ] Reopen region configuration sheet
- [ ] Use display picker to select a secondary display
- [ ] Configure a region on the secondary display
- [ ] Start recording
- [ ] Perform actions on the selected display only
- [ ] Stop recording
- [ ] Verify output captures only the selected display

### 15. Verify Export Performance with Regions

- [ ] Start a region recording (e.g., 1920×1080)
- [ ] Let it run for 2-3 minutes
- [ ] Click "Stop Recording"
- [ ] Start a timer when you click "Stop"
- [ ] Stop the timer when the file appears in Finder
- [ ] Export should complete in under 5 seconds for a 2-3 minute recording
- [ ] Performance should be similar to fullscreen recording

### 16. Test Keyboard Shortcuts with Regions

- [ ] Select a custom region
- [ ] Press `Cmd+Shift+R` to start recording
- [ ] Verify recording starts with the selected region
- [ ] Perform visible actions
- [ ] Press `Cmd+.` (period) to stop recording
- [ ] Verify recording stops and output file has correct region dimensions

### 17. Verify Metadata Storage

- [ ] Check that recording session metadata was saved with region information
- [ ] Verify RecordingSession includes correct dimensions (width, height)
- [ ] Verify file path points to the correct output file

### 18. Error Recovery - Region Configuration

- [ ] Try starting recording with an invalid region configuration
- [ ] Verify error message is displayed
- [ ] Verify app doesn't crash
- [ ] Reset and try again with valid region

## Region-Specific Acceptance Criteria

- [ ] All region presets (1080p, 720p, Half, Quarter) work correctly
- [ ] Custom region input accepts valid coordinates and dimensions
- [ ] Output video resolution matches selected region dimensions
- [ ] Output video content is limited to the selected region
- [ ] Region boundaries are accurately captured (no offset drift)
- [ ] Multiple recordings with different regions work correctly
- [ ] Export performance with regions meets requirements (< 30s for 10-min recording)

## Known Issues and Troubleshooting

### Region Doesn't Match Expected Area
- **Issue**: Recorded video shows different area than selected
- **Fix**: Check display scaling settings, verify display ID is correct, check for coordinate space issues

### Wrong Resolution in Output
- **Issue**: Output video has different dimensions than configured region
- **Fix**: Run verify_mp4.sh to check actual video dimensions, verify SCStreamConfiguration is set correctly

### Region Offset is Wrong
- **Issue**: Captured area is shifted from expected position
- **Fix**: Check display origin (not all displays start at 0,0), verify CGDisplayBounds is used correctly

### Black Bars in Video
- **Issue**: Video has black areas
- **Fix**: Region may extend beyond display bounds, enable auto-clamping in validation

### Performance Issues with Small Regions
- **Issue**: Small regions still use high CPU
- **Fix**: This is expected - ScreenCaptureKit captures full display then crops, optimize via SCStreamConfiguration

### Sheet Doesn't Open
- **Issue**: Clicking "Configure Region" does nothing
- **Fix**: Check Console.app for errors, verify RegionSelectionView is properly integrated

## Comparison with Fullscreen Recording

| Aspect | Fullscreen | Custom Region |
|--------|-----------|---------------|
| Output resolution | Matches display | Matches region config |
| Capture area | Entire display | Defined by CGRect |
| Performance | Baseline | May vary with region size |
| Complexity | Simple | Requires validation |
| Use case | General recording | Focused content capture |

## Sign-off

- [ ] All critical checks passed
- [ ] Output files have correct dimensions matching selected regions
- [ ] Only selected regions are captured (no bleed-in from outside)
- [ ] All preset regions work correctly
- [ ] Custom region input works correctly
- [ ] Region validation prevents invalid configurations
- [ ] Export performance meets requirements
- [ ] No critical errors or crashes observed

**Tester**: ________________
**Date**: ________________
**Build Version**: ________________
**Tested Regions**:
  - [ ] 1080p preset
  - [ ] 720p preset
  - [ ] Half screen preset
  - [ ] Quarter screen preset
  - [ ] Custom (800×600 @ 100,100)
  - [ ] Small region (400×300 @ 0,0)
  - [ ] Large region (near full display)

**Notes**: ________________
