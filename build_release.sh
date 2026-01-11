#!/bin/bash

# Build script for Jotter
# Increments build number and creates a release build

set -e

PROJECT_FILE="Jotter.xcodeproj/project.pbxproj"
SCHEME="Jotter"
XCODEBUILD="/Applications/Xcode-26.2.0.app/Contents/Developer/usr/bin/xcodebuild"

echo "🔨 Building Jotter Release..."
echo ""

# Get current build number
CURRENT_BUILD=$(grep -m 1 "CURRENT_PROJECT_VERSION = " "$PROJECT_FILE" | sed 's/.*= \([0-9]*\);/\1/')
NEW_BUILD=$((CURRENT_BUILD + 1))

echo "📊 Incrementing build number: $CURRENT_BUILD → $NEW_BUILD"

# Increment build number in all occurrences
sed -i '' "s/CURRENT_PROJECT_VERSION = $CURRENT_BUILD;/CURRENT_PROJECT_VERSION = $NEW_BUILD;/g" "$PROJECT_FILE"

echo "✅ Build number updated"
echo ""

# Clean and build release
echo "🧹 Cleaning..."
"$XCODEBUILD" -scheme "$SCHEME" -configuration Release clean

echo ""
echo "🏗️  Building Release..."
"$XCODEBUILD" -scheme "$SCHEME" -configuration Release build

# Find the built .app
BUILD_DIR=$(find ~/Library/Developer/Xcode/DerivedData -name "Jotter-*" -type d -maxdepth 1 | head -1)
APP_PATH="$BUILD_DIR/Build/Products/Release/Jotter.app"

if [ -f "$APP_PATH/Contents/MacOS/Jotter" ]; then
    VERSION=$(defaults read "$APP_PATH/Contents/Info.plist" CFBundleShortVersionString)
    BUILD=$(defaults read "$APP_PATH/Contents/Info.plist" CFBundleVersion)

    echo ""
    echo "✅ Build complete!"
    echo "📦 Version: $VERSION ($BUILD)"
    echo "📍 Location: $APP_PATH"
    echo ""
    echo "To install, copy to Applications:"
    echo "   cp -r \"$APP_PATH\" /Applications/"
else
    echo ""
    echo "⚠️  Build succeeded but .app not found at expected location"
    echo "Check ~/Library/Developer/Xcode/DerivedData for the built app"
fi
