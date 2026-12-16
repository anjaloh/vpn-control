#!/bin/bash
# Builds a signed Debug app into build.noindex. It does not install the app.
# Needs Config/Local.xcconfig (see README.md).
set -euo pipefail
cd "$(dirname "$0")/.."

test -f Config/Local.xcconfig || { echo "Config/Local.xcconfig is missing. See README.md." >&2; exit 1; }

xcodegen generate --quiet
# macOS keeps the icon and the widget data of an app for each build number. Give each
# build a new build number, so that Control Center reads the icon and the widgets again.
xcodebuild -project VPNControl.xcodeproj -scheme VPNControl -configuration Debug \
  -derivedDataPath build.noindex -allowProvisioningUpdates -quiet build \
  CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)"

BUILT="$PWD/build.noindex/Build/Products/Debug/VPN Control.app"

# Xcode registers the build product with Launch Services. Remove that record, so that
# macOS knows only the copy in /Applications and reads the icon from it.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$BUILT" || true

echo "Built $BUILT"
