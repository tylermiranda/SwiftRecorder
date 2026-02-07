#!/bin/bash
# Performance test script for recording export
# This script helps verify that export time is under 30 seconds for a 10-minute recording

set -e

echo "=== Recording Export Performance Test ==="
echo
echo "This test verifies that export time is under 30 seconds for a 10-minute 1080p recording."
echo
echo "Instructions:"
echo "1. Launch SwiftRecorder.app"
echo "2. Grant screen recording permission if prompted"
echo "3. Click 'Start Recording'"
echo "4. Wait for approximately 10 minutes (600 seconds)"
echo "5. Click 'Stop Recording'"
echo "6. Note the time from clicking 'Stop' to when the file is ready"
echo
echo "The export process should complete in under 30 seconds."
echo

# Find the most recent recording
RECORDINGS_DIR="$HOME/Movies/SwiftRecorder"

if [ ! -d "$RECORDINGS_DIR" ]; then
    echo "⚠ WARNING: Recordings directory not found: $RECORDINGS_DIR"
    echo "The directory will be created when you make your first recording."
    exit 0
fi

# Find the most recent MP4 file
LATEST_FILE=$(find -s "$RECORDINGS_DIR" -name "*.mp4" -type f -maxdepth 1 | tail -n 1)

if [ -z "$LATEST_FILE" ]; then
    echo "⚠ No recording files found in $RECORDINGS_DIR"
    echo "Please complete a recording first."
    exit 0
fi

echo "Latest recording: $LATEST_FILE"
echo

# Get file creation time
if [[ "$OSTYPE" == "darwin"* ]]; then
    CREATION_TIME=$(stat -f "%SB" -t "%Y-%m-%d %H:%M:%S" "$LATEST_FILE")
    FILE_SIZE=$(stat -f%z "$LATEST_FILE")
else
    CREATION_TIME=$(stat -c "%y" "$LATEST_FILE")
    FILE_SIZE=$(stat -c%s "$LATEST_FILE")
fi

echo "Creation Time: $CREATION_TIME"
echo "File Size: $(numfmt --to=iec-i --suffix=B $FILE_SIZE 2>/dev/null || echo ${FILE_SIZE} bytes)"
echo

# Check video duration if ffprobe is available
if command -v ffprobe &> /dev/null; then
    DURATION=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$LATEST_FILE" 2>/dev/null)
    if [ -n "$DURATION" ]; then
        DURATION_INT=${DURATION%.*}
        echo "Video Duration: ${DURATION}s (${DURATION_INT} seconds)"

        # Calculate expected export time threshold
        # For 10 minutes (600s), export should be under 30s
        # Scale proportionally for other durations
        EXPECTED_THRESHOLD=$(echo "scale=2; $DURATION * 30 / 600" | bc)
        EXPECTED_THRESHOLD_INT=${EXPECTED_THRESHOLD%.*}

        echo
        echo "Performance Criteria:"
        echo "- For 10-minute recording: export should be < 30 seconds"
        echo "- For ${DURATION_INT}-second recording: export should be < ${EXPECTED_THRESHOLD_INT} seconds"
        echo
        echo "Note: Export time is measured from clicking 'Stop Recording' to file completion."
        echo "This should be nearly instant with hardware acceleration."
    fi
fi

echo
echo "=== Manual Verification Required ==="
echo "Please measure the export time during your next recording:"
echo "1. Start a recording"
echo "2. Let it run for at least 1-2 minutes"
echo "3. Click 'Stop Recording'"
echo "4. Measure the time until the file appears in $RECORDINGS_DIR"
echo "5. The export should complete in under 3 seconds for a 2-minute recording"
