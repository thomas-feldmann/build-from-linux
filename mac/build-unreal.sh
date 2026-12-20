#!/bin/bash
# Runs on the Mac: builds an Unreal Engine game for macOS and packs it as a ZIP file.
#
# Usage: build-unreal.sh ENGINE_DIR GAME.uproject OUTPUT.zip [arm64|x86_64|arm64+x86_64]
# An Intel Mac can build for Apple Silicon (arm64), but not start the result.
set -euo pipefail
[[ $# -eq 3 || $# -eq 4 ]] || { echo "Usage: $0 ENGINE_DIR GAME.uproject OUTPUT.zip [ARCHITECTURE]" >&2; exit 2; }
engine=$(cd "$1" && pwd)
project="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
mkdir -p "$(dirname "$3")"
output="$(cd "$(dirname "$3")" && pwd)/$(basename "$3")"
architecture=${4:-arm64}

# Fail now and not after an hour, if a part of Xcode is missing.
xcodebuild -version
xcrun --sdk macosx metal --version

work=$(mktemp -d "$(dirname "$output")/unreal.XXXXXX")
trap 'rm -rf "$work"' EXIT
# -nullrhi: the cook must also work without a graphics card.
# caffeinate: the Mac must not fall asleep during the build.
caffeinate -i "$engine/Engine/Build/BatchFiles/RunUAT.sh" BuildCookRun "-project=$project" \
    -noP4 -unattended -utf8output -platform=Mac -clientconfig=Shipping \
    "-clientarchitecture=$architecture" "-editorarchitecture=$(uname -m)" \
    -build -cook -stage -pak -compressed -prereqs -package \
    -archive "-archivedirectory=$work" -AdditionalCookerOptions=-nullrhi

app=$(find "$work" -maxdepth 3 -name '*.app' -type d -print -quit)
[[ -n $app ]] || { echo "The build did not create an app." >&2; exit 1; }
binary="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Contents/Info.plist")"
IFS=+ read -ra wanted <<< "$architecture"
xcrun lipo "$binary" -verify_arch "${wanted[@]}"
codesign --verify --deep --strict "$app"

rm -f "$output"
ditto -c -k --sequesterRsrc --keepParent "$app" "$output"   # keeps links and permissions, unlike a plain zip
unzip -tq "$output"
