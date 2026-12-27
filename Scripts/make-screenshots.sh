#!/bin/bash
# Draws the README images from the app's real views, with sample values.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p docs/images
STATPEEK_SCREENSHOTS="$PWD/docs/images" swift test --filter drawScreenshots
