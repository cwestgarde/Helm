#!/bin/bash
# Launch the most recently built "The Helm Of Skyl.app" (excludes Xcode index stubs).
set -euo pipefail

APP_NAME="The Helm Of Skyl.app"

APP="$(find ~/Library/Developer/Xcode/DerivedData \
  -name "$APP_NAME" \
  -path "*/Build/Products/Debug/*" \
  ! -path "*/Index.noindex/*" \
  -print 2>/dev/null | head -1)"

if [[ -z "$APP" ]]; then
  echo "$APP_NAME not found. Build first:"
  echo "  xcodebuild -project Helm.xcodeproj -scheme Helm -configuration Debug build"
  echo "Or press ⌘R in Xcode."
  exit 1
fi

if [[ ! -d "$APP/Contents/MacOS" ]] || [[ -z "$(ls -A "$APP/Contents/MacOS" 2>/dev/null)" ]]; then
  echo "Found $APP but it has no executable. Rebuild in Xcode (⌘B) and try again."
  exit 1
fi

echo "Launching: $APP"
open "$APP"
