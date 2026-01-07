#!/bin/bash

# bump-version.sh
# Script to bump version numbers for Jotter
# Usage: ./bump-version.sh [major|minor|patch] [--build]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Get script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_FILE="$PROJECT_ROOT/Jotter.xcodeproj/project.pbxproj"

# Check if we're in the right directory
if [ ! -f "$PROJECT_FILE" ]; then
    echo -e "${RED}Error: Cannot find project.pbxproj at $PROJECT_FILE${NC}"
    echo "Please run this script from the project root or Scripts directory."
    exit 1
fi

# Function to show usage
usage() {
    echo "Usage: $0 [major|minor|patch] [--build]"
    echo ""
    echo "Arguments:"
    echo "  major       Bump major version (X.0.0)"
    echo "  minor       Bump minor version (0.X.0)"
    echo "  patch       Bump patch version (0.0.X)"
    echo ""
    echo "Options:"
    echo "  --build     Also increment the build number"
    echo ""
    echo "Examples:"
    echo "  $0 patch           # 0.1.0 -> 0.1.1"
    echo "  $0 minor --build   # 0.1.0 -> 0.2.0 (and increment build)"
    echo "  $0 major           # 0.1.0 -> 1.0.0"
    exit 1
}

# Check arguments
if [ $# -eq 0 ]; then
    usage
fi

BUMP_TYPE=$1
BUMP_BUILD=false

if [ "$2" == "--build" ]; then
    BUMP_BUILD=true
fi

# Validate bump type
if [[ ! "$BUMP_TYPE" =~ ^(major|minor|patch)$ ]]; then
    echo -e "${RED}Error: Invalid bump type '$BUMP_TYPE'${NC}"
    usage
fi

# Get current version
CURRENT_VERSION=$(grep -m 1 "MARKETING_VERSION = " "$PROJECT_FILE" | sed 's/.*= \(.*\);/\1/')

if [ -z "$CURRENT_VERSION" ]; then
    echo -e "${RED}Error: Could not find MARKETING_VERSION in project file${NC}"
    exit 1
fi

echo -e "${YELLOW}Current version: $CURRENT_VERSION${NC}"

# Parse version components
IFS='.' read -r -a VERSION_PARTS <<< "$CURRENT_VERSION"
MAJOR="${VERSION_PARTS[0]}"
MINOR="${VERSION_PARTS[1]}"
PATCH="${VERSION_PARTS[2]}"

# Bump version based on type
case $BUMP_TYPE in
    major)
        MAJOR=$((MAJOR + 1))
        MINOR=0
        PATCH=0
        ;;
    minor)
        MINOR=$((MINOR + 1))
        PATCH=0
        ;;
    patch)
        PATCH=$((PATCH + 1))
        ;;
esac

NEW_VERSION="$MAJOR.$MINOR.$PATCH"

echo -e "${GREEN}New version: $NEW_VERSION${NC}"

# Update version in project file
sed -i '' "s/MARKETING_VERSION = $CURRENT_VERSION;/MARKETING_VERSION = $NEW_VERSION;/g" "$PROJECT_FILE"

echo -e "${GREEN}✓ Updated MARKETING_VERSION in project.pbxproj${NC}"

# Bump build number if requested
if [ "$BUMP_BUILD" = true ]; then
    cd "$PROJECT_ROOT"
    CURRENT_BUILD=$(agvtool what-version -terse)
    agvtool next-version -all > /dev/null
    NEW_BUILD=$(agvtool what-version -terse)
    echo -e "${GREEN}✓ Bumped build number: $CURRENT_BUILD -> $NEW_BUILD${NC}"
fi

echo ""
echo -e "${GREEN}Version bump complete!${NC}"
echo -e "Version: ${YELLOW}$CURRENT_VERSION${NC} -> ${GREEN}$NEW_VERSION${NC}"

if [ "$BUMP_BUILD" = true ]; then
    echo -e "Build: ${YELLOW}$CURRENT_BUILD${NC} -> ${GREEN}$NEW_BUILD${NC}"
fi
