#!/bin/bash
# Runs the unit tests, the linter, and a build without code signing.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== Unit tests"
swift test --package-path Packages/VPNKit

echo "== Lint"
swift format lint --strict --recursive App Widgets Packages

echo "== Build"
xcodegen generate --quiet
xcodebuild -project VPNControl.xcodeproj -scheme VPNControl -configuration Debug \
  -derivedDataPath build.noindex CODE_SIGNING_ALLOWED=NO -quiet build
echo "All checks passed."
