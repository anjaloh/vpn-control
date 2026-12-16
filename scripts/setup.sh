#!/bin/bash
# Prepares a new clone: installs the tools, makes the Xcode project, and connects
# SourceKit-LSP to it. Run it one time before you open the code in an editor.
set -euo pipefail
cd "$(dirname "$0")/.."

for tool in xcodegen xcode-build-server; do
  if ! command -v "$tool" >/dev/null; then
    command -v brew >/dev/null || { echo "$tool is missing. Install Homebrew, or install $tool." >&2; exit 1; }
    echo "== Install $tool"
    brew install "$tool"
  fi
done

if [ ! -f Config/Local.xcconfig ]; then
  cp Config/Local.xcconfig.example Config/Local.xcconfig
  echo "== Made Config/Local.xcconfig. Set your values in it before you run scripts/install.sh."
fi

echo "== Build"
# An editor gets the compile flags of each file from the log of this build.
xcodegen generate --quiet
BUILT="$PWD/build.noindex/Build/Products/Debug/VPN Control.app"
xcodebuild -project VPNControl.xcodeproj -scheme VPNControl -configuration Debug \
  -derivedDataPath build.noindex CODE_SIGNING_ALLOWED=NO -quiet build

# Xcode registers the build product with Launch Services. Remove that record, so that
# macOS does not show a second copy of the app.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "$BUILT" || true

echo "== Connect SourceKit-LSP to the project"
# buildServer.json has paths of this machine, so it is not in git.
xcode-build-server config -project VPNControl.xcodeproj -scheme VPNControl \
  --build_root "$PWD/build.noindex" >/dev/null

echo "Setup is complete. Restart the language server of your editor if it runs."
