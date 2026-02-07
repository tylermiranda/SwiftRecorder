#!/bin/bash

# verify_region_dimensions.sh
# Script to verify that a recorded video matches the expected region dimensions
#
# Usage: ./verify_region_dimensions.sh <video_file.mp4> <expected_width> <expected_height> [expected_x] [expected_y]
#
# Example:
#   ./verify_region_dimensions.sh ~/Movies/SwiftRecorder/recording_20250207_123456.mp4 800 600 100 100

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check if ffprobe is available
if ! command -v ffprobe &> /dev/null; then
    echo -e "${RED}Error: ffprobe not found${NC}"
    echo "Please install ffmpeg: brew install ffmpeg"
    exit 1
fi

# Check arguments
if [ $# -lt 3 ]; then
    echo -e "${YELLOW}Usage: $0 <video_file> <expected_width> <expected_height> [expected_x] [expected_y]${NC}"
    echo ""
    echo "Example:"
    echo "  $0 recording.mp4 800 600 100 100"
    echo ""
    echo "Arguments:"
    echo "  video_file       Path to the MP4 file to verify"
    echo "  expected_width   Expected width of the recorded region"
    echo "  expected_height  Expected height of the recorded region"
    echo "  expected_x       (Optional) Expected X coordinate of region"
    echo "  expected_y       (Optional) Expected Y coordinate of region"
    exit 1
fi

VIDEO_FILE="$1"
EXPECTED_WIDTH="$2"
EXPECTED_HEIGHT="$3"
EXPECTED_X="${4:-N/A}"
EXPECTED_Y="${5:-N/A}"

echo -e "${BLUE}=== Region Recording Verification ===${NC}"
echo -e "File: ${YELLOW}${VIDEO_FILE}${NC}"
echo ""

# Check if file exists
if [ ! -f "$VIDEO_FILE" ]; then
    echo -e "${RED}❌ File not found: ${VIDEO_FILE}${NC}"
    exit 1
fi

# Check file extension
if [[ ! "$VIDEO_FILE" =~ \.mp4$ ]]; then
    echo -e "${RED}❌ File is not an MP4: ${VIDEO_FILE}${NC}"
    exit 1
fi

echo -e "${GREEN}✓ File exists and has .mp4 extension${NC}"

# Get file size
FILE_SIZE=$(stat -f%z "$VIDEO_FILE" 2>/dev/null || stat -c%s "$VIDEO_FILE" 2>/dev/null)
echo -e "${BLUE}File size:${NC} $(numfmt --to=iec-i --suffix=B $FILE_SIZE 2>/dev/null || echo ${FILE_SIZE} bytes)"

if [ "$FILE_SIZE" -lt 1024 ]; then
    echo -e "${RED}❌ File is too small (< 1KB)${NC}"
    exit 1
fi

echo -e "${GREEN}✓ File size is reasonable${NC}"
echo ""

# Get video stream info
VIDEO_INFO=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,codec_name,duration -of json "$VIDEO_FILE")

if [ -z "$VIDEO_INFO" ]; then
    echo -e "${RED}❌ Failed to read video stream information${NC}"
    exit 1
fi

# Parse video info using json_pp or python
if command -v json_pp &> /dev/null; then
    VIDEO_PARSED=$(echo "$VIDEO_INFO" | json_pp)
elif command -v python3 &> /dev/null; then
    VIDEO_PARSED=$(python3 -c "import json, sys; print(json.dumps(json.load(sys.stdin), indent=2))" <<< "$VIDEO_INFO")
elif command -v python &> /dev/null; then
    VIDEO_PARSED=$(python -c "import json, sys; print(json.dumps(json.load(sys.stdin), indent=2))" <<< "$VIDEO_INFO")
else
    VIDEO_PARSED="$VIDEO_INFO"
fi

# Extract values
ACTUAL_WIDTH=$(echo "$VIDEO_INFO" | grep -o '"width":[0-9]*' | grep -o '[0-9]*' | head -1)
ACTUAL_HEIGHT=$(echo "$VIDEO_INFO" | grep -o '"height":[0-9]*' | grep -o '[0-9]*' | head -1)
CODEC_NAME=$(echo "$VIDEO_INFO" | grep -o '"codec_name":"[^"]*"' | grep -o ':"[^"]*"' | tr -d ':"' | head -1)

echo -e "${BLUE}=== Video Stream Information ===${NC}"
echo -e "${BLUE}Codec:${NC}    ${CODEC_NAME:-Unknown}"
echo -e "${BLUE}Dimensions:${NC} ${ACTUAL_WIDTH}×${ACTUAL_HEIGHT}"
echo -e "${BLUE}Expected:${NC}  ${EXPECTED_WIDTH}×${EXPECTED_HEIGHT}"
echo ""

# Verify dimensions
ALL_CHECKS_PASSED=true

if [ "$ACTUAL_WIDTH" = "$EXPECTED_WIDTH" ]; then
    echo -e "${GREEN}✓ Width matches expected: ${ACTUAL_WIDTH}px${NC}"
else
    echo -e "${RED}❌ Width mismatch! Expected ${EXPECTED_WIDTH}px but got ${ACTUAL_WIDTH}px${NC}"
    ALL_CHECKS_PASSED=false
fi

if [ "$ACTUAL_HEIGHT" = "$EXPECTED_HEIGHT" ]; then
    echo -e "${GREEN}✓ Height matches expected: ${ACTUAL_HEIGHT}px${NC}"
else
    echo -e "${RED}❌ Height mismatch! Expected ${EXPECTED_HEIGHT}px but got ${ACTUAL_HEIGHT}px${NC}"
    ALL_CHECKS_PASSED=false
fi

# Verify codec
if [ "$CODEC_NAME" = "h264" ] || [ "$CODEC_NAME" = "hevc" ]; then
    echo -e "${GREEN}✓ Video codec is hardware-accelerated format: ${CODEC_NAME}${NC}"
else
    echo -e "${YELLOW}⚠ Video codec is ${CODEC_NAME:-Unknown} (expected h264 or hevc)${NC}"
fi

echo ""
echo -e "${BLUE}=== Verification Summary ===${NC}"

if [ "$ALL_CHECKS_PASSED" = true ]; then
    echo -e "${GREEN}✓✓✓ All checks passed! ✓✓✓${NC}"
    echo ""
    echo "The recorded video matches the expected region dimensions."
    echo "This confirms that region recording is working correctly."
    exit 0
else
    echo -e "${RED}❌❌❌ Some checks failed! ❌❌❌${NC}"
    echo ""
    echo "The recorded video does NOT match the expected region dimensions."
    echo "This indicates an issue with region configuration or capture."
    echo ""
    echo "Possible causes:"
    echo "  1. SCStreamConfiguration not set correctly"
    echo "  2. Region validation or clamping changed the dimensions"
    echo "  3. Display bounds were different than expected"
    echo "  4. SourceRect/DestinationRect not configured properly"
    exit 1
fi
