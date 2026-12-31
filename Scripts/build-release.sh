#!/bin/bash
# Builds a release of Jotter and zips it into build/.
# Usage: ./Scripts/build-release.sh [xcodebuild settings]
#
# To build without an Apple developer account, sign ad hoc:
#   ./Scripts/build-release.sh CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Without the last setting, Xcode adds the get-task-allow debugging entitlement
xcodebuild -project Jotter.xcodeproj -scheme Jotter -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath build/DerivedData -quiet \
    clean build CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO "$@"

rm -rf build/Jotter.app
cp -R build/DerivedData/Build/Products/Release/Jotter.app build/
VERSION=$(plutil -extract CFBundleShortVersionString raw build/Jotter.app/Contents/Info.plist)
ditto -c -k --keepParent build/Jotter.app "build/Jotter-$VERSION.zip"

echo "Built build/Jotter.app and build/Jotter-$VERSION.zip"
