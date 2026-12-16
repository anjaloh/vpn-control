#!/bin/bash
# Runs the unit tests, the linter, and a build without code signing.
# Usage: scripts/check.sh [test] [lint] [build]. Without arguments, it runs all three.
set -euo pipefail
cd "$(dirname "$0")/.."

run_test() {
  echo "== Unit tests"
  swift test --package-path Packages/VPNKit
}

run_lint() {
  echo "== Lint"
  swift format lint --strict --recursive App Widgets Packages
}

run_build() {
  echo "== Build"
  xcodegen generate --quiet
  xcodebuild -project VPNControl.xcodeproj -scheme VPNControl -configuration Debug \
    -derivedDataPath build.noindex CODE_SIGNING_ALLOWED=NO -quiet build
  # Xcode registers the build product with Launch Services. Remove that record, so that
  # macOS does not show a second copy of the app.
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
    -u "$PWD/build.noindex/Build/Products/Debug/VPN Control.app" || true
}

for check in "${@:-test lint build}"; do
  for name in $check; do
    case "$name" in
      test | lint | build) "run_$name" ;;
      *) echo "Unknown check: $name. Use test, lint, or build." >&2; exit 2 ;;
    esac
  done
done
echo "All checks passed."
