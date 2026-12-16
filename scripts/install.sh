#!/bin/bash
# Builds a signed Debug app, copies it to /Applications, and opens it again.
# Needs Config/Local.xcconfig (see README.md).
set -euo pipefail
cd "$(dirname "$0")/.."

test -f Config/Local.xcconfig || { echo "Config/Local.xcconfig is missing. See README.md." >&2; exit 1; }

xcodegen generate --quiet
xcodebuild -project VPNControl.xcodeproj -scheme VPNControl -configuration Debug \
  -derivedDataPath build.noindex -allowProvisioningUpdates -quiet build

pkill -x "VPN Control" || true
ditto "build.noindex/Build/Products/Debug/VPN Control.app" "/Applications/VPN Control.app"
open "/Applications/VPN Control.app"
echo "Installed /Applications/VPN Control.app"
