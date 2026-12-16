#!/bin/bash
# Builds a signed Debug app, copies it to /Applications, and opens it again.
# Needs Config/Local.xcconfig (see README.md).
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/build.sh

pkill -x "VPN Control" || true
ditto "build.noindex/Build/Products/Debug/VPN Control.app" "/Applications/VPN Control.app"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -f "/Applications/VPN Control.app"

# macOS keeps the old widget extension process alive. Stop it, so that Control Center
# starts the new code.
pkill -x VPNControlWidgets || true
open "/Applications/VPN Control.app"
echo "Installed /Applications/VPN Control.app"
