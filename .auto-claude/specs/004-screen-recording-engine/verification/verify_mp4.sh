#!/bin/bash
# Verification script for MP4 output files
# Usage: ./verify_mp4.sh <path_to_mp4_file>

set -e

MP4_FILE="$1"

if [ -z "$MP4_FILE" ]; then
    echo "Usage: $0 <path_to_mp4_file>"
    exit 1
fi

if [ ! -f "$MP4_FILE" ]; then
    echo "ERROR: File not found: $MP4_FILE"
    exit 1
fi

echo "=== MP4 Verification ==="
echo "File: $MP4_FILE"
echo

# Check file extension
if [[ ! "$MP4_FILE" =~ \.mp4$ ]]; then
    echo "❌ FAIL: File does not have .mp4 extension"
    exit 1
fi
echo "✓ File has .mp4 extension"

# Check file size
FILE_SIZE=$(stat -f%z "$MP4_FILE" 2>/dev/null || stat -c%s "$MP4_FILE" 2>/dev/null)
if [ "$FILE_SIZE" -lt 1000 ]; then
    echo "❌ FAIL: File size is too small ($FILE_SIZE bytes)"
    exit 1
fi
echo "✓ File size: $(numfmt --to=iec-i --suffix=B $FILE_SIZE 2>/dev/null || echo ${FILE_SIZE} bytes)"

# Check if file is a valid MP4 using ffprobe or avprobe
if command -v ffprobe &> /dev/null; then
    echo
    echo "=== FFprobe Analysis ==="
    ffprobe -v error -show_format -show_streams "$MP4_FILE" 2>/dev/null || {
        echo "❌ FAIL: ffprobe could not read the file"
        exit 1
    }
    echo "✓ File is a valid MP4"

    # Extract video codec information
    VIDEO_CODEC=$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of default=noprint_wrappers=1:nokey=1 "$MP4_FILE" 2>/dev/null)
    WIDTH=$(ffprobe -v error -select_streams v:0 -show_entries stream=width -of default=noprint_wrappers=1:nokey=1 "$MP4_FILE" 2>/dev/null)
    HEIGHT=$(ffprobe -v error -select_streams v:0 -show_entries stream=height -of default=noprint_wrappers=1:nokey=1 "$MP4_FILE" 2>/dev/null)
    FPS=$(ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of default=noprint_wrappers=1:nokey=1 "$MP4_FILE" 2>/dev/null)
    DURATION=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$MP4_FILE" 2>/dev/null)

    echo
    echo "=== Video Properties ==="
    echo "Codec: $VIDEO_CODEC"
    echo "Resolution: ${WIDTH}x${HEIGHT}"
    echo "Frame Rate: $FPS"
    echo "Duration: ${DURATION}s"

    # Verify codec is H.264 or HEVC
    if [[ "$VIDEO_CODEC" =~ ^(h264|hevc|avc)$ ]]; then
        echo "✓ Video codec is hardware-accelerated format ($VIDEO_CODEC)"
    else
        echo "⚠ WARNING: Video codec is $VIDEO_CODEC (expected h264 or hevc)"
    fi

elif command -v mdls &> /dev/null; then
    # Fallback to macOS mdls
    echo
    echo "=== macOS Metadata ==="
    mdls "$MP4_FILE"
    echo "✓ File has valid metadata"
fi

# Check file permissions
if [ -r "$MP4_FILE" ]; then
    echo "✓ File is readable"
else
    echo "❌ FAIL: File is not readable"
    exit 1
fi

echo
echo "=== All Checks Passed ==="
exit 0
